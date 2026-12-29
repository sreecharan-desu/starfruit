import SwiftUI

/// A soft wash of sea glass tapering to lavender at each tip.
struct VisualizerView: View {
    @ObservedObject var model: VisualizerModel

    private let shade = Gradient(stops: [
        .init(color: Color(red: 0.64, green: 0.89, blue: 0.86).opacity(0.38), location: 0),
        .init(color: Color(red: 0.68, green: 0.78, blue: 0.95).opacity(0.17), location: 0.48),
        .init(color: Color(red: 0.79, green: 0.73, blue: 0.98).opacity(0), location: 1)
    ])

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1.0 / 30.0)) { _ in
            Canvas(opaque: false, rendersAsynchronously: false) { ctx, size in
                model.advance()
                guard model.smoothed.contains(where: { $0 > 0 }) else { return }
                let depth = min(72, min(size.width, size.height) * 0.065)
                for length in [size.width, size.height, size.width, size.height] {
                    drawEdge(&ctx, length: length, depth: depth)
                    ctx.translateBy(x: length, y: 0)
                    ctx.rotate(by: .degrees(90))
                }
            }
        }
    }

    private func drawEdge(_ ctx: inout GraphicsContext, length: CGFloat, depth: CGFloat) {
        let count = max(2, Int(length / 16))
        let levels = SpectrumLayout.levels(model.smoothed, count: count)
        // Fade each bar over its own height so even short bars have soft tips.
        for (i, level) in levels.enumerated() {
            let height = CGFloat(level) * depth
            guard height > 0.5 else { continue }
            let x = (CGFloat(i) + 0.5) * length / CGFloat(count)
            let rect = CGRect(x: x - 2.5, y: -2.5, width: 5, height: height + 2.5)
            ctx.opacity = min(1, Double(level) * 2)
            ctx.fill(Path(roundedRect: rect, cornerRadius: 2.5),
                     with: .linearGradient(shade, startPoint: .zero,
                                           endPoint: CGPoint(x: 0, y: height)))
        }
    }
}
