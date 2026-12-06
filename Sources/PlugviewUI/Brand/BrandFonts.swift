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

    static func sans(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .custom(weight == .regular ? "Geist-Regular" : weight == .medium ? "Geist-Medium" : "Geist-SemiBold", fixedSize: size)
    }

    static func mono(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
        .custom(weight == .medium ? "GeistMono-Medium" : "GeistMono-SemiBold", fixedSize: size)
    }

    private static var fontsDirectory: URL? { ResourceBundle.found?.url(forResource: "Fonts", withExtension: nil) }
}
