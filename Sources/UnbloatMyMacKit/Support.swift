import Foundation
import Synchronization

extension Array where Element: Sendable {
    /// Maps on several threads at once and keeps the order. For work that waits on another program or the
    /// disk, like check commands and folder sizes. Blocks until every item is done, so call it off the main thread.
    func concurrentMap<Result: Sendable>(_ transform: @Sendable (Element) -> Result) -> [Result] {
        guard count > 1 else { return map(transform) }
        let results = Mutex([Result?](repeating: nil, count: count))
        DispatchQueue.concurrentPerform(iterations: count) { index in
            let result = transform(self[index])
            results.withLock { $0[index] = result }
        }
        return results.withLock { $0.compactMap { $0 } }
    }
}

public extension String {
    /// One argument for /bin/sh, whatever it holds: spaces, quotes, or a semicolon.
    var shellQuoted: String { "'" + replacingOccurrences(of: "'", with: #"'\''"#) + "'" }
}

/// The space an item takes on disk, and the last time anything in it changed. A file with several
/// hard links (Cargo's target, pnpm's packages) counts once, as the disk counts it.
struct DiskUsage: Sendable, Equatable {
    var bytes: Int64 = 0
    var newest = Date.distantPast

    init(of url: URL) {
        let keys: Set<URLResourceKey> = [.totalFileAllocatedSizeKey, .contentModificationDateKey, .isDirectoryKey,
                                         .linkCountKey, .fileIdentifierKey]
        var linked: Set<UInt64> = []
        func add(_ item: URL) {
            guard let values = try? item.resourceValues(forKeys: keys) else { return }
            newest = Swift.max(newest, values.contentModificationDate ?? .distantPast)
            if values.isDirectory != true, (values.linkCount ?? 1) > 1, let id = values.fileIdentifier,
               !linked.insert(id).inserted { return }
            bytes += Int64(values.totalFileAllocatedSize ?? 0)
        }
        add(url)
        guard let walker = FileManager.default.enumerator(at: url, includingPropertiesForKeys: Array(keys), options: [],
                                                          errorHandler: { _, _ in true }) else { return }
        for case let item as URL in walker { add(item) }
    }
}
