import Foundation

struct TileIcon: Codable, Equatable {
    enum Symbol: String, CaseIterable, Codable {
        case sparkle, terminal, code, bolt, star, leaf, globe, wave

        var systemName: String {
            switch self {
            case .sparkle: return "sparkle"
            case .terminal: return "terminal"
            case .code: return "chevron.left.forwardslash.chevron.right"
            case .bolt: return "bolt.fill"
            case .star: return "star.fill"
            case .leaf: return "leaf.fill"
            case .globe: return "globe"
            case .wave: return "waveform.path.ecg"
            }
        }
    }

    enum Tint: String, CaseIterable, Codable {
        case orange, green, cyan, blue, indigo, purple, pink, gray
    }

    var symbol: Symbol? = nil
    var tint: Tint? = nil
    var imagePNG: Data? = nil
}

enum TileColumns: Int, Codable, CaseIterable {
    case automatic = 0
    case one = 1
    case two = 2
    case three = 3

    func resolved(accountCount: Int) -> Int {
        self == .automatic ? max(1, min(3, accountCount)) : rawValue
    }
}

enum TileMotion: String {
    static let preferenceKey = "aiPulse.tileMotion"

    case system, always, never

    func isEnabled(reduceMotion: Bool) -> Bool {
        switch self {
        case .system: return !reduceMotion
        case .always: return true
        case .never: return false
        }
    }
}

struct CardStack: Codable, Identifiable {
    var id = "stack:" + UUID().uuidString
    let members: [String]
    var selected: String?
}

struct CardLayout: Codable {
    var order: [String?]? = nil
    var icons: [String: TileIcon] = [:]
    var columns: TileColumns? = nil
    var stacks: [CardStack]? = nil

    func stack(for key: String) -> CardStack? { stacks?.first { $0.id == key } }

    private func grouped(_ defaults: [String?]) -> [String?] {
        var seen = Set<String>()
        return defaults.compactMap { slot -> String?? in
            guard let slot else { return .some(nil) }
            let key = stacks?.first { $0.members.contains(slot) }?.id ?? slot
            return seen.insert(key).inserted ? .some(key) : nil
        }
    }

    static func key(provider: String, slot: String, account: String?) -> String {
        if let account, !account.isEmpty { return "account:\(provider):\(account)" }
        return "slot:\(slot)"
    }

    func slots(default defaults: [String?]) -> [String?] {
        let defaults = grouped(defaults)
        guard let order else { return defaults }
        // Keep a slot reserved when an identified account temporarily stops reporting.
        let placed = Set(order.compactMap { $0 })
        let newKeys = defaults.compactMap { $0 }.filter { !placed.contains($0) }
        return order + newKeys.map(Optional.some)
    }

    func columnCount(default defaults: [String?]) -> Int {
        (columns ?? .automatic).resolved(accountCount: grouped(defaults).compactMap { $0 }.count)
    }

    func visibleSlots(default defaults: [String?]) -> [String?] {
        let slots = slots(default: defaults)
        let visible = Set(grouped(defaults).compactMap { $0 })
        return visibleIndexes(in: slots, defaults: defaults).map { index in
            slots[index].flatMap { visible.contains($0) ? $0 : nil }
        }
    }

    private func visibleIndexes(in slots: [String?], defaults: [String?]) -> [Int] {
        let visible = Set(grouped(defaults).compactMap { $0 })
        let actual = slots.indices.filter { slots[$0].map(visible.contains) == true }
        guard columnCount(default: defaults) == 3, let last = actual.last else { return actual }
        // Preserve spaces in the original three-column layout without extra empty rows.
        let endOfRow = ((last + 3) / 3) * 3
        return Array(slots.indices.prefix(endOfRow))
    }

    mutating func swap(_ key: String, with target: Int, defaults: [String?]) -> Bool {
        var slots = slots(default: defaults)
        let indexes = visibleIndexes(in: slots, defaults: defaults)
        let count = columnCount(default: defaults)
        let paddedCount = ((indexes.count + count - 1) / count) * count
        guard target >= 0, target < paddedCount, grouped(defaults).contains(key),
              let source = slots.firstIndex(of: key) else { return false }
        if target < indexes.count {
            let destination = indexes[target]
            guard destination != source else { return false }
            slots.swapAt(source, destination)
        } else if count == 3 {
            slots += Array(repeating: nil, count: target + 1 - slots.count)
            slots.swapAt(source, target)
        } else {
            // A blank at the end of a compact layout accepts a move to the end.
            slots.remove(at: source)
            slots.append(key)
        }
        order = slots
        return true
    }

    mutating func setIcon(_ icon: TileIcon, for key: String) {
        icons[key] = icon == TileIcon() ? nil : icon
    }

    mutating func createStack(_ keys: Set<String>, defaults: [String?]) -> Bool {
        let arranged = slots(default: defaults)
        let visible = Set(grouped(defaults).compactMap { $0 })
        let members = arranged.compactMap { $0 }.filter { keys.contains($0) && visible.contains($0) && stack(for: $0) == nil }
        guard members.count >= 2 else { return false }
        let newStack = CardStack(members: members, selected: members.first)
        stacks = (stacks ?? []) + [newStack]
        order = arranged.compactMap { slot -> String?? in
            guard let slot, members.contains(slot) else { return .some(slot) }
            return slot == members[0] ? .some(newStack.id) : nil
        }
        return true
    }

    mutating func ungroup(_ key: String, defaults: [String?]) {
        guard let stack = stack(for: key) else { return }
        order = slots(default: defaults).flatMap { $0 == key ? stack.members.map(Optional.some) : [$0] }
        stacks?.removeAll { $0.id == key }
    }

    mutating func select(_ member: String, in key: String) {
        guard let index = stacks?.firstIndex(where: { $0.id == key }),
              stacks?[index].members.contains(member) == true else { return }
        stacks?[index].selected = member
    }
}
