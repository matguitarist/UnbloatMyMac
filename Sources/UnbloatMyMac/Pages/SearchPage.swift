import SwiftUI
import UnbloatMyMacKit

/// What the sidebar's search field finds: tweaks with their switches, Storage targets, and recommended apps.
struct SearchPage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let results = model.searchResults
        Group {
            if results.isEmpty {
                ContentUnavailableView.search(text: model.search)
            } else {
                Form {
                    ForEach(TweakCategory.allCases, id: \.self) { category in
                        let tweaks = results.tweaks.filter { $0.category == category }
                        if !tweaks.isEmpty {
                            Section(category.title) {
                                ForEach(tweaks) { tweak in TweakRow(tweak: tweak) }
                            }
                        }
                    }
                    if results.hiddenAdvanced > 0 {
                        Section { HiddenAdvancedRow(count: results.hiddenAdvanced) }
                    }
                    if !results.targets.isEmpty {
                        Section(SidebarItem.storage.title) {
                            ForEach(results.targets) { target in targetRow(target) }
                        }
                    }
                    if !results.apps.isEmpty {
                        Section(SidebarItem.apps.title) {
                            ForEach(results.apps) { app in AppRow(app: app) }
                        }
                    }
                }
                .formStyle(.grouped)
            }
        }
        .navigationTitle("Search")
    }

    private func targetRow(_ target: CleanupTarget) -> some View {
        HStack(spacing: Space.md) {
            IconTile(symbol: target.symbol)
            VStack(alignment: .leading, spacing: 2) {
                Text(target.title)
                Text(target.detail).font(.callout).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: Space.lg)
            Button("Show in Storage") { model.show(.storage) }
        }
    }
}

/// Says how many advanced tweaks are left out, and shows them.
struct HiddenAdvancedRow: View {
    @Environment(AppModel.self) private var model
    let count: Int

    var body: some View {
        HStack {
            Label(count == 1 ? "1 advanced tweak stops a system service and is hidden." : "\(count) advanced tweaks stop system services and are hidden.",
                  systemImage: "exclamationmark.shield")
                .foregroundStyle(.secondary)
            Spacer()
            Button("Show Advanced Tweaks") { model.showAdvanced = true }
        }
    }
}
