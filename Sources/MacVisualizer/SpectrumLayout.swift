/// Mirror bass at the center and keep every band even on short edges.
enum SpectrumLayout {
    /// Blend nearby frequencies without losing energy at the spectrum boundaries.
    static func softened(_ bands: [Float]) -> [Float] {
        bands.indices.map { i in
            let left = bands[max(0, i - 1)]
            let right = bands[min(bands.count - 1, i + 1)]
            return 0.5 * bands[i] + 0.25 * (left + right)
        }
    }

    static func levels(_ bands: [Float], count: Int) -> [Float] {
        guard !bands.isEmpty, count > 0 else { return [] }
        let half = (count + 1) / 2
        return (0..<count).map { i in
            let slot = half - 1 - min(i, count - 1 - i)
            let start = slot * bands.count / half
            let end = max(start + 1, (slot + 1) * bands.count / half)
            return bands[start..<end].max() ?? 0
        }
    }
}
