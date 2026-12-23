// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "UnbloatMyMac",
    platforms: [.macOS(.v26)],
    dependencies: [
        // Sparkle updates, the language picker and window behavior, shared by my Mac apps. Brings Sparkle.
        .package(url: "https://github.com/matguitarist/AppShellKit", from: "0.5.0"),
        // The Activity Log's viewer, shared by my Mac apps.
        .package(url: "https://github.com/matguitarist/LogKit", from: "0.8.0"),
        // The self-test's and snapshots' plumbing, shared by my Mac apps.
        .package(url: "https://github.com/matguitarist/AppTestKit", from: "0.4.0"),
    ],
    targets: [
        // Rules and data logic with no SwiftUI, so tests run without the app.
        .target(name: "UnbloatMyMacKit", dependencies: [.product(name: "LogKit", package: "LogKit")]),
        .executableTarget(
            name: "UnbloatMyMac",
            dependencies: ["UnbloatMyMacKit",
                           .product(name: "AppShellDesign", package: "AppShellKit"),
                           .product(name: "AppShellUpdates", package: "AppShellKit"),
                           .product(name: "LogKitUI", package: "LogKit"),
                           .product(name: "AppTestKit", package: "AppTestKit")],
            // App code runs on the main thread unless you say otherwise.
            swiftSettings: [.defaultIsolation(MainActor.self)],
            // Sparkle.framework sits in Contents/Frameworks (build.sh copies it).
            linkerSettings: [.unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"])]
        ),
        .testTarget(name: "UnbloatMyMacKitTests", dependencies: ["UnbloatMyMacKit", .product(name: "LogKit", package: "LogKit")]),
    ]
)
