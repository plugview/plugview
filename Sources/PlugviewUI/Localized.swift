import Foundation

/// PlugviewUI's resource bundle (fonts and translations).
///
/// Looked up by hand: SwiftPM's `Bundle.module` stops the process when the bundle is missing, as in a terminal-only
/// install that copies just the binary. Text is then English and fonts are the system's.
enum ResourceBundle {
    static let found: Bundle? = {
        let bundleName = "plugview_PlugviewUI.bundle"
        let searchDirectories = [
            Bundle.main.resourceURL, Bundle.main.executableURL?.deletingLastPathComponent(),
            // Tests: the bundle sits next to the test bundle that links this module.
            Bundle(for: BundleToken.self).bundleURL.deletingLastPathComponent(),
        ]
        return searchDirectories.lazy.compactMap { $0.flatMap { Bundle(url: $0.appending(path: bundleName)) } }.first
    }()

    /// Where `localized` reads the tables from; tests point it at one language's `.lproj` folder.
    nonisolated(unsafe) static var strings: Bundle? = found

    private final class BundleToken {}
}

/// `key` in the user's language, from PlugviewUI's tables; the English key when there is no translation.
///
/// SwiftUI looks text literals up in the app's own bundle, so every string PlugviewUI or the apps show goes through
/// this instead. Interpolations become format specifiers in the key: `String` is `%@`, `Int` is `%lld`.
public func localized(_ key: String.LocalizationValue) -> String {
    String(localized: key, bundle: ResourceBundle.strings ?? .main)
}

/// English text made at run time (a preset name, an error), translated when the table has it, else as it is.
public func localized(english text: String) -> String {
    (ResourceBundle.strings ?? .main).localizedString(forKey: text, value: text, table: nil)
}
