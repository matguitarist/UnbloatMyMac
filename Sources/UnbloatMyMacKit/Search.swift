import Foundation

/// Finds tweaks, Storage targets, and apps by the words people type. Every word must match, in any order,
/// without regard to case or accents.
public struct SearchQuery: Sendable, Equatable {
    let words: [String]

    public init(_ text: String) { words = text.split(whereSeparator: \.isWhitespace).map(String.init) }

    public var isEmpty: Bool { words.isEmpty }

    /// `technical` holds names like com.apple.gamed or show-recents. They match only words of four letters
    /// or more, and "apple" alone doesn't match every com.apple. name.
    func matches(_ text: [String], technical: [String] = []) -> Bool {
        !isEmpty && words.allSatisfy { word in
            text.contains { $0.localizedStandardContains(word) }
                || word.count >= 4 && technical.contains { name in
                    (word.contains(".") ? name : name.replacingOccurrences(of: "com.apple.", with: "")).localizedStandardContains(word)
                }
        }
    }

    public func matches(_ tweak: Tweak) -> Bool {
        matches([tweak.title, tweak.detail, tweak.section, tweak.category.title] + (tweak.caveat.map { [$0] } ?? []),
                technical: [tweak.id] + tweak.actions.compactMap(\.technicalName))
    }

    public func matches(_ target: CleanupTarget) -> Bool { matches([target.title, target.detail, target.group.title]) }

    public func matches(_ app: RecommendedApp) -> Bool { matches([app.name, app.id, app.detail, app.group.title]) }
}

extension Action {
    /// The setting, service, or restriction it changes, for search. Commands have no single name.
    var technicalName: String? {
        switch self {
        case .pref(let key, _): key.domain + " " + key.key
        case .agent(let label): label
        case .restriction(let key): key
        case .file(let path, _): path
        case .command, .keyBindings: nil
        }
    }
}
