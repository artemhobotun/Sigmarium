import SwiftUI
import AppKit

/// Окно «По проектам»: таблица проект × аккаунт за 30 дней (токены и USD).
enum ProjectsWindow {
    @MainActor private static var window: NSWindow?

    @MainActor static func open(store: PulseStore) {
        if let window {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let host = NSHostingView(rootView: ProjectsTable(store: store))
        let next = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 640, height: 420),
                            styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        next.title = tr("Sigmarium — расходы по проектам (30 дней)")
        next.contentView = host
        next.isReleasedWhenClosed = false
        next.center()
        window = next
        next.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

private struct ProjectsTable: View {
    @ObservedObject var store: PulseStore

    private var accounts: [String] { store.costs.map(\.id) }

    private var projects: [String] {
        let names = Set(store.projects.map(\.project))
        func tokens(_ p: String) -> Int { store.projects.filter { $0.project == p }.reduce(0) { $0 + $1.tokens } }
        return names.sorted { tokens($0) > tokens($1) }
    }

    private func cell(_ project: String, _ account: String) -> ProjectCost? {
        store.projects.first { $0.project == project && $0.account == account }
    }

    private func cellView(_ rows: [ProjectCost]) -> some View {
        let tokens = rows.reduce(0) { $0 + $1.tokens }
        let known = rows.compactMap(\.usd)
        let partial = !known.isEmpty && rows.contains { $0.priceMissing == true || ($0.usd == nil && $0.tokens > 0) }
        return VStack(alignment: .trailing, spacing: 0) {
            if tokens == 0 { Text("—").foregroundStyle(.secondary) }
            else {
                Text(known.isEmpty ? "—" : (partial ? "≥ " : "") + currency(known.reduce(0, +)))
                    .foregroundStyle(known.isEmpty ? .secondary : .primary)
                Text(compactTokens(tokens)).font(.system(size: 9.5)).foregroundStyle(.secondary)
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if store.projects.isEmpty {
                Text(tr("Нет данных за 30 дней")).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView([.vertical, .horizontal]) {
                    Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 6) {
                        GridRow {
                            Text(tr("Проект"))
                            ForEach(accounts, id: \.self) { Text($0).gridColumnAlignment(.trailing) }
                            Text(tr("Итого")).gridColumnAlignment(.trailing)
                        }.foregroundStyle(.secondary)
                        Divider().gridCellColumns(accounts.count + 2)
                        ForEach(projects, id: \.self) { project in
                            GridRow {
                                Text(project).lineLimit(1)
                                ForEach(accounts, id: \.self) { account in
                                    cellView(cell(project, account).map { [$0] } ?? [])
                                }
                                cellView(store.projects.filter { $0.project == project }).fontWeight(.semibold)
                            }
                        }
                    }.font(.callout).monospacedDigit().padding(4)
                }
            }
            Text(tr(costExplanation))
                .font(.caption2).foregroundStyle(.tertiary)
        }
        .padding(14).frame(minWidth: 480, minHeight: 240)
    }
}
