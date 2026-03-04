import SwiftUI

struct OverlayView: View {
    let intensity: Double

    @State private var pulseScale: Double = 1.0

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let maxRadius = hypot(size.width, size.height) / 2

            // At full intensity: clear center shrinks to near-nothing, edges go near-opaque
            let innerFraction = 0.7 - (0.65 * intensity * pulseScale)
            let innerRadius = maxRadius * max(innerFraction, 0.02)
            let edgeOpacity = 0.3 + (0.65 * intensity)

            let gradient = Gradient(colors: [
                .red.opacity(0),
                .red.opacity(edgeOpacity * 0.4),
                .red.opacity(edgeOpacity * 0.7),
                .red.opacity(edgeOpacity),
            ])

            let shading = GraphicsContext.Shading.radialGradient(
                gradient,
                center: center,
                startRadius: innerRadius,
                endRadius: maxRadius
            )

            context.fill(Path(CGRect(origin: .zero, size: size)), with: shading)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .onChange(of: animationTier) { _, newTier in
            updatePulse(tier: newTier)
        }
        .onAppear {
            updatePulse(tier: animationTier)
        }
    }

    private enum AnimationTier: Equatable {
        case none, subtle, aggressive
    }

    private var animationTier: AnimationTier {
        if intensity < 0.3 { return .none }
        if intensity < 0.7 { return .subtle }
        return .aggressive
    }

    private func updatePulse(tier: AnimationTier) {
        switch tier {
        case .none:
            withAnimation(.linear(duration: 0.2)) {
                pulseScale = 1.0
            }
        case .subtle:
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                pulseScale = 1.15
            }
        case .aggressive:
            withAnimation(.easeInOut(duration: 0.4).repeatForever(autoreverses: true)) {
                pulseScale = 1.3
            }
        }
    }
}
