import SwiftUI

struct HealthCheck {
    private(set) var anyFresh = false
    private(set) var issues: [String] = []

    init(cards: [AccountCard] = [], error: String? = nil, now: Date = Date()) {
        if let error { issues.append(error) }
        for card in cards where card.issue != "quota-source" {
            let title = [card.title, card.subtitle].compactMap { $0 }.joined(separator: " ")
            let windows = (card.rings + card.extraRings).map(\.window)
            let current = card.status == "ok" || card.status == "partial"
            let recent = card.updatedAt.map { now.timeIntervalSince($0) < 300 } ?? false
            let fresh = current && recent && windows.contains {
                $0?.remainingPercent != nil && $0?.lastKnownAt == nil
            }
            anyFresh = anyFresh || fresh
            if card.issue == "authorization" {
                issues.append("\(title): обновите доступ в CodexBar")
            } else if card.issue == "claude-cli" {
                issues.append("\(title): не найден Claude Code CLI, запустите bin/check")
            } else if card.issue == "antigravity-cli" {
                issues.append("\(title): нужен Antigravity CLI (agy) 1.5.22+, запустите bin/check")
            } else if card.issue == "antigravity-quota-unavailable" {
                issues.append("\(title): Квота Antigravity недоступна")
            } else if windows.allSatisfy({ $0?.remainingPercent == nil }) {
                issues.append("\(title): лимиты недоступны")
            } else if !fresh {
                issues.append("\(title): данные устарели")
            } else if card.status == "partial" || windows.contains(where: {
                $0?.remainingPercent == nil || $0?.lastKnownAt != nil
            }) {
                issues.append("\(title): часть лимитов требует обновления")
            }
        }
    }

    var dot: Color {
        if issues.isEmpty { return anyFresh ? .green : .secondary }
        return anyFresh ? .yellow : .red
    }

    var summary: String {
        if !issues.isEmpty { return issues.joined(separator: "\n") }
        return anyFresh ? "Данные лимитов актуальны" : "Ожидаю первый замер лимитов"
    }
}
