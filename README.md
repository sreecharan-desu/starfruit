# mac-music-visualizer

A macOS menu-bar app that draws a click-through audio visualizer around the edges of your whole screen, reacting to whatever your Mac is playing.

Swift · AppKit + SwiftUI · ScreenCaptureKit · Accelerate (vDSP FFT)

## Features

- Bars grow from all four edges and fade toward the center.
- Reacts to system audio from any app.
- Stays on top across spaces and full-screen apps, and never intercepts clicks.
- Lives in the menu bar, with no Dock icon.

## Run it

Needs macOS 14+ and the Swift toolchain (Xcode or Command Line Tools).

```bash
./build.sh run     # build, sign and launch
./make-dmg.sh      # package a .dmg
```

On first run, allow the app under **System Settings → Privacy & Security → Screen Recording** (needed to read system audio), then relaunch. Builds are signed with a `MacVisualizer Dev` identity if you have one, otherwise ad-hoc.

## Layout

All code is in `Sources/MacVisualizer/`:

| File | Purpose |
| --- | --- |
| `SystemAudioCapture.swift` | System audio capture |
| `AudioAnalyzer.swift` | FFT into log-spaced frequency bands |
| `VisualizerModel.swift` | Shared state and smoothing |
| `VisualizerView.swift` | Canvas renderer |
| `OverlayPanel.swift` | Transparent click-through panel |
| `AppDelegate.swift` | Menu-bar item and wiring |

## License

Personal project, all rights reserved for now.
