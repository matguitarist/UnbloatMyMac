import Foundation
import Testing
@testable import UnbloatMyMacKit

private func temporaryFolder() -> URL {
    let folder = FileManager.default.temporaryDirectory.appending(path: "journal-\(UUID().uuidString)", directoryHint: .isDirectory)
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return folder
}

@Test("A damaged journal is set aside, never written over")
func damagedJournalIsKept() throws {
    let url = temporaryFolder().appending(path: "journal.json")
    let damaged = Data("{ \"prefs\": tru".utf8)
    try damaged.write(to: url)
    let engine = Engine(backend: MockBackend(), journalURL: url)
    _ = engine.apply(["dock.recents": true])
    let copy = try #require(engine.takeDamagedJournal())
    #expect(try Data(contentsOf: copy) == damaged)
    #expect(engine.takeDamagedJournal() == nil, "told once")
    #expect(engine.state().applied == ["dock.recents"])
}

@Test("Nothing changes when the undo journal can't be saved")
func unsavedJournalChangesNothing() throws {
    // A file where the journal's folder should be: writing can't work.
    let blocker = temporaryFolder().appending(path: "file")
    try Data().write(to: blocker)
    let backend = MockBackend()
    let engine = Engine(backend: backend, journalURL: blocker.appending(path: "journal.json"))
    let report = engine.apply(["dock.recents": true])
    #expect(report.failures["dock.recents"] != nil && report.changed == 0)
    #expect(backend.read(PrefKey("com.apple.dock", "show-recents")) == nil)
}

@Test("An undo canceled at the password prompt is tried again by Undo Everything")
func canceledUndoStaysOnTheList() {
    let backend = MockBackend()
    let engine = Engine(backend: backend, journalURL: temporaryFolder().appending(path: "journal.json"))
    _ = engine.apply(["security.firewall": true])
    backend.cancelsPrompt = true
    #expect(engine.undoEverything().failures["security.firewall"] != nil)
    #expect(engine.state().applied == ["security.firewall"])
    backend.cancelsPrompt = false
    #expect(engine.undoEverything().failures.isEmpty)
    #expect(engine.state().statuses["security.firewall"] == .off && engine.state().applied.isEmpty)
}

@Test("History says what kind of change each entry was, and older journals still load")
func historyKinds() throws {
    let backend = MockBackend()
    let engine = Engine(backend: backend, journalURL: temporaryFolder().appending(path: "journal.json"))
    _ = engine.apply(["dock.recents": true])
    _ = engine.setLaunchItem(backend.launchItems()[0], disabled: true)
    _ = engine.clean(try #require(Catalog.cleanup.first { $0.id == "logs" }))
    #expect(engine.state().history.map(\.kind) == [.cleanup, .backgroundItem, .tweak])
    let old = Data(#"{"id":"6E1F4A52-3B7C-4D2E-9A51-A1B2C3D4E5F6","date":0,"title":"Genmoji","turnedOn":true}"#.utf8)
    #expect(try JSONDecoder().decode(HistoryEntry.self, from: old).kind == nil)
}

@Test("A hard-linked file counts once, and a folder's newest date is known")
func hardLinksCountOnce() throws {
    let folder = temporaryFolder()
    let file = folder.appending(path: "a")
    try Data(repeating: 1, count: 1_000_000).write(to: file)
    let single = DiskUsage(of: folder)
    try FileManager.default.linkItem(at: file, to: folder.appending(path: "b"))
    let linked = DiskUsage(of: folder)
    #expect(single.bytes >= 1_000_000 && linked.bytes < single.bytes + 500_000)
    #expect(linked.newest > .distantPast)
}

@Test("A quoted argument reaches the shell as it is")
func shellQuoting() throws {
    let text = "it's; echo $HOME \"x\""
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/bin/sh")
    process.arguments = ["-c", "printf %s " + text.shellQuoted]
    let pipe = Pipe()
    process.standardOutput = pipe
    try process.run()
    #expect(String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self) == text)
}

@Test("Search matches every word, in any order, without case or accents")
func search() {
    func ids(_ text: String) -> [String] { Catalog.tweaks.filter(SearchQuery(text).matches).map(\.id) }
    #expect(ids("SMART quotes") == ["typing.quotes"] && ids("quotes smart") == ["typing.quotes"])
    #expect(SearchQuery("reglages").matches(["Réglages"]))
    #expect(ids("com.apple.gamed") == ["privacy.gameCenter"] && ids("show-recents") == ["dock.recents"])
    #expect(ids("nothing-like-this").isEmpty && ids("  ").isEmpty)
    // "apple" finds what mentions Apple, not every com.apple. setting.
    #expect(!ids("apple").contains("dock.recents"))
    #expect(Catalog.cleanup.contains { SearchQuery("xcode").matches($0) } && Catalog.apps.contains { SearchQuery("clipboard").matches($0) })
}
