import AppKit
import SwiftUI
import UniformTypeIdentifiers

final class TileEditor: ObservableObject {
    private static let storageKey = "aiPulse.tileLayout.v1"
    private let storage: UserDefaults?
    private(set) var session = UUID()
    private(set) var editDefaults: [String?]?
    private var columnTransition: Task<Void, Never>?

    @Published private(set) var layout: CardLayout
    @Published private(set) var isEditing = false
    @Published private(set) var pendingColumns: TileColumns?

    init(storage: UserDefaults? = .standard) {
        self.storage = storage
        layout = storage?.data(forKey: Self.storageKey)
            .flatMap { try? JSONDecoder().decode(CardLayout.self, from: $0) } ?? CardLayout()
    }

    func begin(_ defaults: [String?]) {
        guard !isEditing else { return }
        editDefaults = defaults
        layout.order = layout.slots(default: defaults)
        session = UUID()
        isEditing = true
    }

    func finish() {
        guard isEditing else { return }
        applyPendingColumns()
        session = UUID()
        editDefaults = nil
        save()
        isEditing = false
    }

    func restoreOrder() {
        layout.order = nil
        if !isEditing { save() }
    }

    func setColumns(_ mode: TileColumns, slideDuration: Double) {
        guard isEditing else { return }
        columnTransition?.cancel()
        pendingColumns = mode
        // Keep the window at its current width until the selection finishes sliding.
        columnTransition = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: .seconds(slideDuration + 0.025)) }
            catch { return }
            self?.applyPendingColumns()
        }
    }

    private func applyPendingColumns() {
        columnTransition?.cancel()
        columnTransition = nil
        if let pendingColumns {
            layout.columns = pendingColumns
            self.pendingColumns = nil
        }
    }

    func icon(for key: String) -> TileIcon { layout.icons[key] ?? TileIcon() }

    func iconBinding(for key: String) -> Binding<TileIcon> {
        Binding(get: { self.icon(for: key) }, set: { icon in
            if self.isEditing { self.layout.setIcon(icon, for: key) }
        })
    }

    func move(_ key: String, session: UUID, to index: Int, defaults: [String?]) -> Bool {
        guard isEditing, self.session == session else { return false }
        var next = layout
        guard next.swap(key, with: index, defaults: editDefaults ?? defaults) else { return false }
        layout = next
        return true
    }

    func createStack(_ keys: Set<String>, defaults: [String?]) {
        guard isEditing else { return }
        _ = layout.createStack(keys, defaults: defaults)
    }

    func suggestedStack(_ cards: [AccountCard?]) {
        guard !isEditing, layout.stacks == nil, layout.order == nil else { return }
        let numbered = cards.compactMap { $0 }.filter { card in
            card.id == "codex-3" || card.id == "codex-3-business"
        }
        if layout.createStack(Set(numbered.map(\.layoutKey)), defaults: cards.map({ $0?.layoutKey })) {
            save()
        }
    }

    func ungroup(_ key: String, defaults: [String?]) {
        guard isEditing else { return }
        layout.ungroup(key, defaults: defaults)
    }

    func select(_ member: String, in key: String) {
        layout.select(member, in: key)
        save()
    }

    func availableToGroup(_ cards: [AccountCard]) -> [AccountCard] {
        cards.filter { card in !(layout.stacks ?? []).contains { $0.members.contains(card.layoutKey) } }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(layout) { storage?.set(data, forKey: Self.storageKey) }
    }
}

struct TileArrangementControls: View {
    @ObservedObject var editor: TileEditor
    let cards: [AccountCard?]
    @State private var choosing = false
    @State private var selected: Set<String> = []

    var body: some View {
        let defaults = editor.editDefaults ?? cards.map { $0?.layoutKey }
        let eligible = editor.availableToGroup(cards.compactMap { $0 })
        HStack(spacing: 8) {
            TileColumnPicker(count: editor.pendingColumns?.rawValue ?? editor.layout.columnCount(default: defaults)) {
                editor.setColumns($0, slideDuration: $1)
            }
            ViewThatFits(in: .horizontal) {
                actions(eligible, defaults: defaults, compact: false)
                actions(eligible, defaults: defaults, compact: true)
            }
            Spacer(minLength: 8)
            Button { editor.finish() } label: {
                Label(tr("Готово"), systemImage: "checkmark")
            }
            .buttonStyle(PulseActionStyle(emphasis: .primary))
            .fixedSize()
        }
        .controlSize(.small)
    }

    private func actions(_ eligible: [AccountCard], defaults: [String?], compact: Bool) -> some View {
        Group {
            if compact {
                actionButtons(eligible, defaults: defaults).labelStyle(.iconOnly)
            } else {
                actionButtons(eligible, defaults: defaults)
            }
        }
        .fixedSize()
    }

    private func actionButtons(_ eligible: [AccountCard], defaults: [String?]) -> some View {
        HStack(spacing: 8) {
            createStackButton(eligible, defaults: defaults)
            Button { editor.restoreOrder() } label: {
                Label(tr("Сбросить порядок плиток"), systemImage: "arrow.counterclockwise")
            }
            .disabled(editor.layout.order == nil)
            .help(tr("Сбросить порядок плиток"))
        }
        .buttonStyle(PulseActionStyle())
    }

    private func createStackButton(_ eligible: [AccountCard], defaults: [String?]) -> some View {
        Button { selected = []; choosing = true } label: {
            Label(tr("Создать стопку"), systemImage: "square.stack")
        }
        .disabled(eligible.count < 2)
        .help(tr("Создать стопку"))
        .popover(isPresented: $choosing) {
            VStack(alignment: .leading, spacing: 6) {
                Text(tr("Плитки в стопке")).font(.callout.weight(.semibold))
                if eligible.count > 5 {
                    ScrollView { stackChoices(eligible) }
                        .frame(height: 112)
                } else {
                    stackChoices(eligible)
                }
                HStack(spacing: 6) {
                    Spacer(minLength: 0)
                    Button(tr("Отменить"), role: .cancel) { choosing = false }
                        .buttonStyle(PulseActionStyle())
                        .keyboardShortcut(.cancelAction)
                    Button(tr("Объединить")) {
                        editor.createStack(selected, defaults: defaults)
                        choosing = false
                    }
                    .buttonStyle(PulseActionStyle(emphasis: .primary))
                    .keyboardShortcut(.defaultAction)
                    .disabled(selected.count < 2)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(8)
            .frame(width: 182)
        }
    }

    private func stackChoices(_ eligible: [AccountCard]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(eligible) { card in
                let title = [card.title, card.subtitle.map(tr)].compactMap { $0 }.joined(separator: " ")
                Toggle(title, isOn: Binding(get: { selected.contains(card.layoutKey) }, set: { checked in
                    if checked { selected.insert(card.layoutKey) }
                    else { selected.remove(card.layoutKey) }
                }))
                .lineLimit(1)
                .frame(minHeight: 20)
                .help(title)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .font(.callout)
        .toggleStyle(.checkbox)
    }
}

private struct TileColumnPicker: View {
    let count: Int
    let select: (TileColumns, Double) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private var slideDuration: Double { reduceMotion ? 0.17 : 0.26 }
    private let segmentWidth: CGFloat = 27
    private let segmentHeight = PulseUI.controlHeight - 4
    private let options: [TileColumns] = [.one, .two, .three]

    var body: some View {
        HStack(spacing: 8) {
            Text(tr("Столбцы"))
                .font(.callout)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            ZStack(alignment: .leading) {
                PulseControlSurface(emphasis: .selected)
                    .frame(width: segmentWidth, height: segmentHeight)
                    .offset(x: CGFloat(count - 1) * segmentWidth)
                    .animation(.easeInOut(duration: slideDuration), value: count)
                    .accessibilityHidden(true)
                    .allowsHitTesting(false)
                HStack(spacing: 0) {
                    ForEach(options, id: \.self) { columns in
                        let selected = count == columns.rawValue
                        Button { select(columns, slideDuration) } label: {
                            Text(String(columns.rawValue))
                                .font(.callout.weight(selected ? .semibold : .medium))
                                .monospacedDigit()
                                .foregroundStyle(selected ? .primary : .secondary)
                                .frame(width: segmentWidth, height: segmentHeight)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
            }
            .padding(2)
            .background(.primary.opacity(0.07), in: PulseUI.rounded)
            .accessibilityElement(children: .contain)
            .accessibilityLabel(tr("Столбцы"))
            .help(tr("Количество столбцов"))
        }
        .fixedSize()
    }
}

struct TileMotionPicker: View {
    @AppStorage(TileMotion.preferenceKey) private var motion = TileMotion.system

    var body: some View {
        Picker(tr("Покачивание плиток"), selection: $motion) {
            Text(tr("Как в macOS")).tag(TileMotion.system)
            Text(tr("Включить")).tag(TileMotion.always)
            Text(tr("Выключить")).tag(TileMotion.never)
        }
    }
}

struct TileStackControls: View {
    let index, count: Int
    let editing: Bool
    let advance: (Int) -> Void
    let ungroup: () -> Void

    var body: some View {
        if editing {
            Button(tr("Разобрать стопку"), action: ungroup)
                .buttonStyle(.borderless).font(.system(size: 9.5))
        } else {
            HStack(spacing: 3) {
                arrow("chevron.left", label: tr("Предыдущий аккаунт"), step: -1)
                Text("\(index + 1)/\(count)").monospacedDigit().font(.system(size: 9.5))
                arrow("chevron.right", label: tr("Следующий аккаунт"), step: 1)
            }
            .foregroundStyle(.secondary)
        }
    }

    private func arrow(_ name: String, label: String, step: Int) -> some View {
        Button { advance(step) } label: {
            Image(systemName: name).font(.system(size: 9, weight: .semibold))
                .frame(width: 16, height: 16).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityLabel(label).help(label)
    }
}

private struct TileAngleKey: EnvironmentKey {
    static let defaultValue = 0.0
}

private extension EnvironmentValues {
    var tileAngle: Double {
        get { self[TileAngleKey.self] }
        set { self[TileAngleKey.self] = newValue }
    }
}

struct TileGrid<Tile: View>: View {
    @ObservedObject var editor: TileEditor
    @AppStorage(TileMotion.preferenceKey) private var motion = TileMotion.system
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let cards: [AccountCard?]
    let height: CGFloat
    @ViewBuilder let tile: (AccountCard, TileIcon, Binding<TileIcon>?, TileStackControls?) -> Tile
    @State private var dropTarget: Int?

    var body: some View {
        let defaults = editor.editDefaults ?? cards.map { $0?.layoutKey }
        let byKey = Dictionary(cards.compactMap { $0 }.map { ($0.layoutKey, $0) },
                               uniquingKeysWith: { first, _ in first })
        let columns = editor.layout.columnCount(default: defaults)
        let slots = editor.layout.visibleSlots(default: defaults)
        let padded = editor.isEditing ? slots + Array(repeating: nil, count: (columns - slots.count % columns) % columns) : slots
        if editor.isEditing && motion.isEnabled(reduceMotion: reduceMotion) {
            // Update all tile transforms in one frame instead of scheduling each card.
            TimelineView(.periodic(from: .now, by: 1.0 / 12)) { tick in
                let angle = sin(tick.date.timeIntervalSinceReferenceDate * 10) * 0.60
                viewport(padded, byKey: byKey, defaults: defaults, columns: columns)
                    .environment(\.tileAngle, angle)
            }
        } else {
            viewport(padded, byKey: byKey, defaults: defaults, columns: columns)
        }
    }

    @ViewBuilder private func viewport(_ padded: [String?], byKey: [String: AccountCard],
                                      defaults: [String?], columns: Int) -> some View {
        if padded.count > 3 * columns {
            ScrollView { grid(padded, byKey: byKey, defaults: defaults, columns: columns) }
                .frame(height: 3 * height + 16)
        } else {
            grid(padded, byKey: byKey, defaults: defaults, columns: columns)
        }
    }

    private func grid(_ slots: [String?], byKey: [String: AccountCard], defaults: [String?], columns: Int) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: columns), spacing: 8) {
            ForEach(slots.enumerated().map { Slot(index: $0.offset, key: $0.element) }) { slot in
                let index = slot.index
                if editor.isEditing {
                    editableSlot(slots[index], index: index, byKey: byKey, defaults: defaults)
                } else if let key = slots[index] {
                    cardView(key, byKey: byKey, defaults: defaults)
                        .id(key)
                        .onLongPressGesture(minimumDuration: 0.5) { editor.begin(defaults) }
                } else {
                    Color.clear.frame(height: height).accessibilityHidden(true)
                }
            }
        }
        .id(editor.isEditing)
    }

    private struct Slot: Identifiable {
        let index: Int
        let key: String?
        var id: String { key ?? "empty:\(index)" }
    }

    @ViewBuilder private func cardView(_ key: String, byKey: [String: AccountCard], defaults: [String?]) -> some View {
        let stack = editor.layout.stack(for: key)
        let members = (stack?.members ?? [key]).compactMap { byKey[$0] }
        let selected = members.firstIndex { $0.layoutKey == stack?.selected } ?? 0
        if !members.isEmpty {
            let card = members[selected]
            let controls = stack.flatMap { _ in
                if !editor.isEditing && members.count < 2 { return nil as TileStackControls? }
                return TileStackControls(index: selected, count: members.count, editing: editor.isEditing, advance: { step in
                    let next = members[(selected + step + members.count) % members.count]
                    editor.select(next.layoutKey, in: key)
                }, ungroup: { editor.ungroup(key, defaults: defaults) })
            }
            tile(card, editor.icon(for: card.layoutKey),
                 editor.isEditing ? editor.iconBinding(for: card.layoutKey) : nil, controls)
                .id(card.layoutKey)
        }
    }

    private func editableSlot(_ key: String?, index: Int, byKey: [String: AccountCard], defaults: [String?]) -> some View {
        Group {
            if let key {
                cardView(key, byKey: byKey, defaults: defaults)
                    .id(key)
                    .modifier(TileWiggle(reversed: index.isMultiple(of: 2)))
                    .frame(height: height)
                    .contentShape(Rectangle())
                    .draggable(TileDrag(key: key, session: editor.session))
            } else {
                PulseUI.rounded
                    .strokeBorder(.secondary.opacity(0.55), style: StrokeStyle(dash: [4, 4]))
                    .frame(height: height)
                    .accessibilityHidden(true)
            }
        }
        .overlay {
            if dropTarget == index {
                PulseUI.rounded.strokeBorder(Color.accentColor, lineWidth: 2)
                    .allowsHitTesting(false)
            }
        }
        .contentShape(Rectangle())
        .dropDestination(for: TileDrag.self) { items, _ in
            guard items.count == 1, let item = items.first,
                  editor.move(item.key, session: item.session, to: index, defaults: defaults) else { return false }
            dropTarget = nil
            return true
        } isTargeted: { targeted in
            if targeted { dropTarget = index }
            else if dropTarget == index { dropTarget = nil }
        }
    }
}

private struct TileDrag: Codable, Transferable {
    let key: String
    let session: UUID

    static var transferRepresentation: some TransferRepresentation {
        CodableRepresentation(contentType: UTType(exportedAs: "com.github.artemhobotun.ai-pulse.tile"))
            .visibility(.ownProcess)
    }
}

private struct TileWiggle: ViewModifier {
    let reversed: Bool
    @Environment(\.tileAngle) private var angle

    func body(content: Content) -> some View {
        content
            .environment(\.pulseLiveGlass, false)
            .rotationEffect(.degrees(reversed ? -angle : angle))
    }
}

extension TileIcon.Tint {
    var color: Color {
        switch self {
        case .orange: return .orange
        case .green: return .green
        case .cyan: return .cyan
        case .blue: return .blue
        case .indigo: return .indigo
        case .purple: return .purple
        case .pink: return .pink
        case .gray: return .gray
        }
    }

    var title: String {
        switch self {
        case .orange: return "Оранжевый"
        case .green: return "Зелёный"
        case .cyan: return "Бирюзовый"
        case .blue: return "Синий"
        case .indigo: return "Индиго"
        case .purple: return "Фиолетовый"
        case .pink: return "Розовый"
        case .gray: return "Серый"
        }
    }
}

private extension TileIcon.Symbol {
    var title: String {
        switch self {
        case .sparkle: return "Искра"
        case .terminal: return "Терминал"
        case .code: return "Код"
        case .bolt: return "Молния"
        case .star: return "Звезда"
        case .leaf: return "Лист"
        case .globe: return "Глобус"
        case .wave: return "Пульс"
        }
    }
}

private struct TileIconPicker: View {
    let provider: String
    let profile: String
    @Binding var icon: TileIcon
    @State private var importError = false
    @State private var showsOtherSymbols = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(tr("Значок сервиса")).font(.caption.weight(.semibold))
            HStack(spacing: 4) {
                serviceOption(nil)
                ForEach(TileIcon.Tint.allCases, id: \.self) { tint in
                    serviceOption(tint)
                }
            }
            DisclosureGroup(tr("Другие символы"), isExpanded: $showsOtherSymbols) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 4) {
                        ForEach(TileIcon.Symbol.allCases, id: \.self) { symbol in
                            option(tr(symbol.title), selected: icon.symbol == symbol) {
                                icon = TileIcon(symbol: symbol, tint: icon.tint)
                            } label: {
                                Image(systemName: symbol.systemName).font(PulseUI.utilityFont)
                            }
                        }
                    }
                    if icon.symbol != nil {
                        Text(tr("Цвет символа")).font(.caption.weight(.semibold))
                        HStack(spacing: 4) {
                            ForEach(TileIcon.Tint.allCases, id: \.self) { tint in
                                option(tr(tint.title), selected: icon.tint == tint) {
                                    icon.tint = tint
                                } label: {
                                    Circle().fill(tint.color).frame(width: 14, height: 14)
                                }
                            }
                        }
                    }
                    Button(tr("Выбрать файл…"), action: chooseImage).buttonStyle(PulseActionStyle())
                    if importError {
                        Text(tr("Выберите изображение размером до 20 МБ."))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding(.top, 6)
            }
            .font(.caption)
        }
        .padding(8)
    }

    private func serviceOption(_ tint: TileIcon.Tint?) -> some View {
        let preset = TileIcon(tint: tint)
        return option(tr(tint?.title ?? "Значок по умолчанию"), selected: icon == preset) {
            icon = preset
        } label: {
            TileBadge(provider: provider, profile: profile, icon: preset)
        }
    }

    private func chooseImage() {
        let panel = NSOpenPanel()
        panel.title = tr("Значок плитки")
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        importError = false
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            if let png = TileArtwork.importImage(at: url) {
                icon = TileIcon(imagePNG: png)
            } else {
                importError = true
            }
        }
    }

    private func option<Label: View>(_ title: String, selected: Bool, action: @escaping () -> Void,
                                     @ViewBuilder label: () -> Label) -> some View {
        Button(action: action) {
            label()
                .frame(width: PulseUI.controlHeight, height: PulseUI.controlHeight)
                .background { PulseControlSurface(emphasis: selected ? .selected : .secondary) }
                .contentShape(PulseUI.rounded)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .help(title)
    }
}

struct TileIconButton: View {
    let title: String
    let provider: String
    let profile: String
    let icon: TileIcon
    let editor: Binding<TileIcon>?
    @State private var showsPicker = false

    var body: some View {
        let badge = TileBadge(provider: provider, profile: profile, icon: icon)
        if let editor {
            Button { showsPicker.toggle() } label: {
                badge.overlay {
                    PulseUI.rounded
                        .strokeBorder(.secondary.opacity(0.6), style: StrokeStyle(dash: [2, 2]))
                }
            }
            .buttonStyle(.plain)
            .help(tr("Изменить значок"))
            .accessibilityLabel(tr("Изменить значок ") + title)
            .popover(isPresented: $showsPicker, arrowEdge: .bottom) {
                TileIconPicker(provider: provider, profile: profile, icon: editor)
            }
        } else {
            badge
        }
    }
}
