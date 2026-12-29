# starfruit

[![CI](https://github.com/sreecharan-desu/starfruit/actions/workflows/ci.yml/badge.svg)](https://github.com/sreecharan-desu/starfruit/actions/workflows/ci.yml)

Starfruit draws a transparent audio visualizer around the edges of your primary screen. It follows system playback, leaves the center clear and lets clicks pass through.

## Install

Choose the archive for your platform from [Releases](https://github.com/sreecharan-desu/starfruit/releases/latest). Older releases only include macOS. Windows and Linux builds are experimental until tested on native desktops.

| Platform | Download | Requirements |
| --- | --- | --- |
| Windows | `Starfruit-Windows-x64.zip` | Windows 10/11 x64, WASAPI playback device |
| Linux | `Starfruit-Linux-x64.tar.gz` | Ubuntu 22.04+ x64 or compatible, composited X11, PulseAudio or PipeWire with PulseAudio compatibility |
| macOS | `MacVisualizer.dmg` | macOS 14+ |

### Windows and Linux

Extract the **whole archive**, keeping the adjacent `_internal` folder. Launch `Starfruit.exe` on Windows or `./Starfruit/Starfruit` from the extraction directory on Linux. The Windows executable is unsigned. Compare `Get-FileHash .\Starfruit-Windows-x64.zip` in PowerShell with `checksums-Windows.sha256`. On Linux run `sha256sum -c checksums-Linux.sha256` alongside the archive.

Play audio and look for soft seafoam bars along all four edges. Use the tray menu or fallback control window to pause capture, resume, reconnect after switching outputs, or quit. The app only selects the default playback device’s loopback monitor. Audio stays in memory on the computer. If the status keeps retrying, check the default output and its monitor. Linux may need `libxcb-cursor0` and `libpulse0`. On Wayland, XWayland is required and the compositor may restrict stacking or input transparency. Use an X11 session if needed. Exclusive fullscreen apps may cover the overlay.

### macOS

Download `MacVisualizer.dmg` and `MacVisualizer.dmg.sha256` from [Releases](https://github.com/sreecharan-desu/starfruit/releases/latest), check the hash with `shasum -a 256 -c MacVisualizer.dmg.sha256`, open the disk image, and drag the app into Applications.

Releases are ad-hoc signed, not notarized. If macOS blocks the first launch, open **System Settings → Privacy & Security → Open Anyway**. Then allow the app under **System Settings → Privacy & Security → Screen Recording** (needed to read system audio) and relaunch.

## macOS features

- Seafoam bars fade toward lavender at the tips and disappear during silence.
- Reacts to system audio from any app.
- Stays on top across spaces and full-screen apps, and never intercepts clicks.
- Lives in the menu bar, with no Dock icon.

## Develop on Windows and Linux

Use 64-bit Python 3.12. Create a virtual environment with `python -m venv .venv` and activate it with `.venv\Scripts\Activate.ps1` in PowerShell or `source .venv/bin/activate` in Bash.

```sh
python -m pip install -r desktop/requirements.txt
python desktop/starfruit.py
python -m unittest discover -s desktop -v
python desktop/starfruit.py --smoke-test
python -m pip install pyinstaller==6.16.0
python -m PyInstaller --noconfirm --windowed --collect-data soundcard --hidden-import _cffi_backend --name Starfruit desktop/starfruit.py
```

Build on the target OS. The output is in `dist/Starfruit`. For headless tests set `QT_QPA_PLATFORM=offscreen`. Two integration tests require a dedicated Linux virtual output named `starfruit_test` and `STARFRUIT_TEST_SINK=1`. See [desktop CI](.github/workflows/desktop.yml) for the isolated runner setup.

## Develop on macOS

Needs macOS 14+ and a Swift 6 toolchain (Xcode 16 or matching Command Line Tools).

```bash
./build.sh run     # build, sign and launch
./make-dmg.sh      # package build/MacVisualizer.dmg
```

On first run, allow the app under **System Settings → Privacy & Security → Screen Recording** (needed to read system audio), then relaunch. Builds are signed with a `MacVisualizer Dev` identity if you have one, otherwise ad-hoc.

## macOS tests

```bash
swift test
```

Covers the channel mixdown, the FFT band output and start/stop ordering. Capture itself needs Screen Recording permission and is checked by hand.

## macOS layout

The Swift client lives in `Sources/MacVisualizer/`:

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
