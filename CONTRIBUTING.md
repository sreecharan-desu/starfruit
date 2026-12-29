# Contributing

Fork and branch from `main`. Keep changes focused and add regression tests for behavior changes.

- For macOS, use macOS 14+ and Swift 6. Run `swift test`, then `./build.sh run` and grant Screen Recording permission. Check the menu bar, restart capture and confirm playback drives the overlay.
- For Windows and Linux, follow the [desktop setup](README.md#develop-on-windows-and-linux). Run the Python tests and the smoke test. Linux CI also tests virtual playback and capture restart.
- Before a release, extract each native package on a clean desktop. Check silence, music, switching playback devices, disconnecting and reconnecting a display, click-through over another app, pause or hide, resume and quit. Confirm the capture process exits and the overlay never takes keyboard focus.
