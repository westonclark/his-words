import SwiftUI

extension View {
    /// Liquid Glass on iOS 26 and later. Earlier versions get frosted glass
    /// with a light rim, so the shape looks the same everywhere. `clear` is
    /// the see-through variant, for small controls that shouldn't stand out.
    func liquidGlass<S: InsettableShape>(in shape: S, clear: Bool = false) -> some View {
        modifier(LiquidGlass(shape: shape, clear: clear))
    }
}

private struct LiquidGlass<S: InsettableShape>: ViewModifier {
    let shape: S
    let clear: Bool

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .glassEffect(clear ? .clear.interactive() : .regular.interactive(), in: shape)
        } else {
            content
                .background(.ultraThinMaterial.opacity(clear ? 0.5 : 1), in: shape)
                .overlay(
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [.white.opacity(clear ? 0.2 : 0.35), .white.opacity(0.05)],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        lineWidth: 1
                    )
                )
                .shadow(color: .black.opacity(clear ? 0 : 0.35), radius: 16, y: 8)
        }
    }
}
