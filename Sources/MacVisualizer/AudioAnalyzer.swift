import Foundation
import Accelerate

/// Turns raw PCM samples into a small set of smoothed, log-spaced frequency-band
/// magnitudes suitable for driving a bar visualizer.
final class AudioAnalyzer {

    private let fftSize = 1024
    private let log2n: vDSP_Length
    private let fftSetup: FFTSetup
    private let bandCount: Int

    private var window: [Float]
    private var realp: [Float]
    private var imagp: [Float]

    // Ring buffer so we always analyze a full `fftSize` frame even when the
    // audio callback hands us odd chunk sizes.
    private var ring: [Float]
    private var ringFill = 0

    // Precomputed [startBin, endBin) for each output band (log spaced).
    private let bandRanges: [(Int, Int)]

    init(bandCount: Int) {
        self.bandCount = bandCount
        self.log2n = vDSP_Length(log2(Float(fftSize)))
        self.fftSetup = vDSP_create_fftsetup(log2n, FFTRadix(kFFTRadix2))!
        self.window = [Float](repeating: 0, count: fftSize)
        self.realp = [Float](repeating: 0, count: fftSize / 2)
        self.imagp = [Float](repeating: 0, count: fftSize / 2)
        self.ring = [Float](repeating: 0, count: fftSize)

        vDSP_hann_window(&window, vDSP_Length(fftSize), Int32(vDSP_HANN_NORM))

        // Log-spaced band edges across the usable spectrum (skip DC bin).
        let bins = fftSize / 2
        let minBin = 1
        let maxBin = bins
        var ranges: [(Int, Int)] = []
        for b in 0..<bandCount {
            let f0 = Float(b) / Float(bandCount)
            let f1 = Float(b + 1) / Float(bandCount)
            let start = Int(Float(minBin) * powf(Float(maxBin) / Float(minBin), f0))
            var end = Int(Float(minBin) * powf(Float(maxBin) / Float(minBin), f1))
            end = max(end, start + 1)
            ranges.append((min(start, bins - 1), min(end, bins)))
        }
        self.bandRanges = ranges
    }

    deinit {
        vDSP_destroy_fftsetup(fftSetup)
    }

    /// Feed interleaved-or-mono float samples (single channel expected).
    /// Returns band magnitudes (0...1) once a full frame is available, else nil.
    func process(samples: UnsafeBufferPointer<Float>) -> [Float]? {
        var result: [Float]? = nil
        var idx = 0
        while idx < samples.count {
            let space = fftSize - ringFill
            let take = min(space, samples.count - idx)
            for k in 0..<take {
                ring[ringFill + k] = samples[idx + k]
            }
            ringFill += take
            idx += take

            if ringFill == fftSize {
                result = analyzeFrame()
                // 50% overlap: keep the second half for continuity.
                let half = fftSize / 2
                for k in 0..<half { ring[k] = ring[half + k] }
                ringFill = half
            }
        }
        return result
    }

    private func analyzeFrame() -> [Float] {
        var windowed = [Float](repeating: 0, count: fftSize)
        vDSP_vmul(ring, 1, window, 1, &windowed, 1, vDSP_Length(fftSize))

        var magnitudes = [Float](repeating: 0, count: fftSize / 2)

        windowed.withUnsafeMutableBufferPointer { wptr in
            wptr.baseAddress!.withMemoryRebound(to: DSPComplex.self, capacity: fftSize / 2) { typedPtr in
                realp.withUnsafeMutableBufferPointer { rp in
                    imagp.withUnsafeMutableBufferPointer { ip in
                        var split = DSPSplitComplex(realp: rp.baseAddress!, imagp: ip.baseAddress!)
                        vDSP_ctoz(typedPtr, 2, &split, 1, vDSP_Length(fftSize / 2))
                        vDSP_fft_zrip(fftSetup, &split, 1, log2n, FFTDirection(FFT_FORWARD))
                        vDSP_zvmags(&split, 1, &magnitudes, 1, vDSP_Length(fftSize / 2))
                    }
                }
            }
        }

        // Convert power -> dB-ish scaled magnitude, then bucket into bands.
        var bands = [Float](repeating: 0, count: bandCount)
        let scale = 1.0 / Float(fftSize)
        for (b, range) in bandRanges.enumerated() {
            var peak: Float = 0
            for bin in range.0..<range.1 {
                peak = max(peak, magnitudes[bin])
            }
            // magnitudes are power; take sqrt for amplitude.
            let amp = sqrtf(peak) * scale
            // Perceptual log compression.
            let db = 20 * log10f(amp + 1e-9)
            // Wider, more sensitive window: [-65dB, -20dB] -> [0, 1].
            var norm = (db + 65) / 45
            norm = min(max(norm, 0), 1)
            // High-frequency tilt: highs carry less energy, so lift them a bit
            // to keep the whole spectrum lively instead of bass-dominated.
            let tilt = 1.0 + 0.9 * (Float(b) / Float(bandCount))
            norm = min(norm * tilt, 1)
            bands[b] = norm
        }
        return bands
    }
}
