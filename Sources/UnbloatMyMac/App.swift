import AppKit
import AppShellUpdates
import AppTestKit
import SwiftUI
import UnbloatMyMacKit

// UnbloatMyMac
//   UnbloatMyMac                      the app, changing this Mac
//   APP_STORE=<file> UnbloatMyMac     a pretend Mac (MockBackend) with its journal in <file> (in /tmp) and its log next to it; never touches the system
//   APP_SNAPSHOT=<dir> UnbloatMyMac   save a PNG of every sidebar page and Settings tab in light and dark mode, then quit
//   APP_SEED=1 UnbloatMyMac           with APP_STORE: a pretend Mac with some tweaks on and some staged (tools/snap.sh)
//   UnbloatMyMac --selftest           run the self-test on a pretend Mac and quit with 0 or 1 (tools/selftest.sh)
//   APP_ACCENT=<id> UnbloatMyMac      run with another accent from Theme.all (UI/Theme.swift)
//   APP_GRID=1 UnbloatMyMac           draw the 8 pt grid and the layout probes over the window

/// The app. Main (CLI.swift) starts it unless the command line tool runs.
struct UnbloatMyMacApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var model = AppModel(engine: Store.makeEngine(), installer: Store.makeInstaller())

    var body: some Scene {
        Window("UnbloatMyMac", id: "main") {
            ContentView()
                .environment(model)
                .whatsNew(app: "UnbloatMyMac", repository: "matguitarist/UnbloatMyMac")
                .themed()
                .overlay { if GridOverlay.enabled { GridOverlay() } }
                .frame(minWidth: 920, minHeight: 560)  // the Activity Log fits with its inspector open
        }
        .defaultSize(width: 1080, height: 760)
        .windowToolbarStyle(.unified)
        .commands {
            SidebarCommands()
            ToolbarCommands()
            CommandGroup(replacing: .newItem) {}
            StandardCommands(app: "UnbloatMyMac", repository: "matguitarist/UnbloatMyMac",
                             updates: AppUpdates(isAvailable: AppUpdater.shared.isAvailable) { AppUpdater.shared.checkForUpdates() },
                             help: .window(HelpView.windowID),
                             log: .page { model.sidebar = .log }, logShortcut: KeyboardShortcut("l"))
            PageCommands(pages: SidebarItem.allCases, title: \.title) { model.sidebar = $0 }
            CommandGroup(after: .appInfo) {
                if model.commandLineToolInstalled {
                    Button("Uninstall Command Line Tool…") { Task { await model.uninstallCommandLineTool() } }
                } else {
                    Button("Install Command Line Tool…") { Task { await model.installCommandLineTool() } }
                }
            }
            CommandGroup(after: .textEditing) {
                Button("Search Tweaks and Apps") { model.focusSearch() }
                    .keyboardShortcut("f", modifiers: [.command, .option])
            }
            CommandGroup(replacing: .importExport) {
                Button("Export Tweaks…") { model.exportWithPanel() }
                    .keyboardShortcut("e", modifiers: [.command, .shift])
                Button("Import Tweaks…") { model.importWithPanel() }
                    .keyboardShortcut("i", modifiers: [.command, .shift])
                Divider()
                Button("Back Up Settings…") { model.backUpWithPanel() }
                    .keyboardShortcut("b", modifiers: [.command, .shift])
                Button("Restore Settings…") { model.restoreWithPanel() }
                    .keyboardShortcut("r", modifiers: [.command, .shift])
                    .disabled(model.isBusy)
                Divider()
                Button("Export Activity Log…") { model.exportLogWithPanel() }
                    .keyboardShortcut("e", modifiers: [.command, .option])
                    .disabled(model.logEntries.isEmpty)
                Button("Clear Activity Log…") { model.sidebar = .log; model.confirmClearLog = true }
                    .keyboardShortcut("k", modifiers: [.command, .option])
                    .disabled(model.logEntries.isEmpty)
            }
            CommandGroup(after: .sidebar) {
                Button(model.showLogInspector ? "Hide Log Inspector" : "Show Log Inspector") {
                    model.sidebar = .log
                    model.showLogInspector.toggle()
                }
                .keyboardShortcut("i", modifiers: [.command, .control])
            }
            CommandMenu("Changes") {
                Button("Set Up for Me…") { model.openSetup() }
                    .keyboardShortcut("s", modifiers: [.command, .option])
                    .disabled(model.isBusy)
                Divider()
                Button("Review Changes…") { model.review() }
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(model.staged.isEmpty || model.isBusy)
                Button("Discard Changes") { model.discard() }
                    .keyboardShortcut(.delete, modifiers: [.command, .option])
                    .disabled(model.staged.isEmpty)
                Divider()
                Menu("Add Preset") {
                    ForEach(Array(Catalog.presets.enumerated()), id: \.element.id) { index, preset in
                        Button(preset.title) { model.stage(preset) }
                            .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: [.command, .option])
                    }
                }
                Divider()
                Button("Refresh") { Task { await model.refresh(); await model.refreshApps() } }
                    .keyboardShortcut("r")
                Button("Install Recommended Apps…") { model.reviewInstallRecommended() }
                    .keyboardShortcut("i", modifiers: [.command, .option])
                    .disabled(model.apps.homebrew == nil || model.missingRecommended.isEmpty || !model.appsWorking.isEmpty)
                Button("Check for App Updates") { model.sidebar = .apps; Task { await model.checkAppUpdates(fetch: true) } }
                    .keyboardShortcut("u", modifiers: [.command, .option])
                    .disabled(model.apps.homebrew == nil || model.checkingAppUpdates || !model.appsWorking.isEmpty)
                Button("Update All Apps") { model.sidebar = .apps; Task { await model.update(model.updatableApps) } }
                    .keyboardShortcut("u", modifiers: [.command, .option, .shift])
                    .disabled(model.updatableApps.isEmpty || !model.appsWorking.isEmpty)
                Button("Review Leftovers from Deleted Apps…") { Task { await model.reviewLeftovers() } }
                    .keyboardShortcut("l", modifiers: [.command, .option])
                    .disabled(model.isBusy)
                Button("Review Xcode Device Support…") { Task { await model.reviewDeviceSupport() } }
                    .keyboardShortcut("l", modifiers: [.command, .option, .shift])
                    .disabled(model.isBusy)
                Button("Review Old Installers…") { Task { await model.reviewFiles("oldInstallers") } }
                    .keyboardShortcut("i", modifiers: [.command, .option, .shift])
                    .disabled(model.isBusy)
                Button("Review Project Build Files…") { Task { await model.reviewFiles("buildArtifacts") } }
                    .keyboardShortcut("b", modifiers: [.command, .option, .shift])
                    .disabled(model.isBusy)
                Button("Add Project Folder…") { model.addProjectFolderWithPanel() }
                    .keyboardShortcut("p", modifiers: [.command, .option, .shift])
                    .disabled(model.isBusy)
                Button("Undo Everything…") { model.sidebar = .history; model.confirmUndoAll = true }
                    .keyboardShortcut("z", modifiers: [.command, .option])
                    .disabled(model.applied.isEmpty && model.launchItemsDisabledByApp.isEmpty)
            }
        }

        Window("UnbloatMyMac Help", id: HelpView.windowID) {
            HelpView()
                .themed()
                .frame(minWidth: 640, minHeight: 420)
        }
        .defaultSize(width: 900, height: 640)
        .commandsRemoved()  // opened from the Help menu, not listed under Window

        Settings {
            SettingsView()
                .environment(model)
                .themed()
        }
        .windowResizability(.contentSize)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Started from a terminal, the process is not a foreground app yet.
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
        _ = AppUpdater.shared
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

/// Where the undo journal lives: ~/Library/Application Support/UnbloatMyMac/journal.json.
/// With APP_STORE set, the app runs on a pretend Mac and never changes the system.
enum Store {
    /// True when APP_STORE points somewhere else (tests, snapshots, self-test).
    static var isOverridden: Bool { TestRun.isTestRun() }

    static var folder: URL {
        let dir = URL.applicationSupportDirectory.appending(path: "UnbloatMyMac", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// APP_STORE in /tmp, or the real journal. Exits with 1 when APP_STORE points anywhere else.
    static var url: URL { TestRun.store() ?? folder.appending(path: "journal.json") }

    /// The Activity Log: activity.log next to the journal (next to APP_STORE on a pretend Mac).
    static var logURL: URL {
        url.deletingLastPathComponent().appending(path: url.deletingPathExtension().lastPathComponent == "journal"
            ? "activity.log" : url.deletingPathExtension().lastPathComponent + ".log")
    }

    /// One log for the app and the command line tool; each line says which wrote it.
    static let log = ActivityLog(url: logURL, origin: CLI.shouldRun(CommandLine.arguments) ? .commandLine : .app)

    static func makeInstaller() -> AppInstaller {
        if isOverridden {
            let noBrew = ProcessInfo.processInfo.environment["APP_NO_BREW"] == "1"
            return AppInstaller(packages: MockPackageManager(seeded: TestRun.isSeeded(), homebrew: !noBrew), log: log)
        }
        return AppInstaller(packages: Homebrew(), log: log)
    }

    static func makeEngine() -> Engine {
        if isOverridden {
            return Engine(backend: MockBackend(seeded: TestRun.isSeeded()), journalURL: url, log: log)
        }
        let engine = Engine(backend: MacBackend(supportFolder: folder), journalURL: url, log: log)
        // The command line tool measures the folders added in the app too.
        engine.projectFolders = UserDefaults.standard.stringArray(forKey: "projectFolders") ?? []
        return engine
    }
}
