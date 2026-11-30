# Mac Extend

![Illustration of a MacBook Pro using an iMac as a second display over Thunderbolt](docs/images/mac-extend-cover.png)

Use a 2017 Retina 4K iMac as a second display for a MacBook Pro over a direct Thunderbolt connection. Mac Extend creates a separate desktop on the MacBook, so you can drag a window onto the iMac while continuing to use the MacBook’s built-in screen.

## What you need

- A MacBook Pro for sharing and a Mac running the receiver. The original setup used an Apple silicon MacBook Pro and a 2017 Intel iMac running macOS Ventura.
- macOS 14 or later on the MacBook and macOS 13 or later on the receiver.
- A direct Thunderbolt 3 cable between the Macs.
- The same universal Mac Extend app on both Macs. Use a packaged build or [build the app from source](#build-from-source).

## Connect both Macs

![Mac Extend setup window on the MacBook, showing sharing, resolution, pairing, and Screen Recording controls](docs/images/mac-extend-macbook.png)

*MacBook setup window with an example Thunderbolt IP address.*

1. Connect the Thunderbolt cable and open **Mac Extend** on both Macs.
2. Under **This Mac**, select **MacBook · Share my display** on the MacBook and **iMac · Show the extended display** on the iMac. If either Mac says its Thunderbolt IP is unavailable, click **Refresh** after checking the cable and **System Settings → Network → Thunderbolt Bridge**.
3. On the first connection, click **Pair Macs…** on the MacBook. When it says it’s ready, click **Pair Macs…** on the iMac. Compare the six-digit codes and click **Codes Match** on both only if the codes agree. Mac Extend saves the pairing for later sessions.
4. On the MacBook, choose your resolution and text size, then click **Start Sharing**. Allow Screen Recording for Mac Extend if prompted and reopen it if macOS asks. Allow Local Network access if macOS prompts on either Mac.
5. When the MacBook says **Ready**, click **Connect** on the iMac. On the MacBook, open **System Settings → Displays → Arrange** to position the virtual display on the same side as the physical iMac. Drag a window across to try it.

After updating, arrange the display once in System Settings. macOS can then reuse that arrangement when you reconnect. If changing resolution or text size creates a different virtual display mode, arrange that mode once as well.

For later sessions, use **Start Sharing** on the MacBook, then **Connect** on the iMac. Bonjour discovers the MacBook over Thunderbolt, even if its IP changed. The manual address checkbox is available for troubleshooting.

The receiver keeps the iMac awake while it displays the MacBook desktop. Normal idle behavior resumes when the stream ends or the receiver closes.

Click **Stop** on the MacBook before closing the app. If a window stays on the virtual desktop, start sharing again and move the window back to the MacBook before stopping.

### Play audio on the iMac

Install this build on both Macs. On the MacBook, enable **Play audio on iMac** before clicking **Start Sharing**, then connect from the iMac. Mac Extend plays the captured MacBook audio through the iMac’s current sound output. Leave the MacBook’s media app volume up and lower the MacBook’s speaker volume if you only want to hear the iMac.

### Resolution and text size

Start with **1440p**. Try **Native 4K** to stream at the 2017 Retina 4K iMac’s 4096 × 2304 panel resolution. **Text size** changes how large the UI appears on the virtual desktop, independently of the selected stream resolution.

### If macOS asks for Screen Recording again

On the MacBook, click **Screen Recording… → Open Settings** to grant access. If the switch is already enabled after an update but sharing still asks for permission, choose **Reset Mac Extend Permission** from the same dialog. Quit and reopen that copy, then click **Start Sharing** and grant access again. The reset applies to Mac Extend’s Screen Recording permission.

## Build from source

Build once from the repository root using Apple’s Swift tools, then copy the resulting **Mac Extend.app** to both Macs. The app runs natively on Apple silicon and Intel.

```sh
(
  set -e
  swift build -c release --arch arm64 --scratch-path .build/arm64
  swift build -c release --arch x86_64 --scratch-path .build/x86_64
  arm_dir=$(swift build -c release --arch arm64 --scratch-path .build/arm64 --show-bin-path)
  intel_dir=$(swift build -c release --arch x86_64 --scratch-path .build/x86_64 --show-bin-path)

  app="Mac Extend.app"
  executable="$app/Contents/MacOS/iMacExtendedDisplay"
  mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
  lipo -create "$arm_dir/display-prototype" "$intel_dir/display-prototype" -output "$executable"
  lipo -archs "$executable"
  cp macOS/Info.plist "$app/Contents/Info.plist"
  cp macOS/AppIcon.icns "$app/Contents/Resources/"
  codesign --force --sign - "$app"
)
```

See the [architecture notes](ARCHITECTURE.md#build-and-check) for diagnostics.

## How it works

Swift coordinates the AppKit interface, ScreenCaptureKit capture, VideoToolbox hardware H.264 encoding, the Thunderbolt network connection, and AVFoundation playback. Bonjour discovers the sender and the Macs authenticate the video stream with their saved pairing key over TLS.

The virtual display uses an Objective-C bridge to undocumented Core Graphics classes, so macOS updates can affect compatibility. The [architecture guide](ARCHITECTURE.md) explains the video pipeline, pairing, and resolution trade-offs.
