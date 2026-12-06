import Foundation
import Testing

@testable import PlugviewUI

/// Checks the Spanish table that the Mac and iPad apps read their text from.
@Suite struct LocalizationTests {
    /// Every key and value of PlugviewUI's Spanish table.
    static func spanishTable() throws -> [String: String] {
        let bundle = try #require(ResourceBundle.found, "PlugviewUI's resource bundle is missing")
        let url = try #require(bundle.url(forResource: "Localizable", withExtension: "strings", subdirectory: nil, localization: "es"))
        return try #require(NSDictionary(contentsOf: url) as? [String: String])
    }

    /// The format specifiers in `text`, in order (`%%` is a literal percent sign, not a specifier).
    static func specifiers(in text: String) throws -> [String] {
        let pattern = try Regex("%(%|[0-9]*\\$?l{0,2}[@dDiuUxXoOfeEgGcCsSp])")
        return text.matches(of: pattern).map { String(text[$0.range]) }
    }

    @Test func spanishTableIsNotEmpty() throws {
        #expect(try Self.spanishTable().count > 100)
    }

    @Test func spanishKeepsEveryFormatSpecifier() throws {
        for (key, value) in try Self.spanishTable() {
            #expect(try Self.specifiers(in: value) == Self.specifiers(in: key), "\(key)")
        }
    }

    @Test func spanishKeepsTheBrandLowercase() throws {
        for (key, value) in try Self.spanishTable() {
            #expect(!value.contains("Plugview") && !value.contains("PlugView"), "\(key)")
        }
    }

    @Test func specifiersAreFound() throws {
        #expect(try Self.specifiers(in: "Downloading %@… %lld%%") == ["%@", "%lld", "%%"])
    }
}
