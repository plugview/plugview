import CoreText
import Foundation
import SwiftUI

/// Geist and Geist Mono (SIL Open Font License, see Fonts/OFL.txt), shipped in the PlugviewUI resource bundle.
///
/// A terminal-only install copies just the binary, without the bundle; text then falls back to the system font.
public enum BrandFonts {
    /// Makes the bundled fonts available to this process; call once at launch.
    public static func register() {
        guard let fontsDirectory else { return }
        let fontURLs = (try? FileManager.default.contentsOfDirectory(at: fontsDirectory, includingPropertiesForKeys: nil)) ?? []
        for url in fontURLs where url.pathExtension == "ttf" {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }

    /// Geist at `size`; with `textStyle`, it grows and shrinks with the user's text size (Dynamic Type on iPad).
    static func sans(_ size: CGFloat, _ weight: Font.Weight = .regular, relativeTo textStyle: Font.TextStyle? = nil) -> Font {
        custom(weight == .regular ? "Geist-Regular" : weight == .medium ? "Geist-Medium" : "Geist-SemiBold", size: size, relativeTo: textStyle)
    }

    /// Geist Mono at `size`; with `textStyle`, it follows the user's text size like `sans`.
    static func mono(_ size: CGFloat, _ weight: Font.Weight = .semibold, relativeTo textStyle: Font.TextStyle? = nil) -> Font {
        custom(weight == .medium ? "GeistMono-Medium" : "GeistMono-SemiBold", size: size, relativeTo: textStyle)
    }

    /// Fixed by default: the controls bar and the launcher are laid out for one size.
    private static func custom(_ name: String, size: CGFloat, relativeTo textStyle: Font.TextStyle?) -> Font {
        textStyle.map { .custom(name, size: size, relativeTo: $0) } ?? .custom(name, fixedSize: size)
    }

    private static var fontsDirectory: URL? { ResourceBundle.found?.url(forResource: "Fonts", withExtension: nil) }
}
