import XCTest
@testable import MacVisualizer

final class DownmixTests: XCTestCase {
    private func mix(_ buffers: [([Float], Int)]) -> [Float] {
        let pointers = buffers.map { values, channels -> (UnsafeMutableBufferPointer<Float>, Int) in
            let pointer = UnsafeMutableBufferPointer<Float>.allocate(capacity: values.count)
            _ = pointer.initialize(from: values)
            return (pointer, channels)
        }
        defer { pointers.forEach { $0.0.deallocate() } }
        return Downmix.mono(pointers.map {
            Downmix.Part(samples: UnsafeBufferPointer($0.0), channels: $0.1)
        })
    }

    func testPlanarStereoKeepsTheRightChannel() {
        XCTAssertEqual(mix([([0, 0], 1), ([1, -1], 1)]), [0.5, -0.5])
    }

    func testInterleavedStereo() {
        XCTAssertEqual(mix([([1, 0, 0, 1], 2)]), [0.5, 0.5])
    }

    func testEmptyInput() {
        XCTAssertEqual(mix([]), [])
    }
}

final class CaptureGateTests: XCTestCase {
    func testStopCancelsAPendingStart() {
        var gate = CaptureGate()
        let first = gate.start()!
        gate.stop()
        XCTAssertFalse(gate.isCurrent(first))
    }

    func testRestartMakesTheOlderAttemptStale() {
        var gate = CaptureGate()
        let first = gate.start()!
        XCTAssertNil(gate.start())
        gate.stop()
        let second = gate.start()!
        XCTAssertFalse(gate.isCurrent(first))
        XCTAssertTrue(gate.isCurrent(second))
    }
}

final class AudioAnalyzerTests: XCTestCase {
    private func bands(_ samples: [Float]) -> [Float]? {
        let analyzer = AudioAnalyzer(bandCount: VisualizerModel.bandCount)
        return samples.withUnsafeBufferPointer { analyzer.process(samples: $0) }
    }

    func testWaitsForAFullFrame() {
        XCTAssertNil(bands([Float](repeating: 0, count: 1023)))
    }

    func testSilenceIsFlat() {
        XCTAssertEqual(
            bands([Float](repeating: 0, count: 1024)),
            [Float](repeating: 0, count: VisualizerModel.bandCount))
    }

    func testAToneLightsItsOwnBand() throws {
        // Exactly 32 cycles per frame lands on FFT bin 32, inside band 22.
        let tone = (0..<1024).map { 0.5 * sin(2 * Float.pi * 32 * Float($0) / 1024) }
        let result = try XCTUnwrap(bands(tone))
        XCTAssertEqual(result[22], 1, accuracy: 0.001)
        XCTAssertEqual(result[5], 0, accuracy: 0.001)
    }
}
