import SwiftUI
import AppKit

private var shortTime: Date.FormatStyle { Date.FormatStyle(date: .omitted, time: .shortened, locale: PulseLanguage.current.locale) }

private func formatUpdated(_ date: Date) -> String {
    if Calendar.current.isDateInToday(date) { return pulseClock(date) }
    return date.formatted(.dateTime.month(.abbreviated).day().locale(PulseLanguage.current.locale)) + " " + pulseClock(date)
}

private func exactResetLines(_ date: Date) -> (String, String) {
    let formatter = DateFormatter()
    formatter.locale = PulseLanguage.current.locale
    formatter.timeZone = .autoupdatingCurrent
    formatter.dateFormat = "EEE, d MMM"
    let day = formatter.string(from: date)
    formatter.dateFormat = "HH:mm"
    return (day, formatter.string(from: date))
}

private func resetTime(_ date: Date?, now: Date) -> String {
    guard let date else { return tr("неизвестно") }
    let minutes = max(0, Int(ceil(date.timeIntervalSince(now) / 60)))
    if minutes == 0 { return tr("ожидается") }
    if PulseLanguage.current == .en {
        if minutes >= 1440 { return "\(minutes / 1440)d \((minutes % 1440) / 60)h" }
        if minutes >= 60 { return "\(minutes / 60)h \(minutes % 60)m" }
        return "\(minutes)m"
    }
    if minutes >= 1440 { return "\(minutes / 1440)д \((minutes % 1440) / 60)ч" }
    if minutes >= 60 { return "\(minutes / 60)ч \(minutes % 60)м" }
    return "\(minutes)м"
}

// Fixed geometry: nothing in the card may change size on hover or data changes.
private enum Metrics {
    static let ringSize: CGFloat = 52
    static let ringBoxWidth: CGFloat = 86
    static let resetBoxHeight: CGFloat = 25
    static let cardHeight: CGFloat = 154
}

private struct GaugeView: View {
    @State private var exact = false
    let ring: Ring
    let now: Date
    var showPastReset = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var window: QuotaWindow? { ring.window }
    private var showExact: Bool {
        window?.resetsAt.map { exact || (showPastReset && $0 <= now) } ?? false
    }

    private var tint: Color {
        guard let p = window?.remainingPercent else { return .secondary }
        if p > 50 { return Color(red: 0.15, green: scheme == .dark ? 0.79 : 0.62, blue: 0.47) }
        if p >= 20 { return Color(red: 0.93, green: 0.69, blue: 0.12) }
        return Color(red: 0.88, green: 0.32, blue: 0.30)
    }

    var body: some View {
        VStack(spacing: 0) {
            Text(tr(ring.label)).font(.system(size: 10.5, weight: .medium)).foregroundStyle(.secondary).lineLimit(1)
                .frame(height: 13)
                .padding(.bottom, 5)
            ZStack {
                Circle().stroke(.primary.opacity(0.09), lineWidth: 4).padding(2)
                if let p = window?.remainingPercent {
                    Circle().trim(from: 0, to: min(1, max(0, p / 100)))
                        .stroke(tint, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .padding(2)
                    HStack(alignment: .firstTextBaseline, spacing: 0) {
                        Text(verbatim: p > 0 && p < 1 ? "<1" : String(Int(p.rounded())))
                            .font(.system(size: 17, weight: .semibold, design: .rounded))
                            .contentTransition(.numericText())
                        Text("%").font(.system(size: 9, weight: .semibold))
                    }.monospacedDigit()
                } else { Text("—").foregroundStyle(.secondary) }
            }.frame(width: Metrics.ringSize, height: Metrics.ringSize)
            // Same box in both states: two lines, fixed width and height.
            ZStack {
                VStack(spacing: 1) {
                    Text(tr(window?.kind == "balance" ? "Оценка" : window?.resetsAt == nil ? "Время сброса" : "Сброс через"))
                        .font(.system(size: 9.5)).foregroundStyle(.secondary)
                    Text(window?.kind == "balance" ? tr("по расходу") : resetTime(window?.resetsAt, now: now))
                        .font(.system(size: 11, weight: .medium)).monospacedDigit()
                }.opacity(showExact ? 0 : 1)
                if let date = window?.resetsAt {
                    let lines = exactResetLines(date)
                    VStack(spacing: 1) {
                        Text(lines.0).font(.system(size: 9.5)).foregroundStyle(.secondary)
                        Text(lines.1).font(.system(size: 11, weight: .medium)).monospacedDigit()
                    }.opacity(showExact ? 1 : 0)
                }
            }
            .lineLimit(1)
            .frame(width: Metrics.ringBoxWidth, height: Metrics.resetBoxHeight)
            .padding(.top, 4)
            .contentShape(Rectangle())
            .onHover { exact = $0 }
        }
        .frame(width: Metrics.ringBoxWidth)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: window?.remainingPercent)
        .accessibilityElement(children: .combine)
    }
}

private struct CardView: View {
    let card: AccountCard
    let now: Date
    let icon: TileIcon
    let iconEditor: Binding<TileIcon>?
    let stackControls: TileStackControls?
    let introduceDesktopStar: Bool
    @State private var showExtra = false

    private var identityHelp: String {
        let fallback = card.anonymousAccount ? "аккаунт: основной (почта недоступна)" : "Почта недоступна"
        return (card.email ?? fallback) + "\n" + (card.plan.map { "Тариф: " + $0 } ?? "Тариф недоступен")
    }

    private var footer: String {
        if card.issue == "workspace-unconfigured" { return "Рабочая область не подключена" }
        if card.issue == "authorization" { return "Обновите доступ в CodexBar" }
        if card.issue == "claude-cli", card.rings.isEmpty { return "Не найден Claude Code CLI" }
        if card.issue == "antigravity-cli", card.rings.isEmpty { return "Нужен Antigravity CLI (agy)" }
        if card.issue == "quota-source" { return "Квота ещё не подключена" }
        if card.issue == "workspace-login" { return "Проверьте вход в рабочую область" }
        if card.issue == "workspace-cli" { return "Не найден Codex CLI" }
        if card.issue == "workspace-quota", card.rings.isEmpty { return "Лимит области недоступен" }
        if card.issue == "antigravity-quota-unavailable", card.rings.isEmpty { return "Квота Antigravity недоступна" }
        if card.rings.allSatisfy({ $0.window?.remainingPercent == nil }) { return "" }
        if card.status == "partial" { return "Неполные данные" }
        if card.status != "ok" || card.updatedAt.map({ now.timeIntervalSince($0) >= 300 }) == true {
            return "Устаревшие данные"
        }
        if let old = card.rings.compactMap({ $0.window?.lastKnownAt }).min() {
            return "Данные на " + old.formatted(shortTime)
        }
        return ""
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                TileIconButton(title: [card.title, card.subtitle].compactMap { $0 }.joined(separator: " "),
                               provider: card.provider, profile: card.id, icon: icon, editor: iconEditor)
                Text(card.title).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                if let sub = card.subtitle {
                    Text(verbatim: sub).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0).help(iconEditor == nil ? tr(identityHelp) : "")
                if iconEditor != nil {
                    Image(systemName: "line.3.horizontal")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                if card.desktopActive { DesktopStar(introduce: introduceDesktopStar) }
                if iconEditor == nil, !card.extraRings.isEmpty {
                    Button { showExtra.toggle() } label: {
                        Image(systemName: "ellipsis.circle").foregroundStyle(.secondary)
                    }
                    .buttonStyle(PulseUtilityStyle())
                    .accessibilityLabel(tr("Лимиты Anthropic и других моделей"))
                    .help(tr("Лимиты Anthropic и других моделей"))
                    .popover(isPresented: $showExtra, arrowEdge: .trailing) {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(tr("Anthropic и другие модели")).font(.caption.weight(.semibold))
                            HStack(spacing: 0) {
                                ForEach(card.extraRings) { GaugeView(ring: $0, now: now) }
                            }
                        }.padding(12)
                    }
                }
            }
            .contentShape(Rectangle())

            if card.rings.isEmpty || card.rings.allSatisfy({ $0.window == nil }) {
                Text(tr("Нет данных")).foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                HStack(alignment: .top, spacing: 0) {
                    ForEach(card.rings) { ring in
                        GaugeView(ring: ring, now: now, showPastReset: card.provider == "claude")
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            HStack(spacing: 3) {
                Text(tr(footer)).font(.system(size: 9.5)).foregroundStyle(.secondary).lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: stackControls == nil ? .center : .leading)
                stackControls
            }.frame(height: 16)
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .frame(maxWidth: .infinity, minHeight: Metrics.cardHeight, maxHeight: Metrics.cardHeight, alignment: .top)
        .modifier(PulseCardSurface())
        .contentShape(Rectangle())
    }
}

// MARK: - Health dot (A4)

private struct HealthDot: View {
    let health: HealthCheck
    let helpWidth: CGFloat
    var body: some View {
        PulseInfoButton(title: tr("Состояние лимитов"), message: tr(health.summary),
                        edge: .trailing, width: helpWidth) {
            Circle().fill(health.dot).frame(width: 8, height: 8).padding(6)
        }
    }
}

// MARK: - Main panel

struct PulsePanel: View {
    @ObservedObject var store: PulseStore
    @ObservedObject var editor: TileEditor
    @ObservedObject var updater: AppUpdater
    var isPresented = true
    var dismiss: () -> Void = {}
    @State private var settingsPage: SettingsPage?
    @State private var now = Date()

    var body: some View {
        let language = PulseLanguage.current
        let slots = accountCardSlots(accountCards(from: store.cards, antigravityDesktopKey: store.antigravityDesktopKey))
        let defaults = slots.map { $0?.layoutKey }
        let columns = editor.layout.columnCount(default: editor.editDefaults ?? defaults)
        let panelWidth: CGFloat = [380, 444, 650][columns - 1]
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                SigmariumMark().fill(.primary).frame(width: 21, height: 21)
                    .frame(width: 24, height: 24).accessibilityHidden(true)
                Text(SigmariumBrand.displayName).font(.system(size: 20, weight: .semibold, design: .rounded))
                HealthDot(health: store.health, helpWidth: min(240, panelWidth - 180))
                Spacer()
                refreshControls
                gearButton
            }

            if editor.isEditing {
                TileArrangementControls(editor: editor, cards: slots)
            }

            if let message = updater.message {
                Text(tr(message)).font(.caption).foregroundStyle(.secondary)
            }

            if store.cards.isEmpty {
                Text(tr(store.usageError ?? "Загрузка квот…")).frame(maxWidth: .infinity, minHeight: 130)
            } else {
                TileGrid(editor: editor, cards: slots, height: Metrics.cardHeight) { card, icon, binding, controls in
                    CardView(card: card, now: now, icon: icon, iconEditor: binding, stackControls: controls,
                             introduceDesktopStar: isPresented && !editor.isEditing && settingsPage == nil)
                }
            }

            CostSection(store: store)
        }
        .padding(14).frame(width: panelWidth)
        .frame(minHeight: settingsPage == .appearance ? 340 : (settingsPage == nil ? nil : 250), alignment: .top)
        .overlay {
            if let settingsPage { settingsOverlay(settingsPage, defaults: defaults) }
        }
        .onExitCommand {
            if settingsPage != nil { settingsPage = nil }
            else if editor.isEditing { editor.finish() }
            else { dismiss() }
        }
        .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { now = $0 }
        .onDisappear {
            settingsPage = nil
            editor.finish()
        }
        .onChange(of: isPresented) { _, presented in
            if !presented { settingsPage = nil }
        }
        .environment(\.locale, language.locale)
        .onChange(of: defaults, initial: true) { _, _ in editor.suggestedStack(slots) }
        .task(id: isPresented) {
            // The 60 s loop and the disk cache live in the store; opening only nudges an update.
            if isPresented && ProcessInfo.processInfo.environment["AI_PULSE_PREVIEW"] == nil {
                await store.refresh(force: true)
            }
        }
    }

    private var refreshControls: some View {
        HStack(spacing: 4) {
            Group {
                if store.usageBusy {
                    Text(tr("обновляю…"))
                } else if let u = store.updated {
                    Text(tr("Обновлено ") + formatUpdated(u))
                } else { Text(tr(store.usageError ?? "ожидание данных")) }
            }.font(.caption).foregroundStyle(.secondary).lineLimit(1)
            Button {
                Task { await store.refresh(force: true) }
            } label: {
                ZStack {
                    if store.usageBusy { ProgressView().controlSize(.small).scaleEffect(0.65) }
                    else { Image(systemName: "arrow.clockwise") }
                }
            }
            .buttonStyle(PulseUtilityStyle()).disabled(store.usageBusy)
            .accessibilityLabel(tr("Обновить квоты")).help(tr("Обновить квоты"))
        }
    }

    private enum SettingsPage { case general, appearance, language }

    private var gearButton: some View {
        Button {
            settingsPage = settingsPage == nil ? .general : nil
        } label: {
            Image(systemName: "gearshape")
        }
        .buttonStyle(PulseUtilityStyle())
        .overlay(alignment: .topTrailing) {
            if updater.availableVersion != nil {
                Circle().fill(.blue).frame(width: 5, height: 5).allowsHitTesting(false)
            }
        }
        .accessibilityLabel(tr("Настройки"))
    }

    private func settingsOverlay(_ page: SettingsPage, defaults: [String?]) -> some View {
        ZStack(alignment: .topTrailing) {
            Color.clear.contentShape(Rectangle()).onTapGesture { settingsPage = nil }
                .accessibilityHidden(true)
            settingsPane(page, defaults: defaults)
                .padding(.top, 43).padding(.trailing, 12)
        }
    }

    private func settingsPane(_ page: SettingsPage, defaults: [String?]) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            switch page {
            case .general:
                if !editor.isEditing {
                    PulseSettingsRow(title: tr("Упорядочить"), icon: "square.grid.2x2") {
                        settingsPage = nil
                        editor.begin(defaults)
                    }.disabled(store.cards.isEmpty)
                }
                PulseSettingsRow(title: PulseLanguage.current.title, icon: "globe", trailing: "chevron.right") {
                    settingsPage = .language
                }
                PulseSettingsRow(title: tr("Оформление"), icon: "circle.lefthalf.filled", trailing: "chevron.right") {
                    settingsPage = .appearance
                }
                if editor.isEditing {
                    TileMotionPicker().padding(.horizontal, 6)
                }
                Divider().padding(.vertical, 3)
                if let version = updater.availableVersion {
                    PulseSettingsRow(title: tr("Обновить и перезапустить") + " · " + version, icon: "arrow.down.circle") {
                        settingsPage = nil
                        Task { await updater.install() }
                    }.disabled(updater.isInstalling || updater.isChecking)
                }
                PulseSettingsRow(title: tr("Проверить обновления…"), icon: "arrow.clockwise") {
                    settingsPage = nil
                    Task { await updater.check(showResult: true) }
                }.disabled(updater.isInstalling || updater.isChecking)
                PulseSettingsRow(title: tr("Выйти из Sigmarium"), icon: "power") {
                    NSApplication.shared.terminate(nil)
                }
            case .appearance:
                settingsBack(tr("Оформление"))
                PulseAppearancePicker()
            case .language:
                settingsBack(tr("Назад"))
                ForEach(PulseLanguage.allCases, id: \.self) { choice in
                    PulseSettingsRow(title: choice.title, trailing: PulseLanguage.current == choice ? "checkmark" : nil) {
                        PulseLocalization.shared.language = choice
                        settingsPage = nil
                    }
                }
            }
        }
        .padding(8).frame(width: 212)
        .background(.regularMaterial, in: PulseUI.rounded)
        .overlay { PulseUI.rounded.strokeBorder(.primary.opacity(0.16)).allowsHitTesting(false) }
    }

    private func settingsBack(_ title: String) -> some View {
        PulseSettingsRow(title: title, icon: "chevron.left") { settingsPage = .general }
    }
}
