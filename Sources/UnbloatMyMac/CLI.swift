import Foundation
import UnbloatMyMacKit

/// The command line tool. The app binary runs it when the first argument is a command:
///   unbloatmymac list [words] [--json]
///   unbloatmymac status [--json]
///   unbloatmymac apply <id>... [--yes] [--dry-run] [--json]
///   unbloatmymac undo <id>... [--yes] [--dry-run] [--json]
///   unbloatmymac preset <recommended|privacy|performance|windows> [--yes] [--dry-run] [--json]
///   unbloatmymac presets [--json]
///   unbloatmymac revert [--yes] [--json]          undo everything
///   unbloatmymac export <file>
///   unbloatmymac import <file> [--yes] [--dry-run] [--json]
///   unbloatmymac storage [--json]                 what can be cleaned, with sizes
///   unbloatmymac clean <id>... [--yes] [--dry-run] [--json]
///   unbloatmymac apps [--json]                    recommended apps and tools
///   unbloatmymac install <app>... | --recommended [--no-shell] [--yes] [--dry-run]
///   unbloatmymac uninstall <app>... [--yes]
/// Changes ask "Apply? [y/N]" in a terminal; scripts pass --yes. Exit codes:
/// 0 ok, 1 some changes failed, 2 bad usage, 3 declined.
enum CLI {
    static let commands: Set<String> = ["list", "status", "apply", "undo", "preset", "presets", "revert",
                                        "export", "import", "backup", "restore", "apps", "install", "uninstall",
                                        "outdated", "update", "storage", "clean", "--login-check", "help", "--help", "-h", "--version"]

    static func shouldRun(_ arguments: [String]) -> Bool {
        arguments.count > 1 && commands.contains(arguments[1])
    }

    private struct Options {
        var json = false
        var yes = false
        var dryRun = false
        var recommended = false
        var shell = true
        var all = false
        var words: [String] = []
    }

    static func run(_ arguments: [String]) -> Int32 {
        var options = Options()
        for word in arguments.dropFirst(2) {
            switch word {
            case "--json": options.json = true
            case "--yes", "-y": options.yes = true
            case "--dry-run", "-n": options.dryRun = true
            case "--recommended": options.recommended = true
            case "--no-shell": options.shell = false
            case "--all": options.all = true
            default: options.words.append(word)
            }
        }
        switch arguments[1] {
        case "--login-check": return RevertWatch.runCheck(dryRun: options.dryRun)
        case "apps": return apps(Store.makeInstaller(), options)
        case "install", "uninstall": return installApps(Store.makeInstaller(), install: arguments[1] == "install", options)
        case "outdated": return outdated(Store.makeInstaller(), options)
        case "update": return updateApps(Store.makeInstaller(), options)
        default: break
        }
        let engine = Store.makeEngine()
        switch arguments[1] {
        case "list": return list(engine, options)
        case "status": return status(engine, options)
        case "storage": return storage(engine, options)
        case "clean": return clean(engine, options)
        case "presets": return presets(engine, options)
        case "apply", "undo":
            let on = arguments[1] == "apply"
            guard !options.words.isEmpty else { return usage("\(arguments[1]) needs one or more tweak ids. See: unbloatmymac list") }
            let unknown = options.words.filter { id in !engine.tweaks.contains { $0.id == id } }
            guard unknown.isEmpty else { return usage("Unknown tweak: \(unknown.joined(separator: ", ")). See: unbloatmymac list") }
            let current = engine.state()
            var changes: [String: Bool] = [:]
            for id in options.words where current.statuses[id]?.isAvailable == true && current.statuses[id]?.isOn != on {
                changes[id] = on
            }
            return change(engine, changes, options)
        case "preset":
            guard let id = options.words.first, let preset = Catalog.presets.first(where: { $0.id == id }) else {
                return usage("preset needs one of: \(Catalog.presets.map(\.id).joined(separator: ", "))")
            }
            let current = engine.state()
            var changes: [String: Bool] = [:]
            for id in preset.tweakIDs where current.statuses[id]?.isAvailable == true && current.statuses[id]?.isOn == false {
                changes[id] = true
            }
            return change(engine, changes, options)
        case "revert":
            guard confirm("Undo every change UnbloatMyMac made", options) else { return 3 }
            return finish(engine.undoEverything(), engine, options)
        case "export":
            guard let path = options.words.first else { return usage("export needs a file path") }
            do {
                try engine.exportSet().write(to: URL(fileURLWithPath: path), options: .atomic)
                print("Saved \(path)")
                return 0
            } catch {
                return fail(error.localizedDescription)
            }
        case "import":
            guard let path = options.words.first else { return usage("import needs a file path") }
            do {
                let set = try TweakSet.read(Data(contentsOf: URL(fileURLWithPath: path)))
                return change(engine, engine.changes(for: set), options)
            } catch {
                return fail(error.localizedDescription)
            }
        case "backup":
            guard let path = options.words.first else { return usage("backup needs a file path") }
            do {
                try engine.exportSet(preferences: PreferenceStore.read()).write(to: URL(fileURLWithPath: path), options: .atomic)
                print("Saved settings and tweaks to \(path)")
                return 0
            } catch {
                return fail(error.localizedDescription)
            }
        case "restore":
            guard let path = options.words.first else { return usage("restore needs a file path") }
            do {
                let set = try TweakSet.read(Data(contentsOf: URL(fileURLWithPath: path)))
                return restore(set, engine, options)
            } catch {
                return fail(error.localizedDescription)
            }
        case "--version":
            print(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev")
            return 0
        default:
            print(help)
            return 0
        }
    }

    // MARK: Commands

    private static func list(_ engine: Engine, _ options: Options) -> Int32 {
        let state = engine.state()
        let query = SearchQuery(options.words.joined(separator: " "))
        let tweaks = query.isEmpty ? engine.tweaks : engine.tweaks.filter(query.matches)
        if options.json {
            let rows: [[String: Any]] = tweaks.map { tweak in
                ["id": tweak.id, "title": tweak.title, "category": tweak.category.rawValue,
                 "status": name(state.statuses[tweak.id]), "risk": riskName(tweak.risk),
                 "needsAdmin": tweak.needsAdmin, "usesProfile": tweak.usesProfile, "detail": tweak.detail]
            }
            return printJSON(["tweaks": rows])
        }
        if tweaks.isEmpty { print("No tweak matches.") }
        for category in TweakCategory.allCases where tweaks.contains(where: { $0.category == category }) {
            print("\n\(category.title)")
            for tweak in tweaks where tweak.category == category {
                let status = name(state.statuses[tweak.id])
                let flags = [tweak.needsAdmin ? "password" : nil, tweak.usesProfile ? "profile" : nil,
                             tweak.risk == .advanced ? "advanced" : nil].compactMap { $0 }
                let suffix = flags.isEmpty ? "" : "  (\(flags.joined(separator: ", ")))"
                print("  \(pad(status, 11)) \(pad(tweak.id, 30)) \(tweak.title)\(suffix)")
            }
        }
        return 0
    }

    private static func status(_ engine: Engine, _ options: Options) -> Int32 {
        let state = engine.state()
        let applied = engine.tweaks.filter { state.statuses[$0.id]?.isOn == true }.map(\.id)
        let waiting = engine.tweaks.filter { state.statuses[$0.id] == .waiting }.map(\.id)
        if options.json {
            return printJSON(["applied": applied, "appliedByApp": state.applied.sorted(), "waitingForProfile": waiting,
                              "reverted": state.reverted, "macOSUpdated": state.macOSUpdated,
                              "total": engine.tweaks.count])
        }
        print("\(applied.count) of \(engine.tweaks.count) tweaks applied.")
        if !waiting.isEmpty { print("Waiting for approval in System Settings > General > Device Management: \(waiting.joined(separator: ", "))") }
        if !state.reverted.isEmpty { print("Put back by macOS\(state.macOSUpdated ? " after an update" : ""): \(state.reverted.joined(separator: ", ")). Run: unbloatmymac apply \(state.reverted.joined(separator: " "))") }
        return 0
    }

    private static func presets(_ engine: Engine, _ options: Options) -> Int32 {
        if options.json {
            return printJSON(["presets": Catalog.presets.map { ["id": $0.id, "title": $0.title, "summary": $0.summary, "tweaks": $0.tweakIDs] }])
        }
        for preset in Catalog.presets {
            print("\(pad(preset.id, 12)) \(preset.title): \(preset.summary)")
        }
        return 0
    }

    private static func change(_ engine: Engine, _ changes: [String: Bool], _ options: Options) -> Int32 {
        guard !changes.isEmpty else {
            if options.json { return printJSON(["changed": 0, "failures": [String: String]()]) }
            print("Nothing to change.")
            return 0
        }
        let tweaks = engine.tweaks.filter { changes[$0.id] != nil }
        if options.dryRun || !options.json {
            for tweak in tweaks { print("  \(changes[tweak.id]! ? "apply" : "undo ")  \(pad(tweak.id, 30)) \(tweak.title)") }
            if tweaks.contains(where: \.needsAdmin) { print("  macOS asks for your password once.") }
            if tweaks.contains(where: \.usesProfile) { print("  Approve the profile in System Settings > General > Device Management afterwards.") }
        }
        if options.dryRun { return 0 }
        guard confirm("Make these \(tweaks.count) changes", options) else { return 3 }
        return finish(engine.apply(changes), engine, options)
    }

    private static func finish(_ report: ApplyReport, _ engine: Engine, _ options: Options) -> Int32 {
        if options.json {
            _ = printJSON(["changed": report.changed, "failures": report.failures, "profileHandedOff": report.profileHandedOff,
                           "needsFullDiskAccess": report.needsFullDiskAccess, "needsLogout": report.needsLogout])
        } else {
            print("\(report.changed) changed.")
            for (id, message) in report.failures.sorted(by: { $0.key < $1.key }) { print("  failed \(id): \(message)") }
            if report.profileHandedOff { print("Approve the profile in System Settings > General > Device Management.") }
            if report.needsLogout { print("Log out and back in to finish.") }
        }
        return report.failures.isEmpty ? 0 : 1
    }

    private static func storage(_ engine: Engine, _ options: Options) -> Int32 {
        let rows = Catalog.cleanup.map { ($0, engine.measure($0)) }
        if options.json {
            return printJSON(["targets": rows.map { target, size -> [String: Any] in
                ["id": target.id, "title": target.title, "group": target.group.rawValue, "items": size.items,
                 "bytes": size.bytes.map { $0 as Any } ?? NSNull(), "kept": size.kept, "cleanable": isCleanable(target)]
            }])
        }
        for group in CleanupTarget.Group.allCases {
            print("\n\(group.title)")
            for (target, size) in rows where target.group == group {
                let note = isCleanable(target) ? "" : target.isReviewed ? "  (review in the app)" : "  (System Settings)"
                print("  \(pad(sizeText(size), 11)) \(pad(target.id, 18)) \(target.title)\(note)")
            }
        }
        return 0
    }

    /// Cleans whole targets. The ones reviewed item by item, or left to macOS, stay in the app.
    private static func clean(_ engine: Engine, _ options: Options) -> Int32 {
        guard !options.words.isEmpty else { return usage("clean needs one or more ids. See: unbloatmymac storage") }
        let unknown = options.words.filter { id in !Catalog.cleanup.contains { $0.id == id } }
        guard unknown.isEmpty else { return usage("Unknown storage id: \(unknown.joined(separator: ", ")). See: unbloatmymac storage") }
        let named = Catalog.cleanup.filter { options.words.contains($0.id) }
        let refused = named.filter { !isCleanable($0) }.map(\.id)
        guard refused.isEmpty else { return usage("Open UnbloatMyMac > Storage for: \(refused.joined(separator: ", "))") }
        let todo = named.map { ($0, engine.measure($0)) }.filter { !$0.1.isEmpty }
        guard !todo.isEmpty else {
            if options.json { return printJSON(["cleaned": [String](), "failures": [String: String]()]) }
            print("Nothing to clean.")
            return 0
        }
        if options.dryRun || !options.json {
            for (target, size) in todo {
                let deletes = if case .command = target.kind { "  (deleted at once)" } else { "" }
                print("  clean  \(pad(target.id, 18)) \(pad(sizeText(size), 11)) \(target.title)\(deletes)")
                let open = engine.openApps(holding: target).map(\.name)
                if !open.isEmpty { print("         Files of open apps stay: \(open.joined(separator: ", "))") }
            }
            if todo.contains(where: { if case .command(_, _, let admin) = $0.0.kind { admin } else { false } }) { print("  macOS asks for your password.") }
        }
        if options.dryRun { return 0 }
        guard confirm("Clean \(todo.map(\.0.id).joined(separator: ", "))", options) else { return 3 }
        var cleaned: [String] = []
        var failures: [String: String] = [:]
        for (target, _) in todo {
            if let error = engine.clean(target) { failures[target.id] = error } else { cleaned.append(target.id) }
        }
        if options.json {
            _ = printJSON(["cleaned": cleaned, "failures": failures])
        } else {
            print("\(cleaned.count) cleaned. Files are in the Trash until you empty it.")
            for (id, message) in failures.sorted(by: { $0.key < $1.key }) { print("  failed \(id): \(message)") }
        }
        return failures.isEmpty ? 0 : 1
    }

    private static func isCleanable(_ target: CleanupTarget) -> Bool { !target.isReviewed && target.settingsPane == nil }

    private static func sizeText(_ size: CleanupSize) -> String {
        size.isEmpty ? "-" : size.bytes?.bytesText ?? "\(size.items) items"
    }

    private static func apps(_ installer: AppInstaller, _ options: Options) -> Int32 {
        let state = installer.state()
        if options.json {
            let rows: [[String: Any]] = Catalog.appsHere.map { app in
                ["id": app.id, "name": app.name, "kind": app.kind.rawValue, "group": app.group.rawValue,
                 "detail": app.detail, "homebrew": app.installsWithHomebrew, "recommended": app.isRecommended(), "replacedBy": app.replacedBy.map { $0 as Any } ?? NSNull(), "homepage": app.homepage,
                 "state": stateName(state.states[app.id]), "inShell": state.inShell.contains(app.id)]
            }
            return printJSON(["homebrew": state.homebrew.map { $0 as Any } ?? NSNull(), "apps": rows])
        }
        if state.homebrew == nil { print("Homebrew is not installed. Get it at https://brew.sh") }
        for group in AppGroup.allCases {
            print("\n\(group.title)")
            for app in Catalog.appsHere where app.group == group {
                let flags = [app.isRecommended() ? "recommended" : nil, app.replacedBy.map { "also in \($0)" }, state.inShell.contains(app.id) ? "in ~/.zshrc" : nil].compactMap { $0 }
                let suffix = flags.isEmpty ? "" : "  (\(flags.joined(separator: ", ")))"
                print("  \(pad(stateName(state.states[app.id]), 14)) \(pad(app.id, 24)) \(app.detail)\(suffix)")
            }
        }
        return 0
    }

    private static func installApps(_ installer: AppInstaller, install: Bool, _ options: Options) -> Int32 {
        let unknown = options.words.filter { Catalog.app($0) == nil }
        guard unknown.isEmpty else { return usage("Unknown app: \(unknown.joined(separator: ", ")). See: unbloatmymac apps") }
        let state = installer.state()
        let named = options.words.compactMap(Catalog.app)
        // Apps that are only a download: say where to get them, and leave them to the person.
        for app in named where !app.installsWithHomebrew {
            print(state.states[app.id] == .notInstalled
                  ? "\(app.name) is not in Homebrew. Download it from \(app.homepage)"
                  : "\(app.name) was not installed with Homebrew. Move it to the Trash to remove it.")
        }
        var chosen = named.filter(\.installsWithHomebrew)
        if options.recommended && install { chosen += Catalog.appsHere.filter { $0.isRecommended() && $0.installsWithHomebrew && !chosen.contains($0) } }
        if chosen.isEmpty, !named.isEmpty { return 0 }
        guard !chosen.isEmpty else { return usage("\(install ? "install" : "uninstall") needs app names\(install ? " or --recommended" : ""). See: unbloatmymac apps") }
        if install, state.homebrew == nil { return fail("Homebrew is not installed. Get it at https://brew.sh") }
        let todo = chosen.filter { install ? state.states[$0.id] == .notInstalled : state.states[$0.id] == .installed }
        guard !todo.isEmpty else {
            print(install ? "Already installed." : "Nothing to uninstall. Apps installed without Homebrew stay.")
            return 0
        }
        for app in todo { print("  \(install ? "install  " : "uninstall") \(pad(app.id, 24)) \(app.name)") }
        if options.dryRun { return 0 }
        guard confirm(install ? "Install \(todo.count) with Homebrew" : "Uninstall \(todo.count)", options) else { return 3 }
        var failed = 0
        for app in todo {
            print("\(install ? "Installing" : "Removing") \(app.name)…")
            do {
                if install { try installer.install(app, shell: options.shell) } else { try installer.uninstall(app) }
            } catch {
                failed += 1
                print("  failed: \(error.localizedDescription)")
            }
        }
        if install, options.shell, todo.contains(where: { $0.shellLine != nil }) { print("Open a new Terminal window to use the new tools.") }
        return failed == 0 ? 0 : 1
    }

    private static func stateName(_ state: AppInstallState?) -> String {
        switch state {
        case .installed: "installed"
        case .installedElsewhere: "installed-other"
        case .notInstalled, nil: "not-installed"
        }
    }

    // MARK: Helpers

    /// Sets the backup's app settings and applies its tweaks that are not on, after one confirmation.
    private static func restore(_ set: TweakSet, _ engine: Engine, _ options: Options) -> Int32 {
        let current = PreferenceStore.read()
        let wanted = set.preferences.map(PreferenceStore.lines) ?? []
        let now = Dictionary(PreferenceStore.lines(current), uniquingKeysWith: { a, _ in a })
        let settings = wanted.filter { now[$0.0] != $0.1 }
        let changes = engine.changes(for: set)
        let tweaks = engine.tweaks.filter { changes[$0.id] != nil }
        if settings.isEmpty && tweaks.isEmpty {
            if options.json { return printJSON(["settings": 0, "changed": 0, "failures": [String: String]()]) }
            print("Nothing to restore.")
            return 0
        }
        if options.dryRun || !options.json {
            for (key, value) in settings { print("  set    \(pad(key, 30)) \(value)") }
            for tweak in tweaks { print("  apply  \(pad(tweak.id, 30)) \(tweak.title)") }
            if tweaks.contains(where: \.needsAdmin) { print("  macOS asks for your password once.") }
        }
        if options.dryRun { return 0 }
        guard confirm("Restore \(settings.count) settings and apply \(tweaks.count) tweaks", options) else { return 3 }
        if let preferences = set.preferences { PreferenceStore.write(preferences) }
        if !settings.isEmpty { engine.log?.add(.info, .app, "Restored settings from the command line") }
        if !options.json, !settings.isEmpty { print("Settings restored. A new language applies the next time UnbloatMyMac opens.") }
        guard !changes.isEmpty else {
            if options.json { return printJSON(["settings": settings.count, "changed": 0, "failures": [String: String]()]) }
            return 0
        }
        return finish(engine.apply(changes), engine, options)
    }

    private static func outdated(_ installer: AppInstaller, _ options: Options) -> Int32 {
        guard installer.state().homebrew != nil else { return fail("Homebrew is not installed. Get it at https://brew.sh") }
        let ids = installer.outdated(fetch: true)
        let apps = Catalog.appsHere.filter { ids.contains($0.id) }
        if options.json { return printJSON(["outdated": apps.map(\.id)]) }
        if apps.isEmpty { print("Every app installed with Homebrew is up to date.") }
        for app in apps { print("  \(pad(app.id, 24)) \(app.name)") }
        return 0
    }

    private static func updateApps(_ installer: AppInstaller, _ options: Options) -> Int32 {
        let unknown = options.words.filter { Catalog.app($0) == nil }
        guard unknown.isEmpty else { return usage("Unknown app: \(unknown.joined(separator: ", ")). See: unbloatmymac apps") }
        guard options.all || !options.words.isEmpty else { return usage("update needs app names or --all. See: unbloatmymac outdated") }
        guard installer.state().homebrew != nil else { return fail("Homebrew is not installed. Get it at https://brew.sh") }
        let outdated = installer.outdated(fetch: true)
        let named = options.words.compactMap(Catalog.app)
        let todo = (options.all ? Catalog.appsHere : named).filter { outdated.contains($0.id) }
        guard !todo.isEmpty else {
            print("Every app installed with Homebrew is up to date.")
            return 0
        }
        for app in todo { print("  update  \(pad(app.id, 24)) \(app.name)") }
        if options.dryRun { return 0 }
        guard confirm("Update \(todo.count) with Homebrew", options) else { return 3 }
        var failed = 0
        for app in todo {
            do { try installer.upgrade(app); print("Updated \(app.name)") }
            catch { failed += 1; print("  failed \(app.id): \(error.localizedDescription)") }
        }
        return failed == 0 ? 0 : 1
    }

    private static func confirm(_ question: String, _ options: Options) -> Bool {
        if options.yes { return true }
        guard isatty(STDIN_FILENO) == 1 else {
            FileHandle.standardError.write(Data("Add --yes to change the Mac from a script.\n".utf8))
            return false
        }
        print("\(question)? [y/N] ", terminator: "")
        return ["y", "yes"].contains(readLine()?.lowercased() ?? "")
    }

    private static func name(_ status: TweakStatus?) -> String {
        switch status {
        case .on: "on"
        case .off, nil: "off"
        case .partial: "partial"
        case .waiting: "waiting"
        case .unavailable: "unavailable"
        }
    }

    private static func riskName(_ risk: Risk) -> String {
        switch risk {
        case .safe: "safe"
        case .moderate: "moderate"
        case .advanced: "advanced"
        }
    }

    private static func pad(_ text: String, _ width: Int) -> String {
        text.count >= width ? text : text + String(repeating: " ", count: width - text.count)
    }

    private static func printJSON(_ object: Any) -> Int32 {
        guard let data = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys]) else { return 1 }
        print(String(decoding: data, as: UTF8.self))
        return 0
    }

    private static func usage(_ message: String) -> Int32 {
        FileHandle.standardError.write(Data((message + "\n").utf8))
        return 2
    }

    private static func fail(_ message: String) -> Int32 {
        FileHandle.standardError.write(Data((message + "\n").utf8))
        return 1
    }

    static let help = """
    unbloatmymac: turn macOS tweaks on and off from the command line.

      list [words] [--json]         every tweak with its id and status, or the ones that match
      status [--json]               what is applied, waiting, or put back by macOS
      apply <id>...                 apply tweaks
      undo <id>...                  undo tweaks, restoring the values from before
      presets [--json]              the presets
      preset <id>                   apply a preset (recommended, privacy, performance, windows)
      revert                        undo everything UnbloatMyMac changed
      export <file>                 save the applied tweaks to a file
      import <file>                 apply the tweaks saved in a file
      backup <file>                 save the app's settings and the applied tweaks to a file
      restore <file>                set the settings and apply the tweaks from a backup
      storage [--json]              what can be cleaned, with its id and size
      clean <id>...                 move caches and the like to the Trash; files of open apps stay
      apps [--json]                 recommended apps and tools, and what is installed
      install <app>...              install with Homebrew (--recommended for the starred ones,
                                    --no-shell to leave ~/.zshrc alone)
      uninstall <app>...            uninstall with Homebrew and remove its ~/.zshrc line
      outdated [--json]             installed apps with a newer version in Homebrew
      update <app>... | --all       update apps with Homebrew

    Options: --yes (don't ask), --dry-run (show what would change), --json.
    Changes in the app and here share one undo journal.
    """
}

/// Starts the command line tool or the app.
@main
enum Main {
    static func main() {
        if CLI.shouldRun(CommandLine.arguments) {
            setvbuf(stdout, nil, _IOLBF, 0)
            exit(CLI.run(CommandLine.arguments))
        }
        UnbloatMyMacApp.main()
    }
}
