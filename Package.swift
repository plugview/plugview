// swift-tools-version: 6.0
import PackageDescription

// Embeds the usage strings macOS shows in the camera/microphone permission prompts; `make app` also copies it into
// plugview.app, so a terminal run and the app share one bundle id and one set of saved settings.
let infoPlistPath = "\(Context.packageDirectory)/Sources/plugview/Resources/Info.plist"

// Swift 6 language mode (complete concurrency checking) plus explicit `any` for existential types.
let strictSettings: [SwiftSetting] = [.enableUpcomingFeature("ExistentialAny")]

let package = Package(
    name: "plugview",
    defaultLocalization: "en",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        .executable(name: "plugview", targets: ["plugview"]),
        // Linked by the iPad app in ios/ (an Xcode project can only depend on library products).
        .library(name: "PlugviewCore", targets: ["PlugviewCore"]),
        .library(name: "PlugviewUI", targets: ["PlugviewUI"]),
        .library(name: "PlugviewCapture", targets: ["PlugviewCapture"]),
    ],
    targets: [
        .target(name: "PlugviewCore", swiftSettings: strictSettings),
        .target(name: "PlugviewCapture", dependencies: ["PlugviewCore"], swiftSettings: strictSettings),
        .target(name: "PlugviewUI", dependencies: ["PlugviewCore"], resources: [.copy("Fonts"), .process("Resources")], swiftSettings: strictSettings),
        .executableTarget(
            name: "plugview",
            dependencies: ["PlugviewCore", "PlugviewCapture", "PlugviewUI"],
            exclude: ["Resources"],
            swiftSettings: strictSettings,
            linkerSettings: [
                .unsafeFlags(["-Xlinker", "-sectcreate", "-Xlinker", "__TEXT", "-Xlinker", "__info_plist", "-Xlinker", infoPlistPath])
            ]
        ),
        .testTarget(name: "PlugviewCoreTests", dependencies: ["PlugviewCore"], swiftSettings: strictSettings),
        .testTarget(name: "PlugviewUITests", dependencies: ["PlugviewUI"], swiftSettings: strictSettings),
        .testTarget(name: "PlugviewCaptureTests", dependencies: ["PlugviewCapture"], swiftSettings: strictSettings),
    ]
)
