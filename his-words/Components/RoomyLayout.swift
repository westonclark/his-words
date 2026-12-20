import SwiftUI

extension EnvironmentValues {
    /// True in a full-size iPad window. Phones, sheets and narrow iPad windows
    /// get the phone layout.
    var isRoomy: Bool { horizontalSizeClass == .regular }

    /// Multiplies the phone's type and control sizes, for reading at iPad distance.
    var typeScale: CGFloat { isRoomy ? 1.25 : 1 }

    /// Space between a screen's content and its sides.
    var pageMargin: CGFloat { isRoomy ? 32 : 20 }
}

extension View {
    /// Holds content to a comfortable width, centred, where there's room to spare.
    /// Phones are narrower than any width used here, so it has no effect on them.
    func centredColumn(_ width: CGFloat) -> some View {
        frame(maxWidth: width).frame(maxWidth: .infinity)
    }
}
