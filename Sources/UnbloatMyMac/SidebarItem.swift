import Foundation
import UnbloatMyMacKit

/// The sidebar pages. Snapshot mode walks through every case.
enum SidebarItem: Hashable, Identifiable {
    case overview
    case category(TweakCategory)
    case background, storage, apps, history, log

    /// The Tools section of the sidebar, in order.
    static let tools: [SidebarItem] = [.background, .storage, .apps, .history, .log]

    static var allCases: [SidebarItem] {
        [.overview] + TweakCategory.allCases.map { .category($0) } + tools
    }

    var id: String { rawValue }

    var rawValue: String {
        switch self {
        case .overview: "overview"
        case .category(let category): category.rawValue
        case .background: "background"
        case .storage: "storage"
        case .apps: "apps"
        case .history: "history"
        case .log: "log"
        }
    }

    var title: String {
        switch self {
        case .overview: String(localized: "Overview")
        case .category(let category): category.title
        case .background: String(localized: "Background Items")
        case .storage: String(localized: "Storage")
        case .apps: String(localized: "Recommended Apps")
        case .history: String(localized: "History")
        case .log: String(localized: "Activity Log")
        }
    }

    var symbol: String {
        switch self {
        case .overview: "sparkles"
        case .category(let category): category.symbol
        case .background: "gearshape.2"
        case .storage: "internaldrive"
        case .apps: "shippingbox"
        case .history: "clock.arrow.circlepath"
        case .log: "list.bullet.rectangle"
        }
    }
}

/// A batch of Homebrew installs or updates: "Installing 3 of 8: Mole".
struct AppProgress: Equatable {
    enum Kind { case install, update }
    let kind: Kind
    let done: Int
    let total: Int
    let current: String

    var text: String {
        switch kind {
        case .install: String(localized: "Installing \(done + 1) of \(total): \(current)…")
        case .update: String(localized: "Updating \(done + 1) of \(total): \(current)…")
        }
    }
}
