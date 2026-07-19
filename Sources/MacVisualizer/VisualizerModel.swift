import Foundation
import QuartzCore

/// Shared state between the audio pipeline (producer) and the SwiftUI view (consumer).
///
/// The audio thread writes `targets` (the latest per-band magnitudes). The view reads
/// `smoothed` every animation frame and eases toward `targets` so the bars bounce and
/// decay smoothly, independent of the (irregular) audio callback rate.
final class VisualizerModel: ObservableObject {

    /// Number of frequency bands / bars.
    static let bandCount = 40

    /// Latest raw magnitudes from the analyzer (0...1). Written on the main thread.
    private(set) var targets = [Float](repeating: 0, count: VisualizerModel.bandCount)

    /// Eased values actually drawn. Mutated inside the render loop.
    private(set) var smoothed = [Float](repeating: 0, count: VisualizerModel.bandCount)

    /// Whether we are currently receiving audio (used to fade to an idle state).
    @Published var isActive = false

    private var lastTick: CFTimeInterval = CACurrentMediaTime()

    /// Called (on the main thread) whenever new analysis is available.
    func setTargets(_ values: [Float]) {
        guard values.count == targets.count else { return }
        targets = values
    }

    /// Advance the eased values toward the current targets based on elapsed time.
    /// Fast attack (bars jump up quickly) and slower release (they fall gracefully).
    func advance() {
        let now = CACurrentMediaTime()
        let dt = min(max(now - lastTick, 0), 1.0 / 30.0)
        lastTick = now

        let attackPerSec: Float = 15.0   // how fast bars rise
        let releasePerSec: Float = 5.0    // how fast bars fall (slow = calm)

        for i in 0..<smoothed.count {
            let target = targets[i]
            let current = smoothed[i]
            let rate = target > current ? attackPerSec : releasePerSec
            let factor = 1 - exp(-rate * Float(dt))
            smoothed[i] = current + (target - current) * factor
        }
    }
}
