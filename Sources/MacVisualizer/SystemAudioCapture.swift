import Foundation
import ScreenCaptureKit
import CoreMedia
import AVFoundation
import os

private let captureLog = Logger(subsystem: "com.sree.macvisualizer", category: "capture")

/// Capture status goes to the unified log, which macOS rotates and access-controls:
/// `log stream --predicate 'subsystem == "com.sree.macvisualizer"'`
func vizLog(_ message: String) {
    captureLog.info("\(message, privacy: .public)")
}

/// Captures the Mac's system audio output using ScreenCaptureKit and forwards
/// analyzed frequency bands. Requires Screen Recording permission (granted once
/// in System Settings › Privacy & Security › Screen Recording).
final class SystemAudioCapture: NSObject, SCStreamDelegate, SCStreamOutput {

    enum State {
        case idle
        case running
        case needsPermission
        case failed(String)
    }

    @MainActor private var stream: SCStream?
    @MainActor private var gate = CaptureGate()
    private let analyzer = AudioAnalyzer(bandCount: VisualizerModel.bandCount)
    private let sampleQueue = DispatchQueue(label: "com.sree.macvisualizer.audio")

    /// Called on the main thread with fresh band magnitudes (0...1).
    var onBands: (([Float]) -> Void)?
    /// Called on the main thread whenever capture state changes.
    var onState: ((State) -> Void)?

    /// Ignored while a capture is already starting or running.
    @MainActor func start() {
        guard let session = gate.start() else { return }
        Task { await self.startCapture(session) }
    }

    /// Also cancels a capture that is still starting.
    @MainActor func stop() {
        guard gate.isActive else { return }
        gate.stop()
        stream?.stopCapture { _ in }
        stream = nil
        emitState(.idle)
    }

    @MainActor private func startCapture(_ session: Int) async {
        vizLog("startCapture: requesting shareable content…")
        do {
            let content = try await SCShareableContent.excludingDesktopWindows(
                false, onScreenWindowsOnly: false)

            guard gate.isCurrent(session) else { return }

            guard let display = content.displays.first else {
                gate.stop()
                emitState(.failed("No display found"))
                return
            }

            // Audio-only intent: capture a display but keep video tiny/cheap.
            let filter = SCContentFilter(display: display, excludingWindows: [])

            let config = SCStreamConfiguration()
            config.capturesAudio = true
            config.excludesCurrentProcessAudio = false
            config.sampleRate = 48_000
            config.channelCount = 2
            config.width = 2
            config.height = 2
            config.minimumFrameInterval = CMTime(value: 1, timescale: 1) // ~1 fps video (ignored)
            config.queueDepth = 5

            let stream = SCStream(filter: filter, configuration: config, delegate: self)
            try stream.addStreamOutput(self, type: .audio, sampleHandlerQueue: sampleQueue)
            try await stream.startCapture()
            // stop() may have run while this was suspended.
            guard gate.isCurrent(session) else {
                try? await stream.stopCapture()
                return
            }
            self.stream = stream
            vizLog("capture started on display \(display.displayID)")
            emitState(.running)
        } catch {
            guard gate.isCurrent(session) else { return }
            gate.stop()
            let ns = error as NSError
            vizLog("startCapture error: domain=\(ns.domain) code=\(ns.code) desc=\(ns.localizedDescription)")
            // TCC / permission denials surface here on first run.
            if ns.domain == SCStreamError.errorDomain && ns.code == SCStreamError.Code.userDeclined.rawValue {
                emitState(.needsPermission)
            } else {
                emitState(.failed(ns.localizedDescription))
            }
        }
    }

    private func emitState(_ state: State) {
        DispatchQueue.main.async { self.onState?(state) }
    }

    // MARK: - SCStreamDelegate

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        Task { @MainActor in
            guard self.stream === stream else { return }
            self.stream = nil
            self.gate.stop()
            self.emitState(.failed(error.localizedDescription))
        }
    }

    // MARK: - SCStreamOutput

    func stream(_ stream: SCStream,
                didOutputSampleBuffer sampleBuffer: CMSampleBuffer,
                of type: SCStreamOutputType) {
        guard type == .audio, sampleBuffer.isValid else { return }

        do {
            try sampleBuffer.withAudioBufferList { abl, _ in
                // Stereo arrives as one buffer per channel; mix all of them so
                // sound panned to one side still moves the bars.
                let parts = abl.compactMap { buffer -> Downmix.Part? in
                    guard let data = buffer.mData else { return nil }
                    let count = Int(buffer.mDataByteSize) / MemoryLayout<Float>.size
                    return Downmix.Part(
                        samples: UnsafeBufferPointer(
                            start: data.assumingMemoryBound(to: Float.self), count: count),
                        channels: Int(buffer.mNumberChannels))
                }
                let mono = Downmix.mono(parts)

                if let bands = mono.withUnsafeBufferPointer({ analyzer.process(samples: $0) }) {
                    DispatchQueue.main.async { self.onBands?(bands) }
                }
            }
        } catch {
            NSLog("[MacVisualizer] audio buffer error: %{public}@", "\(error)")
        }
    }
}
