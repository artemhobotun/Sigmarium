import SwiftUI
import Observation

@Observable
final class PulseLocalization {
    static let shared = PulseLocalization()
    private static let key = "aiPulse.language"

    var language: PulseLanguage {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: Self.key) }
    }

    private init() {
        language = PulseLanguage(rawValue: UserDefaults.standard.string(forKey: Self.key) ?? "") ?? .en
    }
}

enum PulseLanguage: String, CaseIterable {
    case en, ru

    var title: String { self == .en ? "English" : "Русский" }
    var locale: Locale { Locale(identifier: self == .en ? "en_US" : "ru_RU") }
    static var current: Self { PulseLocalization.shared.language }
}

func tr(_ russian: String) -> String {
    guard PulseLanguage.current == .en else {
        return russian.components(separatedBy: " · ").map { part in
            if part == "Personal" { return "Личный" }
            if part == "Business" { return "Бизнес" }
            return part
        }.joined(separator: " · ")
    }
    if let translated = english[russian] { return translated }
    if russian.contains("\n") { return russian.components(separatedBy: "\n").map(tr).joined(separator: "\n") }
    if let delimiter = russian.range(of: ": ", options: .backwards),
       let translated = english[String(russian[delimiter.upperBound...])] {
        return String(russian[..<delimiter.lowerBound]) + " · " + translated
    }
    let parts = russian.components(separatedBy: " · ")
    if parts.count > 1 { return parts.map { english[$0] ?? $0 }.joined(separator: " · ") }
    for (source, target) in translatedPrefixes where russian.hasPrefix(source) {
        return target + russian.dropFirst(source.count)
    }
    return russian
}

func pulseClock(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.locale = PulseLanguage.current.locale
    formatter.timeZone = .autoupdatingCurrent
    formatter.dateFormat = "HH:mm"
    return formatter.string(from: date)
}

private let translatedPrefixes = [
    ("Почта: ", "Email: "), ("Тариф: ", "Plan: "), ("Последний замер: ", "Last measured: "),
    ("Данные на ", "Data from "), ("Не удалось открыть окно ", "Could not open "),
]

private let english = [
    "Упорядочить": "Arrange", "Готово": "Done", "Столбцы": "Columns",
    "Количество столбцов": "Number of columns", "Сбросить порядок плиток": "Reset order",
    "Покачивание плиток": "Tile motion", "Как в macOS": "Follow macOS", "Включить": "On", "Выключить": "Off",
    "Создать стопку": "Create stack", "Плитки в стопке": "Tiles in the stack",
    "Объединить": "Group tiles", "Разобрать стопку": "Ungroup", "Отменить": "Cancel",
    "Предыдущий аккаунт": "Previous account", "Следующий аккаунт": "Next account",
    "Сессия": "Session", "Неделя": "Week", "30 дней": "30 days", "5 ч": "5 h", "Окно": "Window",
    "Сброс через": "Resets in", "Время сброса": "Reset time", "Оценка": "Estimate", "по расходу": "from usage", "неизвестно": "unknown", "ожидается": "pending",
    "Личный": "Personal", "Личная": "Personal", "Бизнес": "Business", "модель": "model",
    "Нет данных": "No data", "Нет данных за 30 дней": "No data for the last 30 days",
    "Квота ещё не подключена": "Quota source not connected", "Устаревшие данные": "Stale data", "Неполные данные": "Partial data",
    "Обновите доступ в CodexBar": "Refresh access in CodexBar",
    "Проверьте вход в Codex CLI": "Check your Codex CLI login", "Проверьте вход в рабочую область": "Check workspace sign-in",
    "Рабочая область не подключена": "Workspace not connected", "Не найден Codex CLI": "Codex CLI not found",
    "Лимит области недоступен": "Workspace quota unavailable", "Замер квоты недоступен": "Quota unavailable",
    "Квота Antigravity недоступна": "Antigravity quota unavailable", "Почта недоступна": "Email unavailable",
    "аккаунт: основной (почта недоступна)": "Main account (email unavailable)", "Тариф недоступен": "Plan unavailable",
    "Открывается в приложении": "Can open in the desktop app", "Открыть окно": "Open window",
    "Эта подписка сейчас открыта в окне приложения": "This subscription is open in a desktop app window",
    "Лимиты Anthropic и других моделей": "Anthropic and other model limits",
    "Anthropic и другие модели": "Anthropic and other models", "Состояние лимитов": "Quota status",
    "Данные лимитов актуальны": "Quota data is current", "Ожидаю первый замер лимитов": "Waiting for quota data",
    "Загрузка квот…": "Loading quotas…", "обновляю…": "Refreshing…", "Обновлено ": "Updated ",
    "ожидание данных": "Waiting for data", "Обновить квоты": "Refresh quotas",
    "Установите CodexBar": "Install CodexBar", "Включите сервисы в CodexBar": "Enable providers in CodexBar",
    "Настройки CodexBar недоступны": "CodexBar settings unavailable", "Проверьте настройки областей Codex": "Check Codex workspace settings",
    "Не удалось обновить квоты": "Could not refresh quotas", "Несовместимая версия данных": "Incompatible data version",
    "Данные недоступны": "Data unavailable", "Стоимость по API": "API costs",
    "Стоимость по проектам": "Costs by project", "Обновить стоимость": "Refresh costs", "Загрузка стоимости…": "Loading costs…",
    "Аккаунт": "Account", "Сегодня": "Today", "7 дней": "7 days", "Проект": "Project", "Итого": "Total",
    "оценка": "est.", "Неполные": "Partial", "Оценка по API-ценам. «≥» — часть расхода не оценена. Облачные задачи не учитываются.": "Estimated at API rates. ≥ indicates unpriced usage. Cloud tasks are excluded.",
    "Sigmarium — расходы по проектам (30 дней)": "Sigmarium — costs by project (30 days)",
    "Настройки": "Settings", "Оформление": "Appearance", "Системная": "System", "Светлая": "Light", "Тёмная": "Dark", "Своя": "Custom",
    "Оттенок фона": "Background tint", "Стекло карточек": "Glass cards",
    "Выбрать оттенок фона": "Choose a background tint",
    "Проверить обновления…": "Check for Updates…", "Выйти из Sigmarium": "Quit Sigmarium",
    "Установлена последняя версия.": "You’re up to date.",
    "Не удалось проверить обновления. Попробуйте ещё раз.": "Could not check for updates. Try again.",
    "Не удалось найти установщик Sigmarium.": "The Sigmarium updater could not be found.",
    "Не удалось собрать обновление. Текущая версия сохранена.": "Could not build the update. The current version was kept.",
    "Не удалось подготовить обновление. Текущая версия сохранена.": "Could not prepare the update. The current version was kept.",
    "Не удалось завершить обновление. Запущена установленная версия.": "Could not finish the update. The installed version was reopened.",
    "Скачиваю и собираю обновление…": "Downloading and building the update…", "Обновить и перезапустить": "Update and Restart",
    "Изменить значок": "Change icon", "Значок плитки": "Tile icon", "Другие символы": "Other symbols",
    "Значок сервиса": "Service icon", "Выбрать изображение…": "Choose image…",
    "Сбросить": "Reset", "Цвет": "Color", "По умолчанию": "Default", "Готово.": "Done.",
    "Оранжевый": "Orange", "Зелёный": "Green", "Бирюзовый": "Cyan", "Синий": "Blue",
    "Индиго": "Indigo", "Фиолетовый": "Purple", "Розовый": "Pink", "Серый": "Gray",
    "Искра": "Sparkle", "Терминал": "Terminal", "Код": "Code", "Молния": "Bolt", "Звезда": "Star",
    "Лист": "Leaf", "Глобус": "Globe", "Пульс": "Pulse", "Цвет символа": "Symbol color",
    "Выбрать файл…": "Choose File…", "Выберите изображение размером до 20 МБ.": "Choose an image up to 20 MB.",
    "Значок по умолчанию": "Default icon", "Изменить значок ": "Change icon for ",
    "обновите доступ в CodexBar": "refresh access in CodexBar", "лимиты недоступны": "quota unavailable",
    "Не найден Claude Code CLI": "Claude Code CLI not found",
    "Нужен Antigravity CLI (agy)": "Antigravity CLI (agy) needed",
    "не найден Claude Code CLI, запустите bin/check": "Claude Code CLI not found, run bin/check",
    "нужен Antigravity CLI (agy) 1.5.22+, запустите bin/check": "Antigravity CLI (agy) 1.5.22+ needed, run bin/check",
    "данные устарели": "stale data", "часть лимитов требует обновления": "some quotas need a refresh",
    "Не удалось прочитать данные": "Could not read data",
    "Как считается стоимость": "About API costs", "Назад": "Back",
]

enum PulseTheme: String, CaseIterable {
    case system, light, dark, custom
    static let key = "aiPulse.theme"

    var title: String {
        switch self {
        case .system: return tr("Системная")
        case .light: return tr("Светлая")
        case .dark: return tr("Тёмная")
        case .custom: return tr("Своя")
        }
    }

    var symbol: String {
        switch self {
        case .system: return "display"
        case .light: return "sun.max"
        case .dark: return "moon"
        case .custom: return "paintpalette"
        }
    }

    var scheme: ColorScheme? {
        switch self {
        case .light: return .light
        case .dark: return .dark
        default: return nil
        }
    }
}

enum PulseGlassLevel {
    static let key = "aiPulse.glassLevel"

    static var initial: Double {
        (UserDefaults.standard.object(forKey: "aiPulse.glass") as? Bool) == false ? 0 : 55
    }
}

struct PulseAppearancePicker: View {
    @AppStorage(PulseTheme.key) private var theme = PulseTheme.system
    @AppStorage("aiPulse.tint") private var tint = "#53699A"
    @AppStorage(PulseGlassLevel.key) private var glass = PulseGlassLevel.initial
    private let tints = ["#616975", "#53699A", "#347B78", "#657C46", "#866B9B", "#9A6954"]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 4), GridItem(.flexible())], spacing: 3) {
                ForEach(PulseTheme.allCases, id: \.self) { choice in
                    PulseSettingsRow(title: choice.title, icon: choice.symbol,
                                     selected: theme == choice) {
                        theme = choice
                    }
                }
            }
            if theme == .custom {
                Divider()
                VStack(alignment: .leading, spacing: 6) {
                    Text(tr("Оттенок фона"))
                    HStack(spacing: 6) {
                        ForEach(tints, id: \.self) { value in
                            Button { tint = value } label: {
                                Circle().fill(Color(pulseTint: value)).frame(width: 20, height: 20)
                                    .overlay {
                                        if tint.uppercased() == value {
                                            Image(systemName: "checkmark").font(.system(size: 9, weight: .bold)).foregroundStyle(.white)
                                        }
                                    }
                            }
                            .buttonStyle(.plain).accessibilityLabel(value)
                            .accessibilityAddTraits(tint.uppercased() == value ? .isSelected : [])
                        }
                        PulseTintPicker(label: tr("Выбрать оттенок фона"), tint: $tint)
                            .frame(width: 20, height: 20)
                    }
                }
                .font(.caption).foregroundStyle(.secondary)
            }
            Divider()
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 4) {
                    Text(tr("Стекло карточек"))
                    Spacer()
                    Text("\(Int(glass))%").monospacedDigit()
                }
                .font(.caption).foregroundStyle(.secondary)
                .accessibilityHidden(true)
                PulseGlassSlider(label: tr("Стекло карточек"), value: $glass)
                    .frame(maxWidth: .infinity)
            }
        }
    }
}

private struct PulseGlassSlider: NSViewRepresentable {
    let label: String
    @Binding var value: Double
    @Environment(\.pulsePalette) private var palette

    func makeCoordinator() -> Coordinator { Coordinator(value: $value) }

    func makeNSView(context: Context) -> NSSlider {
        let slider = NSSlider(value: value, minValue: 0, maxValue: 100,
                              target: context.coordinator, action: #selector(Coordinator.updateValue(_:)))
        slider.isContinuous = true
        slider.controlSize = .small
        return slider
    }

    func updateNSView(_ slider: NSSlider, context: Context) {
        let dark = palette.scheme == .dark
        let neutral = NSColor(srgbRed: dark ? 0.68 : 0.37, green: dark ? 0.68 : 0.37,
                              blue: dark ? 0.68 : 0.37, alpha: 1)
        let fill = palette.tint.flatMap {
            neutral.blended(withFraction: 0.52, of: NSColor($0))
        } ?? neutral
        slider.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        slider.trackFillColor = fill
        if slider.doubleValue.rounded() != value { slider.doubleValue = value }
        slider.setAccessibilityLabel(label)
    }

    final class Coordinator: NSObject {
        @Binding var value: Double

        init(value: Binding<Double>) { _value = value }

        @objc func updateValue(_ slider: NSSlider) {
            value = slider.doubleValue.rounded()
        }
    }
}

private final class PulseTintWell: NSColorWell {
    override var alignmentRectInsets: NSEdgeInsets { NSEdgeInsets() }
    override var intrinsicContentSize: NSSize { NSSize(width: 20, height: 20) }

    override func draw(_ dirtyRect: NSRect) {
        let rim = NSBezierPath(ovalIn: bounds.insetBy(dx: 1, dy: 1))
        NSGradient(colors: [.systemPink, .systemOrange, .systemYellow, .systemGreen,
                            .systemCyan, .systemBlue, .systemPurple])?.draw(in: rim, angle: 0)
        NSColor.labelColor.withAlphaComponent(0.18).setStroke()
        rim.lineWidth = 1
        rim.stroke()
    }
}

private struct PulseTintPicker: NSViewRepresentable {
    let label: String
    @Binding var tint: String

    func makeCoordinator() -> Coordinator { Coordinator(tint: $tint) }

    func makeNSView(context: Context) -> PulseTintWell {
        let well = PulseTintWell(frame: .zero)
        well.colorWellStyle = .minimal
        well.controlSize = .small
        well.supportsAlpha = false
        well.target = context.coordinator
        well.action = #selector(Coordinator.selectColor(_:))
        return well
    }

    func updateNSView(_ well: PulseTintWell, context: Context) {
        let color = NSColor(Color(pulseTint: tint))
        if well.color != color { well.color = color }
        well.toolTip = label
        well.setAccessibilityLabel(label)
    }

    final class Coordinator: NSObject {
        @Binding var tint: String

        init(tint: Binding<String>) { _tint = tint }

        @objc func selectColor(_ sender: NSColorWell) {
            tint = Color(nsColor: sender.color).pulseHex
        }
    }
}

extension Color {
    init(pulseTint: String) {
        let value = UInt32(pulseTint.dropFirst(), radix: 16) ?? 0x53699A
        self.init(red: Double(value >> 16 & 255) / 255, green: Double(value >> 8 & 255) / 255, blue: Double(value & 255) / 255)
    }

    var pulseHex: String {
        guard let color = NSColor(self).usingColorSpace(.sRGB) else { return "#53699A" }
        let rgb = [color.redComponent, color.greenComponent, color.blueComponent].map {
            Int((min(max($0, 0), 1) * 255).rounded())
        }
        return String(format: "#%02X%02X%02X", rgb[0], rgb[1], rgb[2])
    }
}

struct PulsePalette {
    let panel, tile: Color
    let tint: Color?
    let scheme: ColorScheme
    let glass: Double

    init(scheme: ColorScheme, tint: Color? = nil, glass: Double = 0) {
        self.scheme = scheme
        self.tint = tint
        self.glass = min(max(glass / 100, 0), 1)
        let dark = scheme == .dark
        panel = dark ? Color(white: 0.105) : Color(red: 0.943, green: 0.955, blue: 0.974)
        tile = dark ? Color(white: 0.155) : .white
    }

    func panelFill(_ shape: some Shape) -> some View {
        shape.fill(panel).overlay {
            if let tint {
                shape.fill(tint.opacity(scheme == .dark ? 0.30 : 0.24))
            }
        }
    }
}

private struct PulsePaletteKey: EnvironmentKey {
    static let defaultValue = PulsePalette(scheme: .light)
}

private struct PulseLiveGlassKey: EnvironmentKey {
    static let defaultValue = true
}

extension EnvironmentValues {
    var pulsePalette: PulsePalette {
        get { self[PulsePaletteKey.self] }
        set { self[PulsePaletteKey.self] = newValue }
    }

    var pulseLiveGlass: Bool {
        get { self[PulseLiveGlassKey.self] }
        set { self[PulseLiveGlassKey.self] = newValue }
    }
}

struct PulsePanelSurface: ViewModifier {
    var arrowX: CGFloat? = nil
    @AppStorage(PulseTheme.key) private var theme = PulseTheme.system
    @AppStorage("aiPulse.tint") private var tint = "#53699A"
    @AppStorage(PulseGlassLevel.key) private var glass = PulseGlassLevel.initial
    @Environment(\.colorScheme) private var system

    func body(content: Content) -> some View {
        let palette = PulsePalette(scheme: theme.scheme ?? system,
                                   tint: theme == .custom ? Color(pulseTint: tint) : nil, glass: glass)
        let outline = PulsePanelOutline(arrowX: arrowX)
        content
            .padding(.top, arrowX == nil ? 0 : PulsePanelOutline.arrowHeight)
            .background { palette.panelFill(outline) }
            .clipShape(outline)
            .overlay { outline.strokeBorder(.primary.opacity(0.16)).allowsHitTesting(false) }
            .environment(\.pulsePalette, palette)
            .environment(\.colorScheme, palette.scheme)
    }
}

enum PulseUI {
    static let radius: CGFloat = 12
    static let controlHeight: CGFloat = 26
    static let utilitySize: CGFloat = 22
    static let utilityFont = Font.system(size: 12, weight: .medium)
    static let rounded = RoundedRectangle(cornerRadius: radius, style: .continuous)
}

enum PulseControlEmphasis {
    case secondary, selected, primary
}

struct PulseControlSurface: View {
    let emphasis: PulseControlEmphasis
    @Environment(\.pulsePalette) private var palette

    var body: some View {
        let shape = PulseUI.rounded
        if emphasis == .secondary {
            shape.fill(.primary.opacity(0.07))
        } else {
            let strong = emphasis == .primary
            let dark = palette.scheme == .dark
            let highlight = LinearGradient(
                colors: [.white.opacity(dark ? 0.16 : 0.62),
                         .primary.opacity(strong ? 0.14 : 0.06)],
                startPoint: .top, endPoint: .bottom
            )
            shape.fill(palette.panel)
                .overlay {
                    if let tint = palette.tint {
                        shape.fill(tint.opacity(dark ? 0.32 : 0.24))
                    }
                }
                .overlay { shape.fill(highlight) }
                .overlay { shape.strokeBorder(.primary.opacity(strong ? 0.26 : 0.16)) }
        }
    }
}

struct PulseActionStyle: ButtonStyle {
    var emphasis = PulseControlEmphasis.secondary
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout.weight(emphasis == .primary ? .semibold : .medium))
            .foregroundStyle(.primary)
            .imageScale(.small)
            .padding(.horizontal, 8)
            .frame(minWidth: PulseUI.controlHeight, minHeight: PulseUI.controlHeight)
            .background { PulseControlSurface(emphasis: emphasis).allowsHitTesting(false) }
            .contentShape(PulseUI.rounded)
            .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.42)
    }
}

struct PulseUtilityStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(PulseUI.utilityFont)
            .frame(width: PulseUI.utilitySize, height: PulseUI.utilitySize)
            .background(.primary.opacity(configuration.isPressed ? 0.10 : 0), in: PulseUI.rounded)
            .contentShape(PulseUI.rounded)
            .opacity(isEnabled ? 1 : 0.55)
    }
}

struct PulsePanelOutline: InsettableShape {
    static let arrowHeight: CGFloat = 11
    let arrowX: CGFloat?
    private var insetAmount: CGFloat = 0

    init(arrowX: CGFloat?) { self.arrowX = arrowX }

    func path(in rect: CGRect) -> Path {
        let bounds = rect.insetBy(dx: insetAmount, dy: insetAmount)
        let radius = PulseUI.radius
        let top = bounds.minY + (arrowX == nil ? 0 : Self.arrowHeight)
        let body = CGRect(x: bounds.minX, y: top, width: bounds.width, height: bounds.maxY - top)
        let rounded = PulseUI.rounded.path(in: body)
        guard let arrowX else { return rounded }
        let margin = radius + 15
        let center = min(max(arrowX, bounds.minX + margin), bounds.maxX - margin)
        var arrow = Path()
        arrow.move(to: CGPoint(x: center - 15, y: top + 2))
        arrow.addQuadCurve(to: CGPoint(x: center - 8, y: top - 3), control: CGPoint(x: center - 12, y: top))
        arrow.addLine(to: CGPoint(x: center - 3, y: bounds.minY + 2))
        arrow.addQuadCurve(to: CGPoint(x: center + 3, y: bounds.minY + 2), control: CGPoint(x: center, y: bounds.minY - 1))
        arrow.addLine(to: CGPoint(x: center + 8, y: top - 3))
        arrow.addQuadCurve(to: CGPoint(x: center + 15, y: top + 2), control: CGPoint(x: center + 12, y: top))
        arrow.closeSubpath()
        return rounded.union(arrow)
    }

    func inset(by amount: CGFloat) -> Self {
        var shape = self
        shape.insetAmount += amount
        return shape
    }
}

struct PulseCardSurface: ViewModifier {
    var highlighted = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.pulsePalette) private var palette
    @Environment(\.pulseLiveGlass) private var liveGlass

    func body(content: Content) -> some View {
        let shape = PulseUI.rounded
        let intensity = reduceTransparency ? 0 : palette.glass
        content.background {
            ZStack {
                shape.fill(palette.tile)
                    .overlay {
                        if let tint = palette.tint {
                            shape.fill(tint.opacity(palette.scheme == .dark ? 0.20 : 0.23))
                        }
                    }
                    .opacity(1 - intensity * 0.84)
                if intensity > 0 {
                    glass(shape)
                        .opacity(intensity)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .overlay {
            shape.strokeBorder(.primary.opacity(highlighted ? 0.30 : 0.09 + intensity * 0.04))
                .allowsHitTesting(false)
        }
    }

    @ViewBuilder private func glass(_ shape: RoundedRectangle) -> some View {
        let highlight = LinearGradient(colors: [.white.opacity(palette.scheme == .dark ? 0.18 : 0.65), .clear],
                                       startPoint: .topLeading, endPoint: .bottomTrailing)
        // Live backdrop layers lag behind moving or resizing views.
        if !liveGlass || ProcessInfo.processInfo.environment["AI_PULSE_PREVIEW"] != nil {
            palette.panelFill(shape)
                .overlay {
                    if palette.tint != nil, palette.scheme == .dark {
                        shape.fill(.white.opacity(0.15))
                    }
                }
                .overlay { shape.fill(highlight) }
        } else {
            #if compiler(>=6.2)
            if #available(macOS 26.0, *) {
                shape.fill(highlight)
                    .glassEffect(.regular.tint(palette.tint?.opacity(0.15)), in: shape)
            } else {
                shape.fill(.regularMaterial).overlay { shape.fill(highlight) }
            }
            #else
            shape.fill(.regularMaterial).overlay { shape.fill(highlight) }
            #endif
        }
    }
}

struct PulseSettingsRow: View {
    let title: String
    var icon: String? = nil
    var trailing: String? = nil
    var selected = false
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                if let icon {
                    Image(systemName: icon).font(PulseUI.utilityFont)
                        .frame(width: 15).foregroundStyle(.secondary)
                }
                Text(title).fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: 3)
                if let trailing { Image(systemName: trailing).font(.caption).foregroundStyle(.secondary) }
            }
            .font(.callout)
            .padding(.horizontal, 6)
            .frame(minHeight: PulseUI.controlHeight)
            .background(.primary.opacity(hovered || selected ? 0.11 : 0), in: PulseUI.rounded)
            .contentShape(PulseUI.rounded)
        }
        .buttonStyle(.plain).onHover { hovered = $0 }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct PulseInfoButton<Label: View>: View {
    let title: String
    let message: String
    var edge: Edge = .bottom
    var width: CGFloat = 240
    @ViewBuilder let label: () -> Label
    @State private var visible = false
    @State private var pinned = false
    @State private var pendingHover: Task<Void, Never>?

    var body: some View {
        Button {
            pendingHover?.cancel()
            pinned.toggle()
            visible = pinned
        } label: {
            label().contentShape(Rectangle())
        }
        .buttonStyle(PulseUtilityStyle())
        .accessibilityLabel(title)
        .accessibilityHint(message)
        .onHover { inside in
            pendingHover?.cancel()
            guard !pinned else { return }
            if inside {
                pendingHover = Task {
                    do { try await Task.sleep(for: .milliseconds(260)) } catch { return }
                    visible = true
                }
            } else {
                visible = false
            }
        }
        .popover(isPresented: $visible, arrowEdge: edge) {
            Text(message)
                .font(.caption)
                .padding(10)
                .frame(width: width, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .onChange(of: visible) { _, open in
            if !open { pinned = false }
        }
        .onDisappear { pendingHover?.cancel() }
    }
}

struct DesktopStar: View {
    let introduce: Bool
    @State private var showingIntro = false
    private static let introKey = "aiPulse.desktopStarHintSeen"

    var body: some View {
        let description = tr("Эта подписка сейчас открыта в окне приложения")
        Image(systemName: "star.fill")
            .font(.system(size: 10))
            .foregroundStyle(Color(red: 0.80, green: 0.57, blue: 0.20))
            .accessibilityLabel(description)
            .help(description)
            .popover(isPresented: $showingIntro, arrowEdge: .leading) {
                Text(description)
                    .font(.caption)
                    .padding(9)
                    .frame(width: 164, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .task(id: introduce) {
                guard introduce else {
                    showingIntro = false
                    return
                }
                let defaults = UserDefaults.standard
                guard !defaults.bool(forKey: Self.introKey),
                      ProcessInfo.processInfo.environment["AI_PULSE_PREVIEW"] == nil else { return }
                do { try await Task.sleep(for: .milliseconds(550)) } catch { return }
                // Several open subscriptions can appear in the same refresh.
                guard !Task.isCancelled, !defaults.bool(forKey: Self.introKey) else { return }
                defaults.set(true, forKey: Self.introKey)
                showingIntro = true
                do { try await Task.sleep(for: .seconds(7)) } catch { return }
                showingIntro = false
            }
    }
}
