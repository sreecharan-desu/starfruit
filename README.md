# Mac Music Visualizer

A clean, minimal macOS menu-bar app that paints a **system-wide, click-through audio
visualizer** over your entire screen. Translucent bars radiate inward from all four
edges and bounce to whatever audio is playing on your Mac — no matter which app you're
using — while the center stays clear so it never gets in your way.

Built natively in Swift with AppKit + SwiftUI. System audio is captured with
**ScreenCaptureKit** and turned into frequency bands with an **Accelerate (vDSP) FFT**.

## Features

- **Full-screen ambient overlay** — bars bloom from the top, bottom, left, and right
  edges and fade to fully transparent toward the center.
- **Reacts to system audio** — anything playing on your Mac (music, video, browser).
- **Always on top & click-through** — floats above every app and across all Spaces /
  full-screen apps, and never intercepts your clicks.
- **Menu-bar app** — no Dock icon; toggle visibility, open permission settings, or quit
  from the waveform status item.
- **Lightweight** — capped redraw rate and a single-pass renderer to stay easy on the GPU.
- **Idle breathing** — a soft shimmer when nothing is playing.

## Requirements

- macOS 14+ (developed on macOS 26 / Apple Silicon)
- Swift toolchain (Xcode or Command Line Tools)

## Build & Run

```bash
# Build, assemble the .app bundle, code-sign, and launch
./build.sh run

# Package a drag-to-install disk image
./make-dmg.sh
```

The app is code-signed with a stable self-signed identity (`MacVisualizer Dev`) when
available, which lets macOS remember the Screen Recording permission across rebuilds.
If that identity isn't present it falls back to ad-hoc signing.

## Screen Recording permission

ScreenCaptureKit needs **Screen Recording** permission to read system audio. On first
run, enable the app under:

**System Settings → Privacy & Security → Screen Recording**

then relaunch.

## Project layout

| File | Purpose |
| --- | --- |
| `Sources/MacVisualizer/SystemAudioCapture.swift` | System audio capture via ScreenCaptureKit |
| `Sources/MacVisualizer/AudioAnalyzer.swift` | vDSP FFT → log-spaced frequency bands |
| `Sources/MacVisualizer/VisualizerModel.swift` | Shared state + attack/release smoothing |
| `Sources/MacVisualizer/VisualizerView.swift` | SwiftUI Canvas renderer (4-edge overlay) |
| `Sources/MacVisualizer/OverlayPanel.swift` | Borderless, transparent, click-through panel |
| `Sources/MacVisualizer/AppDelegate.swift` | Menu-bar item, panel management, wiring |

## License

Personal project — all rights reserved (for now).
