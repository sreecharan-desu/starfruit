import Foundation
import QuartzCore
import Combine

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

    private var lastTick: CFTimeInterval = CACurrentMediaTime()

    /// Called (on the main thread) whenever new analysis is available.
    func setTargets(_ values: [Float]) {
        guard values.count == targets.count else { return }
        targets = SpectrumLayout.softened(values)
    }

    /// Advance the eased values toward the current targets based on elapsed time.
    /// Ease into transients and let notes trail off gradually.
    func advance() {
        let now = CACurrentMediaTime()
        let dt = min(max(now - lastTick, 0), 1.0 / 30.0)
        lastTick = now

        let attackPerSec: Float = 6.0
        let releasePerSec: Float = 2.8

        for i in 0..<smoothed.count {
            let target = targets[i]
            let current = smoothed[i]
            let rate = target > current ? attackPerSec : releasePerSec
            let factor = 1 - exp(-rate * Float(dt))
            let next = current + (target - current) * factor
            smoothed[i] = next < 0.005 ? 0 : next
        }
    }
}
