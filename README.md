# mac-music-visualizer

a clean, minimal macos menu-bar app that paints a **system-wide, click-through audio
visualizer** over your entire screen. translucent bars radiate inward from all four
edges and bounce to whatever audio is playing on your mac — no matter which app you're
using — while the center stays clear so it never gets in your way.

built natively in swift with appkit + swiftui. system audio is captured with
**screencapturekit** and turned into frequency bands with an **accelerate (vdsp) fft**.

## features

- **full-screen ambient overlay** — bars bloom from the top, bottom, left, and right
  edges and fade to fully transparent toward the center.
- **reacts to system audio** — anything playing on your mac (music, video, browser).
- **always on top & click-through** — floats above every app and across all spaces /
  full-screen apps, and never intercepts your clicks.
- **menu-bar app** — no dock icon; toggle visibility, open permission settings, or quit
  from the waveform status item.
- **lightweight** — capped redraw rate and a single-pass renderer to stay easy on the gpu.
- **idle breathing** — a soft shimmer when nothing is playing.

## stack

swift · appkit + swiftui · screencapturekit · accelerate (vdsp fft)

## requirements

- macos 14+ (developed on macos 26 / apple silicon)
- swift toolchain (xcode or command line tools)

## run locally

```bash
# Build, assemble the .app bundle, code-sign, and launch
./build.sh run

# Package a drag-to-install disk image
./make-dmg.sh
```

the app is code-signed with a stable self-signed identity (`MacVisualizer Dev`) when
available, which lets macos remember the screen recording permission across rebuilds.
if that identity isn't present it falls back to ad-hoc signing.

## screen recording permission

screencapturekit needs **screen recording** permission to read system audio. on first
run, enable the app under:

**system settings → privacy & security → screen recording**

then relaunch.

## project layout

| file | purpose |
| --- | --- |
| `Sources/MacVisualizer/SystemAudioCapture.swift` | system audio capture via screencapturekit |
| `Sources/MacVisualizer/AudioAnalyzer.swift` | vdsp fft → log-spaced frequency bands |
| `Sources/MacVisualizer/VisualizerModel.swift` | shared state + attack/release smoothing |
| `Sources/MacVisualizer/VisualizerView.swift` | swiftui canvas renderer (4-edge overlay) |
| `Sources/MacVisualizer/OverlayPanel.swift` | borderless, transparent, click-through panel |
| `Sources/MacVisualizer/AppDelegate.swift` | menu-bar item, panel management, wiring |

## env

none.

## license

personal project — all rights reserved (for now).
