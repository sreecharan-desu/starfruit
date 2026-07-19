import Foundation
import ScreenCaptureKit
import CoreMedia
import AVFoundation

/// Lightweight file logger so we can inspect capture status even when the app
/// is launched as a bundle (where stderr isn't easily visible).
func vizLog(_ message: String) {
    let line = "[\(Date())] \(message)\n"
    let path = "/tmp/macviz.log"
    if let data = line.data(using: .utf8) {
        if let fh = FileHandle(forWritingAtPath: path) {
            fh.seekToEndOfFile(); fh.write(data); try? fh.close()
        } else {
            try? data.write(to: URL(fileURLWithPath: path))
        }
    }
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

    private var stream: SCStream?
    private let analyzer = AudioAnalyzer(bandCount: VisualizerModel.bandCount)
    private let sampleQueue = DispatchQueue(label: "com.sree.macvisualizer.audio")

    /// Called on the main thread with fresh band magnitudes (0...1).
    var onBands: (([Float]) -> Void)?
    /// Called on the main thread whenever capture state changes.
    var onState: ((State) -> Void)?

    private var lastAudioTime = Date.distantPast

    func start() {
        Task { await self.startCapture() }
    }

    func stop() {
        guard let stream else { return }
        self.stream = nil
        stream.stopCapture { _ in }
        emitState(.idle)
    }

    private func startCapture() async {
        vizLog("startCapture: requesting shareable content…")
        do {
            let content = try await SCShareableContent.excludingDesktopWindows(
                false, onScreenWindowsOnly: false)

            guard let display = content.displays.first else {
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
            self.stream = stream
            vizLog("capture started on display \(display.displayID)")
            emitState(.running)
        } catch {
            let ns = error as NSError
            vizLog("startCapture error: domain=\(ns.domain) code=\(ns.code) desc=\(ns.localizedDescription)")
            // TCC / permission denials surface here on first run.
            if ns.domain == "com.apple.ScreenCaptureKit.SCStreamErrorDomain" || ns.code == -3801 {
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
        emitState(.failed(error.localizedDescription))
    }

    // MARK: - SCStreamOutput

    private var bufferCount = 0

    func stream(_ stream: SCStream,
                didOutputSampleBuffer sampleBuffer: CMSampleBuffer,
                of type: SCStreamOutputType) {
        guard type == .audio, sampleBuffer.isValid else { return }

        do {
            try sampleBuffer.withAudioBufferList { abl, _ in
                guard let buffer = abl.first,
                      let data = buffer.mData else { return }
                let frameCount = Int(buffer.mDataByteSize) / MemoryLayout<Float>.size
                let ptr = data.assumingMemoryBound(to: Float.self)
                let samples = UnsafeBufferPointer(start: ptr, count: frameCount)

                bufferCount += 1
                if bufferCount % 100 == 1 {
                    var sum: Float = 0
                    for k in 0..<frameCount { sum += samples[k] * samples[k] }
                    let rms = frameCount > 0 ? sqrtf(sum / Float(frameCount)) : 0
                    vizLog("audio #\(bufferCount) ch=\(abl.count) frames=\(frameCount) rms=\(rms)")
                }

                if let bands = analyzer.process(samples: samples) {
                    self.lastAudioTime = Date()
                    DispatchQueue.main.async { self.onBands?(bands) }
                }
            }
        } catch {
            NSLog("[MacVisualizer] audio buffer error: %{public}@", "\(error)")
        }
    }
}
