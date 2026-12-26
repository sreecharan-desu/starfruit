import SwiftUI

/// Full-screen ambient overlay: translucent bars radiate inward from all four
/// edges of the screen and fade to fully transparent toward the center, so the
/// middle of the screen stays clear and usable.
struct VisualizerView: View {
    @ObservedObject var model: VisualizerModel

    // Inward white fade (edge -> center), ending fully transparent.
    private let edgeShade = Gradient(stops: [
        .init(color: Color.white.opacity(0.55), location: 0.0),
        .init(color: Color.white.opacity(0.18), location: 0.5),
        .init(color: Color.white.opacity(0.0),  location: 1.0)
    ])

    private let thickness: CGFloat = 4
    private let gap: CGFloat = 14

    var body: some View {
        // Cap the redraw at ~30fps to keep the overlay lightweight — a
        // full-screen transparent layer at 120Hz is what caused the lag.
        TimelineView(.periodic(from: .now, by: 1.0 / 30.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            // Synchronous: advance() shares state with the main thread.
            Canvas(opaque: false, rendersAsynchronously: false) { ctx, size in
                model.advance()
                let maxDepth = min(size.width, size.height) * 0.11

                drawEdge(&ctx, size: size, edge: .bottom, maxDepth: maxDepth, time: t)
                drawEdge(&ctx, size: size, edge: .top,    maxDepth: maxDepth, time: t)
                drawEdge(&ctx, size: size, edge: .left,   maxDepth: maxDepth, time: t)
                drawEdge(&ctx, size: size, edge: .right,  maxDepth: maxDepth, time: t)
            }
        }
    }

    private enum Edge { case bottom, top, left, right }

    private func drawEdge(_ ctx: inout GraphicsContext, size: CGSize,
                          edge: Edge, maxDepth: CGFloat, time: TimeInterval) {
        // Symmetric spectrum: bass in the center of each edge, highs toward corners.
        let source = model.smoothed
        guard source.count > 1 else { return }
        let half = Array(source.prefix(source.count / 2))
        let base = Array(half.reversed()) + half
        let m = base.count
        let idle = !model.isActive

        let horizontal = (edge == .bottom || edge == .top)
        let length = horizontal ? size.width : size.height
        let pitch = thickness + gap
        let n = max(2, Int(length / pitch))

        // Build one combined path for the whole edge (cheap to fill).
        var combined = Path()
        for i in 0..<n {
            let frac = Float(i) / Float(n - 1)
            let idx = min(m - 1, Int(frac * Float(m - 1)))
            var level = CGFloat(base[idx])
            if idle {
                let breathe = (sin(time * 1.1 + Double(i) * 0.35) * 0.5 + 0.5) * 0.05
                level = max(level, CGFloat(breathe))
            }
            let depth = max(1.5, pow(level, 1.1) * maxDepth)
            let along = CGFloat(i) * pitch

            let rect: CGRect
            switch edge {
            case .bottom: rect = CGRect(x: along, y: size.height - depth, width: thickness, height: depth)
            case .top:    rect = CGRect(x: along, y: 0, width: thickness, height: depth)
            case .left:   rect = CGRect(x: 0, y: along, width: depth, height: thickness)
            case .right:  rect = CGRect(x: size.width - depth, y: along, width: depth, height: thickness)
            }
            combined.addRoundedRect(in: rect, cornerSize: CGSize(width: thickness / 2, height: thickness / 2))
        }

        // Inward gradient (opaque at the edge -> transparent toward center).
        let start: CGPoint
        let end: CGPoint
        switch edge {
        case .bottom: start = CGPoint(x: 0, y: size.height); end = CGPoint(x: 0, y: size.height - maxDepth)
        case .top:    start = CGPoint(x: 0, y: 0);           end = CGPoint(x: 0, y: maxDepth)
        case .left:   start = CGPoint(x: 0, y: 0);           end = CGPoint(x: maxDepth, y: 0)
        case .right:  start = CGPoint(x: size.width, y: 0);  end = CGPoint(x: size.width - maxDepth, y: 0)
        }
        let shading = GraphicsContext.Shading.linearGradient(edgeShade, startPoint: start, endPoint: end)

        // Single fill, no per-frame blur — the gradient fade already gives a
        // soft look without the heavy full-screen blur that caused lag.
        ctx.fill(combined, with: shading)
    }
}
