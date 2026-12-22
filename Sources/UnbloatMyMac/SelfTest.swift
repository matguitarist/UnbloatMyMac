import AppKit
import AppTestKit
import UnbloatMyMacKit

/// Self-test for agents: drives the app model on a pretend Mac (MockBackend),
/// prints PASS or FAIL per check, and quits with exit code 0 or 1.
///   APP_STORE=/tmp/UnbloatMyMac-self.json ~/Applications/UnbloatMyMac.app/Contents/MacOS/UnbloatMyMac --selftest
/// (tools/selftest.sh does this.) Add a check for every story with logic.
extension SelfTest {
    static func runIfRequested(model: AppModel) {
        let pretend = ((model.engine.backend as? LoggingBackend)?.base ?? model.engine.backend) is MockBackend
        run(refusal: "set APP_STORE to a file in /tmp so the test runs on a pretend Mac", allowed: pretend) {
            await model.refresh()
            guard let genmoji = Catalog.tweak("ai.genmoji"), let recents = Catalog.tweak("dock.recents"),
                  let extensions = Catalog.tweak("finder.extensions") else {
                check("catalog has the tweaks the test uses", false)
                finish(code: 1)
                return
            }

            check("feature switches start on", model.switchIsOn(genmoji))
            let issue = RepositoryLinks(repository: "matguitarist/UnbloatMyMac").newIssue(app: "UnbloatMyMac").absoluteString
            check("Help › Report a Problem opens a new GitHub issue with the version and macOS filled in",
                  issue.hasPrefix("https://github.com/matguitarist/UnbloatMyMac/issues/new?body=") && issue.contains("macOS"), issue)
            // What's New: a newer version shows its bundled notes once; a fresh install and test runs show nothing.
            check("What's New compares versions number by number",
                  WhatsNew.isNewer("0.10.0", than: "0.9.2") && WhatsNew.isNewer("1.0", than: "0.9.9") && !WhatsNew.isNewer("0.9.0", than: "0.9.0")
                  && !WhatsNew.isNewer("2.4", than: "2.4.0") && !WhatsNew.isNewer("0.8.2", than: "0.9.0"))
            check("What's New stays quiet on a fresh install", !WhatsNew.isNewer("0.9.0", than: nil))
            check("What's New never shows in a test run", WhatsNew.isTestRun && WhatsNew.pending(defaults: UserDefaults(suiteName: "WhatsNew-selftest") ?? .standard) == nil)
            check("this version's release notes are in the app", WhatsNew.bundled(WhatsNew.currentVersion) != nil, WhatsNew.currentVersion)
            check("release notes read as headings, list items and paragraphs",
                  NotesBlock.parse("## New\n\n- **One**\n  more\n- Two\n\nText\non two lines") ==
                  [.heading("New"), .item(marker: "•", text: "**One** more"), .item(marker: "•", text: "Two"), .paragraph("Text on two lines")])
            model.setSwitch(genmoji, false)
            check("switching a feature off stages the tweak", model.staged["ai.genmoji"] == true)
            model.setSwitch(genmoji, true)
            check("switching it back clears the change", model.staged.isEmpty)

            model.setSwitch(extensions, true)
            model.setSwitch(recents, false)
            check("two changes are staged", model.staged.count == 2)
            check("the sidebar badge counts them", model.pendingCount(in: .finder) == 1 && model.pendingCount(in: .dock) == 1)
            let report = await model.applyStaged()
            check("applying reports no failures", report.failures.isEmpty, "\(report.failures)")
            check("applied tweaks show as applied", model.isApplied(extensions) && model.isApplied(recents))
            check("staged changes are cleared", model.staged.isEmpty)
            check("history has both changes", model.history.count >= 2)
            check("the activity log lists both tweaks",
                  model.logEntries.contains { $0.source == .tweaks && $0.message == "Applied finder.extensions" }
                  && model.logEntries.contains { $0.source == .tweaks && $0.message == "Applied dock.recents" })
            check("the activity log shows the defaults command",
                  model.logEntries.contains { $0.source == .settings && ($0.detail ?? "").hasPrefix("defaults write com.apple.dock") })

            if let snap = Catalog.tweak("win.snap"), let scroll = Catalog.tweak("win.scrollBars") {
                model.setApplied(snap, true)
                model.setApplied(scroll, true)
                let kept = await model.applyStaged(skipping: ["win.snap"])
                check("Leave in Review keeps that setting and applies the rest",
                      kept.failures.isEmpty && !model.isApplied(snap) && model.isApplied(scroll) && model.staged.isEmpty)
                model.setApplied(scroll, false)
                _ = await model.applyStaged()
            }

            // The setting's name, so the check reads the same in English and French.
            model.search = "NSAutomaticQuoteSubstitutionEnabled"
            check("search finds a tweak from any page", model.isSearching && model.searchResults.tweaks.map(\.id) == ["typing.quotes"])
            model.search = "gradle"
            check("search finds Storage items", model.searchResults.targets.contains { $0.id == "devCaches" })
            model.show(.storage)
            check("opening a page closes the search", !model.isSearching && model.sidebar == .storage)

            if let preset = Catalog.presets.first(where: { $0.id == "windows" }) {
                model.stage(preset)
                let progress = model.presetProgress(preset)
                check("a preset stages only what is not applied", model.staged.count == progress.total - progress.applied)
                model.discard()
                check("discard forgets staged changes", model.staged.isEmpty)
            }

            do {
                let developer = SetupAnswers([.intelligence: true, .code: true])
                let changes = model.setupChanges(developer)
                model.finishSetup(developer, apps: [], commandLineTools: false)
                check("Set Up for Me stages its changes and opens Review after",
                      !changes.isEmpty && model.staged.count == changes.count && model.reviewAfterSetup)
                check("Set Up for Me keeps Apple Intelligence for someone who uses it",
                      !model.staged.keys.contains { $0.hasPrefix("ai.") && $0 != "ai.siri" })
                check("Set Up for Me offers Terminal tools to a developer",
                      model.setupApps(developer).contains { $0.group == .terminal } && developer.wantsCommandLineTools)
                model.reviewAfterSetup = false
                model.discard()
            }

            check("advanced tweaks are hidden by default",
                  model.visibleTweaks(in: .intelligence).allSatisfy { $0.risk < .advanced } || model.showAdvanced)

            await model.undoEverything()
            check("undo everything clears what the app applied", model.applied.isEmpty)
            check("feature switches are back on", model.switchIsOn(recents))

            if let motion = Catalog.tweak("perf.reduceMotion") {
                model.setApplied(motion, true)
                let protected = await model.applyStaged()
                check("a protected setting asks for Full Disk Access", protected.needsFullDiskAccess)
                let errors = model.logEntries.filter { $0.level == .error }
                check("a refused setting is an error in the activity log", errors.contains { $0.message == "Could not apply perf.reduceMotion" })
                check("the Errors filter shows only errors",
                      !errors.isEmpty && model.logEntries.filter(LogFilter(levels: [.error]).matches) == errors)
            }

            await model.loadLoginItems()
            check("login items load", (model.loginItems?.count ?? 0) > 0)

            let file = URL(fileURLWithPath: "/tmp/UnbloatMyMac-self-set.json")
            try? TweakSet(tweaks: ["finder.pathBar", "dock.bounce"]).data().write(to: file)
            await model.importSet(from: file)
            check("importing a tweak set stages it for review", model.staged == ["finder.pathBar": true, "dock.bounce": true] && model.showReview)
            model.showReview = false
            model.discard()

            let told = RevertWatch.message(RevertNotice(tweaks: ["dock.recents", "dock.bounce"], macOSUpdated: true, osBuild: "25A1"))
            check("the login notification counts the put-back tweaks", told.title.contains("2") && !told.body.isEmpty)
            check("the login agent is never registered on a pretend Mac", RevertWatch.status == .off)

            // Same preferences as now, so nothing outside the pretend Mac changes.
            let backup = URL(fileURLWithPath: "/tmp/UnbloatMyMac-self-backup.json")
            await model.backUpSettings(to: backup)
            let saved = try? TweakSet.read(Data(contentsOf: backup))
            check("a settings backup holds the app's settings", saved?.preferences == model.preferences)
            try? TweakSet(tweaks: ["finder.pathBar"], preferences: model.preferences).data().write(to: backup)
            await model.restoreSettings(from: backup)
            check("restoring settings opens Review for the backup's tweaks", model.staged == ["finder.pathBar": true] && model.showReview)
            model.showReview = false
            model.discard()
            model.notice = nil

            await model.scanStorage()
            check("storage scan measures every target", model.sizes.count == Catalog.cleanup.count)
            if let web = Catalog.cleanup.first(where: { $0.id == "chromiumCaches" }) {
                let open = await model.openApps(holding: web)
                check("cleaning web app caches names the open apps first", open.map(\.name) == ["Slack", "Discord"])
                await model.clean(web, quitting: open)
                check("Quit and Clean quits them and cleans everything", model.sizes["chromiumCaches"]?.isEmpty == true && model.notice == nil)
            }

            check("the Security page reports every check", model.securityStatus.count == Catalog.securityChecks.count)
            check("a security check that fails is reported", model.securityStatus["filevault"] == false)
            if let firewall = Catalog.tweak("security.firewall"), let remoteLogin = Catalog.tweak("security.remoteLogin") {
                model.setSwitch(firewall, true)
                model.setSwitch(remoteLogin, false)
                check("turning on the firewall and off Remote Login stages both",
                      model.staged == ["security.firewall": true, "security.remoteLogin": true])
                _ = await model.applyStaged()
                check("the firewall is on and Remote Login is off", model.switchIsOn(firewall) && !model.switchIsOn(remoteLogin))
                await model.undoEverything()
                check("undo turns the firewall off and Remote Login on again", !model.switchIsOn(firewall) && model.switchIsOn(remoteLogin))
                model.notice = nil
            }

            await model.reviewDeviceSupport()
            let versions = model.deviceSupportToReview ?? []
            model.deviceSupportToReview = nil
            let kept = DeviceSupportFinder.newest(versions)
            check("Xcode Device Support lists every version and keeps the newest of each device",
                  versions.count == 4 && kept.count == 2 && model.sizes["deviceSupport"]?.items == 2)
            await model.trash(deviceSupport: versions.filter { !kept.contains($0.path) })
            check("moving old versions to the Trash leaves only the newest",
                  model.sizes["deviceSupport"]?.items == 0 && model.sizes["deviceSupport"]?.kept == 2
                  && model.logEntries.contains { $0.source == .storage && $0.message.hasPrefix("Moved 2 Xcode device support") })

            await model.reviewFiles("buildArtifacts")
            let built = model.filesToReview?.items ?? []
            model.filesToReview = nil
            check("Project Build Files lists build folders and leaves recent projects unchecked",
                  built.count == 7 && built.filter(\.suggested).count == 4 && model.sizes["buildArtifacts"]?.kept == 3)
            check("a Rust project in active work offers its incremental cache and an unused --target build",
                  built.filter { $0.suggested && $0.group == "~/Developer/Game" }.map(\.name).sorted()
                    == ["target/debug/incremental", "target/x86_64-apple-darwin"])
            if let target = Catalog.cleanup.first(where: { $0.id == "buildArtifacts" }) {
                await model.trash(built.filter(\.suggested), from: target)
                check("moving build folders to the Trash leaves the recent project's",
                      model.sizes["buildArtifacts"]?.items == 0 && model.sizes["buildArtifacts"]?.kept == 3)
            }
            let refused = await model.addProjectFolder(NSHomeDirectory() + "/Library/Caches")
            check("Library can't be added as a project folder", refused != nil && model.projectFolders.isEmpty)
            await model.addProjectFolder(NSHomeDirectory() + "/Documents/Rust")
            check("an added project folder is searched and listed in the sheet",
                  model.projectFolders == ["~/Documents/Rust"] && model.searchedProjectFolders.contains("~/Documents/Rust")
                  && model.filesToReview?.items.contains { $0.group == "~/Documents/Rust/Parser" } == true)
            await model.removeProjectFolder("~/Documents/Rust")
            check("removing it stops the search there",
                  model.projectFolders.isEmpty && model.filesToReview?.items.contains { $0.group.hasPrefix("~/Documents") } == false)
            model.filesToReview = nil

            await model.reviewFiles("oldInstallers")
            let installers = model.filesToReview?.items ?? []
            model.filesToReview = nil
            check("Old Installers suggests downloaded ones in Downloads and on the Desktop, not a disk image you made",
                  installers.count == 4 && installers.filter { !$0.suggested }.map(\.name) == ["Old Photos Backup.dmg"])

            await model.reviewLeftovers()
            let leftovers = model.leftoversToReview ?? []
            check("Review Leftovers lists what deleted apps left", !leftovers.isEmpty)
            model.leftoversToReview = nil
            let spotify = leftovers.filter { $0.bundleID == "com.spotify.client" }
            await model.trash(spotify)
            check("moving leftovers to the Trash removes them from the list",
                  model.sizes["leftovers"]?.items == leftovers.count - spotify.count && !spotify.isEmpty)
            check("leftovers in the Trash are in History and the activity log",
                  model.history.contains { $0.title.contains("1") && $0.error == nil }
                  && model.logEntries.contains { $0.source == .storage && $0.message.hasPrefix("Moved \(spotify.count) leftovers") })

            await model.refreshApps()
            check("Homebrew is found on the pretend Mac", model.apps.homebrew != nil)
            let recommended = model.missingRecommended
            model.reviewInstallRecommended()
            check("Install Recommended first lists every missing starred app", model.confirmInstall?.map(\.id) == recommended.map(\.id))
            model.confirmInstall = nil
            await model.install(recommended)
            check("Install Recommended installs every starred app", model.missingRecommended.isEmpty && !recommended.isEmpty)
            if let mock = model.installer.packages as? MockPackageManager, let first = recommended.first(where: \.installsWithHomebrew) {
                mock.markOutdated(first.id)
                await model.checkAppUpdates()
                check("an app with a newer version shows Update", model.updatableApps.map(\.id) == [first.id])
                await model.update(model.updatableApps)
                check("Update All updates it", model.appUpdates.isEmpty && model.appProgress == nil)
            }
            check("tools with a shell line are turned on in ~/.zshrc",
                  recommended.filter { $0.shellLine != nil }.allSatisfy { model.apps.inShell.contains($0.id) })
            model.notice = nil
            if let posh = Catalog.app("oh-my-posh") {
                await model.setShell(posh, on: false)
                check("a shell line can be turned off alone", !model.apps.inShell.contains("oh-my-posh") && model.apps.inShell.contains("zoxide"))
                await model.uninstall(posh)
                check("uninstalling removes the app", model.appState(posh) == .notInstalled)
            }

            check("installs are in the activity log", model.logEntries.contains { $0.source == .apps && $0.message.hasPrefix("Installed ") })
            check("the exported log has every line", model.logText(model.logEntries).components(separatedBy: "\n").count >= model.logEntries.count)
            model.clearLog()
            check("Clear Log empties the activity log", model.logEntries.isEmpty)
        }
    }
}
