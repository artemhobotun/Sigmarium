import AppKit

@main
struct TileEditorTests {
    @MainActor static func main() throws {
        let suite = "Sigmarium-Tests-" + UUID().uuidString
        let storage = try require(UserDefaults(suiteName: suite))
        defer { storage.removePersistentDomain(forName: suite) }
        let editor = TileEditor(storage: storage)
        let a = accountKey(id: "codex-main", fingerprint: "fixture-a")
        let b = accountKey(id: "codex-2", fingerprint: "fixture-b")
        let c = accountKey(id: "codex-3", fingerprint: "fixture-c")
        let defaults: [String?] = [a, b, nil]

        editor.begin(defaults)
        editor.setColumns(.one, slideDuration: 0.26)
        editor.setColumns(.three, slideDuration: 0.26)
        precondition(editor.layout.columns == nil && editor.pendingColumns == .three)
        editor.finish()
        precondition(TileEditor(storage: storage).layout.columns == .three)
        editor.restoreOrder()

        editor.begin(defaults)
        precondition(editor.editDefaults == defaults)
        let session = editor.session
        precondition(!editor.move(a, session: UUID(), to: 1, defaults: defaults))
        precondition(!editor.move(a, session: session, to: -1, defaults: defaults))
        precondition(editor.move(b, session: session, to: 0, defaults: [c, a, b]))
        precondition(editor.move(a, session: session, to: 2, defaults: defaults))
        let greenLeaf = TileIcon(symbol: .leaf, tint: .green)
        editor.iconBinding(for: a).wrappedValue = greenLeaf
        precondition(TileEditor(storage: storage).layout.order == nil)
        editor.finish()
        precondition(editor.editDefaults == nil && !editor.isEditing && editor.session != session)
        precondition(!editor.move(a, session: session, to: 1, defaults: defaults))

        // Labels and source order can change while the identified account stays the same.
        let aInSecondSlot = accountKey(id: "codex-2", fingerprint: "fixture-a")
        let bInMainSlot = accountKey(id: "codex-main", fingerprint: "fixture-b")
        let reopened = TileEditor(storage: storage)
        precondition(reopened.layout.slots(default: [bInMainSlot, aInSecondSlot]) == [b, nil, a])
        precondition(reopened.icon(for: aInSecondSlot) == greenLeaf)
        precondition(reopened.icon(for: bInMainSlot) == TileIcon())
        precondition(reopened.layout.slots(default: [b, c]) == [b, nil, a, c])
        precondition(reopened.layout.slots(default: [c, a, b]) == [b, nil, a, c])
        let anonymousMain = accountKey(id: "codex-main", fingerprint: nil)
        precondition(reopened.icon(for: anonymousMain) == TileIcon())
        precondition(reopened.layout.slots(default: [anonymousMain, b]) == [b, nil, a, anonymousMain])

        reopened.restoreOrder()
        precondition(reopened.layout.slots(default: defaults) == defaults)
        precondition(reopened.icon(for: a) == greenLeaf)
        reopened.begin([a, b])
        precondition(reopened.move(b, session: reopened.session, to: 2, defaults: [a, b]))
        reopened.iconBinding(for: a).wrappedValue = TileIcon()
        reopened.finish()
        let reset = TileEditor(storage: storage)
        precondition(reset.layout.order == [a, nil, b])
        precondition(reset.layout.icons.isEmpty)
        precondition(reset.layout.columns == .three)

        let oldIcon = try JSONDecoder().decode(TileIcon.self, from: Data(#"{"tint":"green"}"#.utf8))
        precondition(oldIcon == TileIcon(tint: .green))
        verifyColumns()
        verifyStacks()
        verifyHealth()
        precondition(TileMotion.system.isEnabled(reduceMotion: false))
        precondition(!TileMotion.system.isEnabled(reduceMotion: true))
        precondition(TileMotion.always.isEnabled(reduceMotion: true))
        precondition(!TileMotion.never.isEnabled(reduceMotion: false))
        try verifyArtwork(editor: reset, storage: storage, key: a)
    }

    private static func verifyColumns() {
        let defaults: [String?] = ["a", nil, "b", "c"]
        var layout = CardLayout(order: ["a", nil, "b", "c", "offline"])
        precondition(layout.columnCount(default: defaults) == 3)
        precondition(layout.visibleSlots(default: ["a", "b"]) == ["a", "b"])
        precondition(layout.columnCount(default: ["a"]) == 1)
        precondition(layout.columnCount(default: ["a", "b"]) == 2)
        layout.columns = .one
        precondition(layout.columnCount(default: defaults) == 1)
        precondition(layout.visibleSlots(default: defaults) == ["a", "b", "c"])
        precondition(layout.swap("b", with: 0, defaults: defaults))
        layout.columns = .two
        precondition(layout.swap("b", with: 3, defaults: defaults))
        precondition(layout.visibleSlots(default: defaults) == ["a", "c", "b"])
        precondition(layout.visibleSlots(default: ["a", "b", "c", "offline"]).contains("offline"))
        layout.columns = .three
        precondition(layout.visibleSlots(default: ["a", "b"]) == [nil, "a", nil, nil, "b"])
    }

    private static func verifyStacks() {
        let defaults: [String?] = ["claude", "codex-3", "codex-3-business", "antigravity"]
        var layout = CardLayout(columns: .three)
        precondition(layout.createStack(["codex-3", "codex-3-business"], defaults: defaults))
        let stack = layout.stacks![0]
        precondition(layout.visibleSlots(default: defaults) == ["claude", stack.id, "antigravity"])
        precondition(layout.swap(stack.id, with: 0, defaults: defaults))
        layout.select("codex-3-business", in: stack.id)
        precondition(layout.stack(for: stack.id)?.selected == "codex-3-business")
        precondition(layout.visibleSlots(default: ["claude", "codex-3", "antigravity"])[0] == stack.id)
        layout.ungroup(stack.id, defaults: defaults)
        precondition(layout.visibleSlots(default: defaults) == ["codex-3", "codex-3-business", "claude", "antigravity"])
    }

    private static func verifyHealth() {
        let now = Date()
        func account(_ title: String, age: TimeInterval, status: String = "ok",
                     percent: Double? = 75, issue: String? = nil, lastKnown: Bool = false) -> AccountCard {
            var window = QuotaWindow(kind: "weekly", remainingPercent: percent, resetsAt: nil, windowMinutes: nil)
            window.lastKnownAt = lastKnown ? now.addingTimeInterval(-420) : nil
            return AccountCard(id: title, provider: "claude", accountKey: nil, title: title, subtitle: nil,
                               email: nil, plan: nil, status: status,
                               rings: [Ring(id: "weekly", label: "Неделя", window: window)],
                               updatedAt: now.addingTimeInterval(-age), issue: issue)
        }
        let fresh = account("Claude", age: 30)
        let spare = account("Claude 2", age: 400, status: "unavailable", percent: nil, issue: "quota-source")
        let cached = account("Codex", age: 450, lastKnown: true)
        let auth = account("Claude 3", age: 30, status: "error", percent: nil, issue: "authorization")
        let working = HealthCheck(cards: [fresh, spare], now: now)
        precondition(working.anyFresh && working.issues.isEmpty)
        let degraded = HealthCheck(cards: [fresh, cached, auth], now: now)
        precondition(degraded.anyFresh && degraded.issues.count == 2)
        let unavailable = HealthCheck(cards: [cached], error: "Ошибка источника", now: now)
        precondition(!unavailable.anyFresh && unavailable.issues.count == 2)
    }

    @MainActor private static func verifyArtwork(editor: TileEditor, storage: UserDefaults, key: String) throws {
        let drawing = try require(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 192, pixelsHigh: 96, bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0
        ))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: drawing)
        NSColor.gray.setFill()
        NSRect(x: 48, y: 16, width: 96, height: 64).fill()
        NSGraphicsContext.restoreGraphicsState()
        let original = try require(drawing.cgImage)
        let image = NSImage(cgImage: original, size: NSSize(width: 192, height: 96))
        let green = try require(TileArtwork.recolor(image, tint: .green))
        let bitmap = NSBitmapImageRep(cgImage: try require(green.cgImage(forProposedRect: nil, context: nil, hints: nil)))
        let center = try require(bitmap.colorAt(x: 48, y: 24)?.usingColorSpace(.deviceRGB))
        precondition(center.greenComponent > center.redComponent)
        precondition(bitmap.colorAt(x: 0, y: 0)?.alphaComponent == 0)

        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png")
        defer { try? FileManager.default.removeItem(at: file) }
        try require(drawing.representation(using: .png, properties: [:])).write(to: file)
        let png = try require(TileArtwork.importImage(at: file))
        let thumbnail = try require(NSBitmapImageRep(data: png))
        precondition(thumbnail.pixelsWide == 96 && thumbnail.pixelsHigh == 48)
        let custom = TileIcon(imagePNG: png)
        editor.begin([key])
        editor.iconBinding(for: key).wrappedValue = custom
        editor.finish()
        precondition(TileEditor(storage: storage).icon(for: key) == custom)
        precondition(TileArtwork.importImage(at: file.appendingPathExtension("missing")) == nil)
    }

    private static func accountKey(id: String, fingerprint: String?) -> String {
        var row = QuotaCard(id: id, provider: "codex", label: id, accountEmail: nil, plan: nil,
                            status: "unavailable", updatedAt: nil, windows: [])
        row.accountKey = fingerprint
        return accountCards(from: [row])[0].layoutKey
    }

    private static func require<Value>(_ value: Value?) throws -> Value {
        guard let value else { throw CocoaError(.fileReadUnknown) }
        return value
    }
}
