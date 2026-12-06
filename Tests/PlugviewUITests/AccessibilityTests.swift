import Foundation
import Testing

@testable import PlugviewUI

/// Contrast of the secondary text, and a Spanish entry for every label the apps show or VoiceOver reads.
@Suite struct AccessibilityTests {
    /// WCAG 2 relative luminance of an sRGB color.
    static func luminance(_ hex: UInt32) -> Double {
        let channels = [hex >> 16, hex >> 8, hex].map { Double($0 & 0xFF) / 255 }
        let linear = channels.map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
        return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
    }

    static func contrast(_ first: UInt32, _ second: UInt32) -> Double {
        let (lighter, darker) = (max(luminance(first), luminance(second)), min(luminance(first), luminance(second)))
        return (lighter + 0.05) / (darker + 0.05)
    }

    @Test func mutedTextMeetsAAOnEveryBrandSurface() {
        for background in [BrandColors.cathode, BrandColors.surface, BrandColors.raised, BrandColors.glow] {
            #expect(Self.contrast(BrandColors.muted, background) >= 4.5, "\(String(background, radix: 16))")
            #expect(Self.contrast(BrandColors.mutedIncreasedContrast, background) >= 7, "\(String(background, radix: 16))")
        }
    }

    /// Every `localized("…")` literal without interpolation in the apps' sources, which must all be in the Spanish table.
    @Test func everyLiteralKeyHasASpanishEntry() throws {
        let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let table = try LocalizationTests.spanishTable()
        // Recording's "REC" reads the same in Spanish.
        let sameInSpanish: Set = ["REC"]
        let pattern = try Regex(#"localized\("((?:[^"\\]|\\.)*)"\)"#)
        var missing: [String] = []
        var checkedCount = 0
        for folder in ["Sources/PlugviewUI", "Sources/plugview", "ios/plugview"] {
            let files = FileManager.default.enumerator(at: root.appending(path: folder), includingPropertiesForKeys: nil)
            for case let file as URL in files ?? FileManager.DirectoryEnumerator() where file.pathExtension == "swift" {
                for match in try String(contentsOf: file, encoding: .utf8).matches(of: pattern) {
                    guard let key = match.output[1].substring.map(String.init), !key.contains("\\("), !sameInSpanish.contains(key) else { continue }
                    checkedCount += 1
                    let unescaped = key.replacingOccurrences(of: "\\n", with: "\n")
                    if table[unescaped] == nil { missing.append("\(file.lastPathComponent): \(key)") }
                }
            }
        }
        #expect(checkedCount > 150)
        #expect(missing.isEmpty, "\(missing)")
    }
}
