import SwiftUI

extension View {
    /// Liquid Glass on iOS 26 and later. Earlier versions get frosted glass
    /// with a light rim, so the shape looks the same everywhere.
    func liquidGlass<S: InsettableShape>(in shape: S) -> some View {
        modifier(LiquidGlass(shape: shape))
    }
}

private struct LiquidGlass<S: InsettableShape>: ViewModifier {
    let shape: S

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .glassEffect(.regular.interactive(), in: shape)
        } else {
            content
                .background(.ultraThinMaterial, in: shape)
                .overlay(
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(0.35), .white.opacity(0.05)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1
                    )
                )
                .shadow(color: .black.opacity(0.35), radius: 16, y: 8)
        }
    }
}
