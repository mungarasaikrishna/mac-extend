import AVFoundation
import CoreMedia

enum AudioWireError: LocalizedError {
    case invalidAudio

    var errorDescription: String? { "Invalid stereo audio data." }
}

enum AudioWire {
    // Video packets start with 0 or 1. Audio uses the same length-prefixed transport.
    static let packetType: UInt8 = 2
    static let sampleRate: Double = 48_000
    static let channels: AVAudioChannelCount = 2
    static let maxFrames = 4_800
    private static let bytesPerSample = MemoryLayout<Float>.size

    static func pack(_ sample: CMSampleBuffer) throws -> Data {
        let frames = CMSampleBufferGetNumSamples(sample)
        guard (1...maxFrames).contains(frames),
              let description = CMSampleBufferGetFormatDescription(sample),
              let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(description),
              let format = AVAudioFormat(streamDescription: asbd),
              format.commonFormat == .pcmFormatFloat32, format.sampleRate == sampleRate,
              format.channelCount == channels,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)),
              let samples = buffer.floatChannelData else { throw AudioWireError.invalidAudio }
        buffer.frameLength = AVAudioFrameCount(frames)
        try requireSuccess(CMSampleBufferCopyPCMDataIntoAudioBufferList(
            sample, at: 0, frameCount: Int32(frames), into: buffer.mutableAudioBufferList
        ), "Copy captured audio")

        // Both supported Mac architectures use little-endian Float32. Send one plane per channel.
        var packet = Data([packetType])
        if format.isInterleaved {
            for channel in 0..<Int(channels) {
                let plane = (0..<frames).map { samples[channel][$0 * buffer.stride] }
                plane.withUnsafeBytes { packet.append(contentsOf: $0) }
            }
        } else {
            for channel in 0..<Int(channels) {
                packet.append(UnsafeRawBufferPointer(start: samples[channel], count: frames * bytesPerSample)
                    .bindMemory(to: UInt8.self))
            }
        }
        return packet
    }

    static func unpack(_ packet: Data, format: AVAudioFormat) throws -> AVAudioPCMBuffer {
        let bytesPerFrame = Int(channels) * bytesPerSample
        guard packet.first == packetType, packet.count > 1,
              (packet.count - 1).isMultiple(of: bytesPerFrame) else { throw AudioWireError.invalidAudio }
        let frames = (packet.count - 1) / bytesPerFrame
        guard frames <= maxFrames,
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames)),
              let samples = buffer.floatChannelData else { throw AudioWireError.invalidAudio }
        buffer.frameLength = AVAudioFrameCount(frames)
        let planeSize = frames * bytesPerSample
        packet.withUnsafeBytes { bytes in
            for channel in 0..<Int(channels) {
                UnsafeMutableRawPointer(samples[channel]).copyMemory(
                    from: bytes.baseAddress!.advanced(by: 1 + channel * planeSize), byteCount: planeSize
                )
            }
        }
        return buffer
    }
}

final class ReceiverAudio {
    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private let format = AVAudioFormat(standardFormatWithSampleRate: AudioWire.sampleRate,
                                       channels: AudioWire.channels)!
    private let availableBuffers = DispatchSemaphore(value: 4)

    init() throws {
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: format)
        try engine.start()
    }

    func enqueue(_ packet: Data) throws {
        let buffer = try AudioWire.unpack(packet, format: format)
        guard availableBuffers.wait(timeout: .now()) == .success else { return }
        player.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { [availableBuffers] _ in
            availableBuffers.signal()
        }
        if !player.isPlaying { player.play() }
    }

    deinit {
        player.stop()
        engine.stop()
    }
}
