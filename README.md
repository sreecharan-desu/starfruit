# starfruit

[![CI](https://github.com/sreecharan-desu/starfruit/actions/workflows/ci.yml/badge.svg)](https://github.com/sreecharan-desu/starfruit/actions/workflows/ci.yml)

A macOS menu-bar app that draws a click-through audio visualizer around the edges of your whole screen, reacting to whatever your Mac is playing.

Swift · AppKit + SwiftUI · ScreenCaptureKit · Accelerate (vDSP FFT)

## Install

Download `MacVisualizer.dmg` and `MacVisualizer.dmg.sha256` from [Releases](https://github.com/sreecharan-desu/starfruit/releases/latest), check the hash with `shasum -a 256 -c MacVisualizer.dmg.sha256`, open the disk image, and drag the app into Applications.

Releases are ad-hoc signed, not notarized. If macOS blocks the first launch, open **System Settings → Privacy & Security → Open Anyway**. Then allow the app under **System Settings → Privacy & Security → Screen Recording** (needed to read system audio) and relaunch.

## Features

- Bars grow from all four edges and fade toward the center.
- Reacts to system audio from any app.
- Stays on top across spaces and full-screen apps, and never intercepts clicks.
- Lives in the menu bar, with no Dock icon.

## Run it

Needs macOS 14+ and a Swift 6 toolchain (Xcode 16 or matching Command Line Tools).

```bash
./build.sh run     # build, sign and launch
./make-dmg.sh      # package build/MacVisualizer.dmg
```

On first run, allow the app under **System Settings → Privacy & Security → Screen Recording** (needed to read system audio), then relaunch. Builds are signed with a `MacVisualizer Dev` identity if you have one, otherwise ad-hoc.

## Test

```bash
swift test
```

Covers the channel mixdown, the FFT band output and start/stop ordering. Capture itself needs Screen Recording permission and is checked by hand.

## Layout

All code is in `Sources/MacVisualizer/`:

| File | Purpose |
| --- | --- |
| `SystemAudioCapture.swift` | System audio capture |
| `CaptureGate.swift` | Start/stop bookkeeping for capture |
| `Downmix.swift` | Channel mixdown to mono |
| `AudioAnalyzer.swift` | FFT into log-spaced frequency bands |
| `VisualizerModel.swift` | Shared state and smoothing |
| `VisualizerView.swift` | Canvas renderer |
| `OverlayPanel.swift` | Transparent click-through panel |
| `AppDelegate.swift` | Menu-bar item and wiring |

## Contributing and security

See [CONTRIBUTING.md](CONTRIBUTING.md) and [SECURITY.md](SECURITY.md).

## License

MIT. See [LICENSE](LICENSE).
