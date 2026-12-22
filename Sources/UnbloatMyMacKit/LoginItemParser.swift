import Foundation

/// Reads the output of `sfltool dumpbtm`.
public enum LoginItemParser {
    public static func parse(_ text: String, uid: Int) -> [LoginItem] {
        var items: [LoginItem] = []
        var inUser = false
        var fields: [String: String] = [:]

        func flush() {
            defer { fields = [:] }
            guard inUser, let name = fields["Name"], let type = fields["Type"] else { return }
            let kind = type.components(separatedBy: " (").first ?? type
            // Developer records group items; they are not items themselves.
            guard kind != "developer", kind != "unknown" else { return }
            let disposition = fields["Disposition"] ?? ""
            items.append(LoginItem(name: name, developer: fields["Developer Name"] ?? "", kind: kind,
                                   isEnabled: disposition.contains("enabled") && !disposition.contains("disabled"),
                                   url: fields["URL"] ?? "", identifier: fields["Identifier"] ?? name))
        }

        for raw in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("Records for UID") {
                flush()
                let number = line.dropFirst("Records for UID".count).trimmingCharacters(in: .whitespaces)
                    .split(separator: " ").first.flatMap { Int($0) }
                inUser = number == uid
                continue
            }
            if line.hasPrefix("#"), line.hasSuffix(":") { flush(); continue }
            guard let colon = line.firstIndex(of: ":") else { continue }
            let key = String(line[..<colon]).trimmingCharacters(in: .whitespaces)
            let value = String(line[line.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
            if fields[key] == nil { fields[key] = value }
        }
        flush()
        // The same app can be listed once per parent; keep one row each.
        var seen: Set<String> = []
        return items.filter { seen.insert($0.id).inserted }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}
