# macOS SwiftPM Project Rules

## Build & Run Workflow
- Always build, test, and run via `./script/build_and_run.sh` (`--build` packages the development app, `--test` runs its UI smoke check, and no argument launches it). Never run raw `swift build` or `xcodebuild` commands directly.
- Build output uses `xcsift` when installed and falls back to SwiftPM diagnostics.
- Validate changes in small, single-feature slices. Confirm a clean build before moving to the next feature.
- Do not launch multiple instances of the app; let the build script terminate any existing process first.

## Architecture & Swift Conventions
- Target macOS with SwiftUI as the primary UI layer; drop down to AppKit (`NSViewRepresentable`, `NSWindow`, `NSPanel`) only when SwiftUI lacks native control.
- Use Swift Concurrency (`@MainActor`, `async/await`) cleanly and avoid blocking the main thread.
- Keep views modular and small so targeted edits require minimal file reads.

## Token & Context Discipline
- When `build-macos-apps` skills are needed, rely on `$build-macos-apps` workflows rather than guessing entitlements, bundle structures, or windowing behavior.
- Read only the specific files relevant to the active task.
