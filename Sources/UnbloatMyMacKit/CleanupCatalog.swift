import Foundation

/// What the Storage page can clean.
public extension Catalog {
    static let cleanup: [CleanupTarget] = [
        // Apps and System
        CleanupTarget(id: "caches", title: "App Caches", detail: "Files apps keep to load faster. They rebuild them as needed.",
                      symbol: "archivebox", kind: .contents(["~/Library/Caches"]),
                      // macOS protects Apple's caches and recreates them at once.
                      keeps: ["com.apple.", "CloudKit", "familycircled"]),
        CleanupTarget(id: "chromiumCaches", title: "Web App Caches",
                      detail: "Caches that Slack, Discord, VS Code, and other apps built on Chrome keep in Application Support. They rebuild them.",
                      symbol: "globe", kind: .chromiumCaches("~/Library/Application Support")),
        CleanupTarget(id: "logs", title: "Logs", detail: "Diagnostic logs written by apps.",
                      symbol: "doc.text", kind: .contents(["~/Library/Logs"])),
        CleanupTarget(id: "savedState", title: "Saved Window States",
                      detail: "What apps saved to reopen their windows where you left them. Apps open with fresh windows next time.",
                      symbol: "macwindow.on.rectangle", kind: .contents(["~/Library/Saved Application State"])),
        CleanupTarget(id: "leftovers", title: "Leftovers from Deleted Apps",
                      detail: "Settings and data of apps that are no longer installed and that nothing touched in 30 days. Review them one by one.",
                      symbol: "shippingbox", kind: .leftovers),
        CleanupTarget(id: "installers", title: "macOS Installers", detail: "Install macOS apps left in Applications.",
                      symbol: "arrow.down.app", kind: .matching(folder: "/Applications", prefixes: ["Install macOS"])),
        CleanupTarget(id: "oldInstallers", title: "Old Installers",
                      detail: "Disk images and installer packages over 20 MB left in Downloads or on the Desktop after you installed the app. Ones you made yourself are listed but not picked.",
                      symbol: "externaldrive.badge.minus", kind: .installers),
        CleanupTarget(id: "iosUpdates", title: "iPhone and iPad Updates", detail: "Software update files Finder downloaded for your devices.",
                      symbol: "arrow.triangle.2.circlepath",
                      kind: .contents(["~/Library/iTunes/iPhone Software Updates", "~/Library/iTunes/iPad Software Updates"])),
        CleanupTarget(id: "aiModels", title: "Apple Intelligence Models",
                      detail: "Language, image, and photo models in /System/Library/AssetsV2. System Integrity Protection keeps any app from deleting them; turning off Apple Intelligence in System Settings makes macOS remove them.",
                      symbol: "apple.intelligence",
                      kind: .contents(Catalog.modelFolders), settingsPane: "com.apple.Siri-Settings.extension"),
        CleanupTarget(id: "snapshots", title: "Time Machine Local Snapshots", detail: "Hourly snapshots kept on this disk. Deleted at once; your backups are not touched.",
                      symbol: "clock.arrow.circlepath",
                      kind: .command(count: "tmutil listlocalsnapshots / 2>/dev/null | grep -c com.apple; true",
                                     run: "tmutil deletelocalsnapshots /", admin: true)),
        // Developer Files
        CleanupTarget(id: "derivedData", title: "Xcode Derived Data", detail: "Build products and indexes. Xcode rebuilds them.",
                      symbol: "hammer", kind: .contents(["~/Library/Developer/Xcode/DerivedData"]), group: .developer),
        CleanupTarget(id: "deviceSupport", title: "Xcode Device Support",
                      detail: "Debug symbols Xcode copies from each iPhone, iPad, and Watch version you connect. The newest for each device stays unless you pick it.",
                      symbol: "iphone", kind: .deviceSupport, group: .developer),
        CleanupTarget(id: "buildArtifacts", title: "Project Build Files",
                      detail: "node_modules, target, .build, and other folders builds leave in your projects in Developer, Projects, Code, src, or folders you add. Projects you changed in the last week are listed but not picked.",
                      symbol: "folder.badge.gearshape", kind: .buildArtifacts, group: .developer),
        CleanupTarget(id: "simulatorCaches", title: "Simulator Caches", detail: "Caches the iOS Simulator rebuilds when it starts.",
                      symbol: "ipad.and.iphone", kind: .contents(["~/Library/Developer/CoreSimulator/Caches"]), group: .developer),
        CleanupTarget(id: "simulators", title: "Unavailable Simulators", detail: "Simulators for runtimes that are no longer installed. Deleted at once.",
                      symbol: "xmark.rectangle.portrait",
                      kind: .command(count: "[ -x /usr/bin/xcrun ] && xcode-select -p >/dev/null 2>&1 && xcrun simctl list devices unavailable 2>/dev/null | grep -c '(unavailable'; true",
                                     run: "xcrun simctl delete unavailable", admin: false), group: .developer),
        CleanupTarget(id: "devCaches", title: "Package Manager Caches",
                      detail: "Downloads that npm, Bun, pnpm, Yarn, uv, pip, Cargo, Go, Gradle, NuGet, and pre-commit keep outside Library. They download them again when a project needs them. Homebrew’s and CocoaPods’ are in App Caches.",
                      symbol: "shippingbox.and.arrow.backward",
                      kind: .contents(Catalog.packageCaches), group: .developer),
        // Privacy Traces
        CleanupTarget(id: "downloadHistory", title: "Download History",
                      detail: "macOS keeps a record of every file you downloaded, with the website it came from. Cleared at once; the files you downloaded stay.",
                      symbol: "arrow.down.circle",
                      kind: .command(count: "sqlite3 \"$HOME/Library/Preferences/com.apple.LaunchServices.QuarantineEventsV2\" 'SELECT COUNT(*) FROM LSQuarantineEvent' 2>/dev/null; true",
                                     run: "sqlite3 \"$HOME/Library/Preferences/com.apple.LaunchServices.QuarantineEventsV2\" 'DELETE FROM LSQuarantineEvent; VACUUM;'",
                                     admin: false), group: .privacy),
        CleanupTarget(id: "recentItems", title: "Recent Items",
                      detail: "The lists behind Apple menu > Recent Items and each app’s Open Recent menu. Favorites in the Finder sidebar stay. Open apps may keep their list until you log out.",
                      symbol: "clock", kind: .matching(folder: "~/Library/Application Support/com.apple.sharedfilelist",
                                                      prefixes: ["com.apple.LSSharedFileList.Recent",
                                                                 "com.apple.LSSharedFileList.ApplicationRecentDocuments"]),
                      group: .privacy),
    ]

    /// Caches package managers keep in your home folder, outside ~/Library/Caches.
    static let packageCaches = ["~/.npm/_cacache", "~/.bun/install/cache", "~/Library/pnpm/store",
                                "~/.cargo/registry/cache", "~/go/pkg/mod/cache/download", "~/.gradle/caches",
                                "~/.yarn/berry/cache", "~/.cache/uv", "~/.cache/pip", "~/.nuget/packages", "~/.cache/pre-commit"]
}

public extension Catalog {
    /// Where macOS keeps Apple Intelligence models. Protected by SIP: measured, never deleted.
    static let modelFolders: [String] = [
        "com_apple_MobileAsset_UAF_FM_GenerativeModels", "com_apple_MobileAsset_UAF_FM_Visual",
        "com_apple_MobileAsset_UAF_FM_CodeLM", "com_apple_MobileAsset_UAF_FM_Overrides",
        "com_apple_MobileAsset_UAF_Photos_MagicCleanup", "com_apple_MobileAsset_UAF_Photos_SpatialPhotosRelive",
        "com_apple_MobileAsset_UAF_Handwriting_Synthesis", "com_apple_MobileAsset_UAF_IF_Planner",
        "com_apple_MobileAsset_UAF_Shortcuts_Generator", "com_apple_MobileAsset_UAF_Siri_AnswerSynthesis",
    ].map { "/System/Library/AssetsV2/" + $0 }
}
