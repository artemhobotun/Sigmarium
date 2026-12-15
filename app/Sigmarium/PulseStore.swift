import Foundation
import SwiftUI

struct QuotaWindow: Codable {
    let kind: String
    let remainingPercent: Double?
    let resetsAt: Date?
    let windowMinutes: Int?
    var lastKnownAt: Date? = nil
    var modelTitle: String? = nil

    init(kind: String, remainingPercent: Double?, resetsAt: Date?, windowMinutes: Int?) {
        self.kind = kind; self.remainingPercent = remainingPercent
        self.resetsAt = resetsAt; self.windowMinutes = windowMinutes
    }

}

struct QuotaCard: Codable, Identifiable {
    let id, provider, label: String
    var accountEmail, plan: String?
    var accountKey: String? = nil
    var status: String
    var updatedAt: Date?
    var windows: [QuotaWindow]
    var issue: String? = nil
    var layoutSlot: String? = nil
    /// Antigravity profile name from ~/.agy-profiles/NAME/.label, shown instead of its number.
    var profileLabel: String? = nil

    init(id: String, provider: String, label: String, accountEmail: String?, plan: String?,
         status: String, updatedAt: Date?, windows: [QuotaWindow]) {
        self.id = id; self.provider = provider; self.label = label
        self.accountEmail = accountEmail; self.plan = plan
        self.status = status; self.updatedAt = updatedAt; self.windows = windows
    }

    func merging(previous: Self?) -> Self {
        guard let previous, let accountKey, previous.accountKey == accountKey else { return self }
        var next = self
        if status == "error" || status == "unavailable" {
            next.windows = previous.windows
            next.updatedAt = previous.updatedAt
            for i in next.windows.indices where next.windows[i].remainingPercent != nil {
                next.windows[i].lastKnownAt = next.windows[i].lastKnownAt ?? previous.updatedAt
            }
        } else {
            for i in next.windows.indices where next.windows[i].remainingPercent == nil {
                guard var old = previous.windows.first(where: { $0.kind == next.windows[i].kind }),
                      old.remainingPercent != nil else { continue }
                old.lastKnownAt = old.lastKnownAt ?? previous.updatedAt
                next.windows[i] = old
            }
        }
        return next
    }
}

struct ServiceCost: Decodable, Identifiable {
    let provider, status: String
    let todayUSD, last7DaysUSD, last30DaysUSD: Double?
    let updatedAt: Date?
    // Новые поля учёта расхода. Опциональные: старый кэш без них декодируется как раньше.
    var account: String? = nil
    var label: String? = nil
    var tokensToday: Int? = nil
    var tokens7Days: Int? = nil
    var tokens30Days: Int? = nil
    var calls30Days: Int? = nil
    var estimate: Bool? = nil
    var priceMissing: Bool? = nil
    /// Сумма USD известна только для части токенов (в панели «≥ $»).
    var todayPartial: Bool? = nil
    var last7DaysPartial: Bool? = nil
    var last30DaysPartial: Bool? = nil
    var id: String { account ?? provider }
}

/// Расход одного проекта на одном аккаунте за 30 дней (окно «По проектам»).
struct ProjectCost: Decodable, Identifiable {
    let project, account: String
    let tokens: Int
    var calls: Int? = nil
    var usd: Double? = nil
    var estimate: Bool? = nil
    var priceMissing: Bool? = nil
    var id: String { project + "|" + account }
}

struct CostSnapshot: Decodable {
    let schemaVersion: Int
    let generatedAt: Date
    let costs: [ServiceCost]
    let projects: [ProjectCost]
}

struct Snapshot: Codable {
    var schemaVersion = 1
    let generatedAt: Date
    let cards: [QuotaCard]
    var issue: String?
}

private let appID = "com.github.artemhobotun.ai-pulse"

private func cacheURL() throws -> URL {
    let root = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        .appendingPathComponent(appID, isDirectory: true)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true,
                                            attributes: [.posixPermissions: 0o700])
    return root.appendingPathComponent("usage.json")
}

private func decode(_ data: Data) throws -> Snapshot {
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    let snapshot = try decoder.decode(Snapshot.self, from: data)
    guard snapshot.schemaVersion == 1 else { throw CocoaError(.fileReadCorruptFile) }
    return snapshot
}

private func readCollector(_ arguments: [String] = []) throws -> Data {
    guard let resources = Bundle.main.resourceURL else { throw CocoaError(.fileNoSuchFile) }
    let process = Process()
    process.executableURL = resources.appendingPathComponent("bin/sigmarium-data")
    process.arguments = arguments
    var env = ProcessInfo.processInfo.environment
    env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:" + (env["PATH"] ?? "/usr/bin:/bin")
    process.environment = env

    // Only the local menu UI receives identities for tooltips. Shell diagnostics omit them.
    var descriptors: [Int32] = [-1, -1]
    guard socketpair(AF_UNIX, SOCK_STREAM, 0, &descriptors) == 0 else { throw CocoaError(.fileReadUnknown) }
    let reader = FileHandle(fileDescriptor: descriptors[0], closeOnDealloc: true)
    let writer = FileHandle(fileDescriptor: descriptors[1], closeOnDealloc: true)
    process.standardOutput = FileHandle.nullDevice
    process.standardError = FileHandle.nullDevice
    process.standardInput = writer
    try process.run()
    defer { if process.isRunning { process.terminate(); process.waitUntilExit() } }
    try writer.close()
    let data = try reader.readToEnd() ?? Data()
    process.waitUntilExit()
    guard process.terminationStatus == 0 else { throw CocoaError(.fileReadUnknown) }
    return data
}

@MainActor
final class PulseStore: ObservableObject {
    static let shared = PulseStore()

    @Published private(set) var cards: [QuotaCard] = []
    @Published private(set) var usageBusy = false
    @Published private(set) var usageError: String?
    @Published private(set) var updated: Date?
    @Published private(set) var health = HealthCheck()
    @Published private(set) var antigravityDesktopKey: String?

    @Published var costs: [ServiceCost] = []
    @Published var projects: [ProjectCost] = []
    @Published private(set) var costBusy = false
    @Published private(set) var costError: String?
    @Published private(set) var costUpdatedAt: Date?

    func refreshCostNow() {
        guard !costBusy else { return }
        costBusy = true
        Task {
            defer { costBusy = false }
            do {
                let data = try await Task.detached(priority: .utility) {
                    let decoder = JSONDecoder()
                    decoder.dateDecodingStrategy = .iso8601
                    return try decoder.decode(CostSnapshot.self, from: readCollector(["--cost"]))
                }.value
                guard data.schemaVersion == 1 else { throw CocoaError(.fileReadCorruptFile) }
                costs = data.costs
                projects = data.projects
                costUpdatedAt = data.generatedAt
                costError = nil
            } catch {
                costError = "Данные недоступны"
            }
        }
    }

    private var started = false
    private var lastAttempt: Date?

    func start() {
        guard !started else { return }
        started = true
        if let url = try? cacheURL(), let data = try? Data(contentsOf: url),
           let snapshot = try? decode(data) {
            cards = snapshot.cards
            updateHealth()
        }
        Task { [weak self] in
            while let self, !Task.isCancelled {
                await self.refresh()
                do { try await Task.sleep(for: .seconds(60)) } catch { break }
            }
        }
    }

    func refresh(force: Bool = false) async {
        guard !usageBusy, force || Date().timeIntervalSince(lastAttempt ?? .distantPast) >= 55 else { return }
        usageBusy = true
        lastAttempt = Date()
        defer { usageBusy = false; updateHealth() }
        do {
            let snapshot = try await Task.detached(priority: .utility) { try decode(readCollector()) }.value
            switch snapshot.issue {
            case "no-codexbar": usageError = "Установите CodexBar"
            case "no-providers": usageError = "Включите сервисы в CodexBar"
            case "configuration": usageError = "Настройки CodexBar недоступны"
            case "workspace-config": usageError = "Проверьте настройки областей Codex"
            default: usageError = nil
            }
            cards = snapshot.cards.map { card in
                card.merging(previous: cards.first { $0.id == card.id })
            }
            if snapshot.issue == nil { writeCache(generatedAt: snapshot.generatedAt) }
        } catch {
            usageError = "Не удалось обновить квоты"
            cards = cards.map { card in
                var stale = card
                stale.status = "error"
                return stale
            }
        }
    }

    func clearAntigravityDesktop() { antigravityDesktopKey = nil }

    func refreshAntigravityDesktop() async {
        let key = await Task.detached(priority: .utility) {
            try? JSONDecoder().decode(String?.self, from: readCollector(["--antigravity-desktop"]))
        }.value
        guard !Task.isCancelled else { return }
        antigravityDesktopKey = key
    }

    private func writeCache(generatedAt: Date) {
        let redacted = cards.map { card in
            var copy = card
            copy.accountEmail = nil
            copy.plan = nil
            return copy
        }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let url = try? cacheURL(),
           let data = try? encoder.encode(Snapshot(generatedAt: generatedAt, cards: redacted)) {
            try? data.write(to: url, options: .atomic)
        }
    }

    private func updateHealth(now: Date = Date()) {
        updated = cards.compactMap(\.updatedAt).max()
        health = HealthCheck(cards: accountCards(from: cards), error: usageError, now: now)
    }
}

// MARK: - Account cards (one card per account, max 2 rings)

/// One ring on an account card. `window == nil` renders as an empty ring ("—").
struct Ring: Identifiable {
    let id: String
    let label: String
    let window: QuotaWindow?
}

/// What the panel shows: one card per account. Claude and Codex cards come 1:1 from the data.
/// All Antigravity families of one account (Gemini, Anthropic) are folded into a single card.
struct AccountCard: Identifiable {
    let id: String
    let provider: String
    let accountKey: String?
    let title: String
    let subtitle: String?
    let email, plan: String?
    let status: String
    let rings: [Ring]
    let updatedAt: Date?
    var anonymousAccount = false
    var extraRings: [Ring] = []
    var issue: String? = nil
    var desktopActive = false
    var layoutSlot: String? = nil

    var layoutKey: String {
        CardLayout.key(provider: provider, slot: layoutSlot ?? id, account: layoutSlot == nil ? accountKey : nil)
    }
}

private let providerRank = ["claude": 0, "codex": 1, "antigravity": 2, "lovable": 3]

private func antigravityRings(_ family: QuotaCard) -> [Ring] {
    ["session", "weekly", "model"].compactMap { kind in
        guard let window = family.windows.first(where: { $0.kind == kind && $0.remainingPercent != nil })
        else { return nil }
        let period = kind == "session" ? "5 ч" : "Неделя"
        let label = window.modelTitle ?? (family.id.hasPrefix("antigravity-gemini") ? "Gemini · " + period : period)
        return Ring(id: family.id + "-" + kind, label: label, window: window)
    }
}

func accountCards(from cards: [QuotaCard], antigravityDesktopKey: String? = nil) -> [AccountCard] {
    var result: [AccountCard] = []
    var gravity: [String: [QuotaCard]] = [:]
    var gravityOrder: [String] = []
    for card in cards {
        if card.provider == "antigravity" {
            let key = card.id.contains(":") ? String(card.id.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)[1]) : ""
            if gravity[key] == nil { gravityOrder.append(key) }
            gravity[key, default: []].append(card)
            continue
        }
        let title = ["claude": "Claude", "lovable": "Lovable"][card.provider] ?? "Codex"
        var sub = card.label
        // The subtitle is only the account name: "Codex Slava" -> "Slava", "codex-3 · Plus" -> "3 · Plus".
        for prefix in ["claude-", "codex-", "claude ", "codex "] where sub.lowercased().hasPrefix(prefix) {
            sub.removeFirst(prefix.count)
        }
        if sub == "main" { sub = "Main" }
        let rings = card.windows.prefix(2).enumerated().map { index, window in
            Ring(id: "\(card.id)-\(index)", label: ringLabel(window), window: window)
        }
        result.append(AccountCard(id: card.id, provider: card.provider, accountKey: card.accountKey,
                                  title: title, subtitle: card.provider == "lovable" ? nil : sub,
                                  email: card.accountEmail, plan: card.plan, status: card.status,
                                  rings: Array(rings), updatedAt: card.updatedAt, issue: card.issue, layoutSlot: card.layoutSlot))
    }
    for (index, key) in gravityOrder.enumerated() {
        let families = gravity[key] ?? []
        let gemini = families.first { $0.id.hasPrefix("antigravity-gemini") }
        let thirdParty = families.first { $0.id.hasPrefix("antigravity-claude-gpt") }
        let rings = gemini.map(antigravityRings) ?? []
        let extras = thirdParty.map(antigravityRings) ?? []
        result.append(AccountCard(id: "antigravity:" + key, provider: "antigravity",
                                  accountKey: gemini?.accountKey ?? thirdParty?.accountKey, title: "Antigravity",
                                  subtitle: gemini?.profileLabel ?? (gravityOrder.count > 1 ? "\(index + 1)" : nil),
                                  email: gemini?.accountEmail, plan: gemini?.plan,
                                  status: gemini?.status ?? "unavailable", rings: rings, updatedAt: gemini?.updatedAt,
                                  anonymousAccount: key.isEmpty, extraRings: extras, issue: gemini?.issue,
                                  desktopActive: key == antigravityDesktopKey))
    }
    // Claude accounts, then Codex (main, 2, 3...), then Antigravity accounts; stable within a group.
    return result.enumerated().sorted {
        let (a, b) = (providerRank[$0.element.provider] ?? 9, providerRank[$1.element.provider] ?? 9)
        return a != b ? a < b : $0.offset < $1.offset
    }.map(\.element)
}

func accountCardSlots(_ cards: [AccountCard]) -> [AccountCard?] {
    if Set(cards.map(\.provider)).count <= 1 { return cards.map(Optional.some) }

    let primary = ["claude-main", "claude-2"].map { id in cards.first { $0.id == id } }
        + [cards.first { $0.provider == "antigravity" }]
    // Lovable takes the free place under Antigravity.
    let secondary = ["codex-main", "codex-2"].map { id in cards.first { $0.id == id } }
        + [cards.first { $0.provider == "lovable" }]
    let slots = [primary, secondary].filter { row in row.contains { $0 != nil } }.flatMap { $0 }
    let placed = Set(slots.compactMap { $0?.id })
    return Array((slots + cards.filter { !placed.contains($0.id) }.map(Optional.some))
        .reversed().drop(while: { $0 == nil }).reversed())
}

private func ringLabel(_ window: QuotaWindow) -> String {
    if let title = window.modelTitle {
        guard PulseLanguage.current == .en, ["daily", "balance"].contains(window.kind) else { return title }
        return title.replacingOccurrences(of: "День", with: "Today")
            .replacingOccurrences(of: " из ", with: " of ")
            .replacingOccurrences(of: "Баланс", with: "Balance")
    }
    switch window.kind {
    case "session": return "Сессия"
    case "weekly": return "Неделя"
    case "30d": return "30 дней"
    default: return window.windowMinutes.map { "\($0) мин" } ?? "Окно"
    }
}

// MARK: - Preview fixtures (AI_PULSE_PREVIEW)

extension PulseStore {
    /// 2 Claude + 3 Codex + 3 Antigravity accounts, for layout checks. No network, no private data.
    func loadPreviewFixtures(limit: Int? = nil) {
        let now = Date()
        func window(_ kind: String, _ pct: Double?, hours: Double) -> QuotaWindow {
            QuotaWindow(kind: kind, remainingPercent: pct, resetsAt: now.addingTimeInterval(hours * 3600), windowMinutes: nil)
        }
        func card(_ id: String, _ provider: String, _ label: String, _ windows: [QuotaWindow], status: String = "ok") -> QuotaCard {
            QuotaCard(id: id, provider: provider, label: label, accountEmail: nil, plan: nil,
                      status: status, updatedAt: now, windows: windows)
        }
        var list = [
            card("claude-main", "claude", "claude-main", [window("session", 91, hours: 3.5), window("weekly", 4, hours: 52)]),
            card("claude-2", "claude", "claude-2", [window("session", 87, hours: -1.2), window("weekly", 71, hours: 120)],
                 status: "error"),
            card("codex-main", "codex", "codex-main", [window("session", 100, hours: 5), window("weekly", 0, hours: 70)]),
            card("codex-2", "codex", "codex-2", [window("weekly", 67, hours: 98)]),
            card("codex-3", "codex", "3 · Personal", [window("session", 75, hours: 4), window("weekly", 61, hours: 98)]),
            card("codex-3-business", "codex", "3 · Business", [], status: "unavailable"),
        ]
        for n in 1...3 {
            let key = n == 1 ? "" : ":acct\(n)"
            var windows = [window("weekly", [44, 82, 12][n - 1], hours: 140)]
            if n == 2 {
                windows.insert(window("session", 78, hours: 1.5), at: 0)
                list.append(card("antigravity-claude-gpt" + key, "antigravity", "Claude/GPT · \(n)",
                                 [window("session", 63, hours: 1), window("weekly", 55, hours: 140)]))
            }
            list.append(card("antigravity-gemini" + key, "antigravity", "Gemini · \(n)", windows))
        }
        cards = limit.map { Array(list.prefix(max(0, $0))) } ?? list
        costUpdatedAt = now
        costs = [ServiceCost(provider: "claude", status: "ok", todayUSD: 21.4, last7DaysUSD: 91.35,
                             last30DaysUSD: 326.8, updatedAt: now, label: "Claude Main")]
        updateHealth(now: now)
    }
}
