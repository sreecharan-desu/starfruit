/// Mixes planar or interleaved float audio down to one channel.
enum Downmix {
    struct Part {
        let samples: UnsafeBufferPointer<Float>
        /// Channels interleaved in `samples`.
        let channels: Int
    }

    static func mono(_ parts: [Part]) -> [Float] {
        let usable = parts.filter { $0.channels > 0 }
        let frames = usable.map { $0.samples.count / $0.channels }.min() ?? 0
        let total = usable.reduce(0) { $0 + $1.channels }
        var output = [Float](repeating: 0, count: frames)
        for part in usable {
            for frame in 0..<frames {
                for channel in 0..<part.channels {
                    output[frame] += part.samples[frame * part.channels + channel] / Float(total)
                }
            }
        }
        return output
    }
}
