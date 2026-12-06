import SwiftUI

extension View {
    /// The look every floating panel over the video shares: dark glass, a hairline edge and a soft shadow.
    func panelChrome(cornerRadius: CGFloat = 14) -> some View {
        background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius))
            .background(Palette.cathode.opacity(0.6), in: RoundedRectangle(cornerRadius: cornerRadius))
            .overlay(RoundedRectangle(cornerRadius: cornerRadius).stroke(.white.opacity(0.1)))
            .shadow(color: .black.opacity(0.35), radius: 16, y: 6)
            .environment(\.colorScheme, .dark)
    }
}
