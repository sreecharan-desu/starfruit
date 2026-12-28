# Contributing

1. Fork and branch from `main`.
2. Needs macOS 14+ and Swift 6 tooling (Xcode 16 or matching Command Line Tools).
3. Run `swift test` before opening a pull request; CI runs the same tests and builds the disk image.
4. Keep changes focused, and add or update tests in `Tests/MacVisualizerTests` for behavior changes.

Capture itself needs Screen Recording permission and is verified manually: run `./build.sh run` and confirm the overlay reacts to audio.
