import PlugviewUI
import SwiftUI

/// plugview for iPad: finds `.external` capture cards and plays one through a preview layer.
@main
struct PlugviewApp: App {
    init() {
        BrandFonts.register()
    }

    var body: some Scene {
        WindowGroup {
            PlayerView()
        }
    }
}
