import SwiftUI

func currency(_ amount: Double?) -> String {
    amount?.formatted(.currency(code: "USD").locale(PulseLanguage.current.locale)) ?? "—"
}

func compactTokens(_ number: Int) -> String {
    let english = PulseLanguage.current == .en
    for (scale, suffix) in [(1e9, english ? "B" : " млрд"), (1e6, english ? "M" : " млн"), (1e3, english ? "K" : " тыс.")] {
        if Double(number) >= scale {
            return (Double(number) / scale).formatted(.number.precision(.significantDigits(1...3)).locale(PulseLanguage.current.locale)) + suffix
        }
    }
    return String(number)
}

let costExplanation = "Оценка по API-ценам. «≥» — часть расхода не оценена. Облачные задачи не учитываются."

struct CostSection: View {
    @ObservedObject var store: PulseStore
    @State private var expanded = ProcessInfo.processInfo.environment["AI_PULSE_PREVIEW"] != nil

    var body: some View {
        VStack(spacing: 8) {
            Button {
                expanded.toggle()
                if expanded && store.costs.isEmpty { store.refreshCostNow() }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "dollarsign.circle").font(PulseUI.utilityFont)
                    Text(tr("Стоимость по API")).fontWeight(.medium)
                    Spacer()
                    Image(systemName: expanded ? "chevron.up" : "chevron.down").font(PulseUI.utilityFont)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)

            if expanded {
                if let error = store.costError { Text(tr(error)).foregroundStyle(.secondary) }
                if store.costs.isEmpty {
                    Text(tr(store.costBusy ? "Загрузка стоимости…" : "Нет данных")).foregroundStyle(.secondary)
                } else {
                    grid
                }
                HStack(spacing: 4) {
                    Button {
                        ProjectsWindow.open(store: store)
                    } label: {
                        HStack(spacing: 3) {
                            Text(tr("Стоимость по проектам")).underline()
                            Image(systemName: "arrow.up.right").font(.system(size: 8)).foregroundStyle(.secondary)
                        }
                    }
                    .buttonStyle(.plain).font(.caption)
                    Spacer(minLength: 4)
                    if let at = store.costUpdatedAt {
                        Text(tr("Обновлено ") + pulseClock(at))
                            .font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Button { store.refreshCostNow() } label: {
                        if store.costBusy {
                            ProgressView().controlSize(.small).scaleEffect(0.65)
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                    }
                    .buttonStyle(PulseUtilityStyle()).disabled(store.costBusy)
                    .accessibilityLabel(tr("Обновить стоимость")).help(tr("Обновить стоимость"))
                }
            }
        }
        .padding(12)
        .modifier(PulseCardSurface())
        .environment(\.pulseLiveGlass, false)
    }

    private var grid: some View {
        Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 4) {
            GridRow {
                Text(tr("Аккаунт")).frame(maxWidth: .infinity, alignment: .leading)
                Text(tr("Сегодня")).gridColumnAlignment(.trailing)
                Text(tr("7 дней")).gridColumnAlignment(.trailing)
                Text(tr("30 дней")).gridColumnAlignment(.trailing)
            }.foregroundStyle(.secondary)
            ForEach(store.costs) { row in
                GridRow {
                    HStack(spacing: 3) {
                        Text(tr(row.label ?? row.provider.capitalized)).lineLimit(1).truncationMode(.tail)
                        if row.estimate == true { Text(tr("оценка")).font(.caption2).foregroundStyle(.secondary) }
                    }
                    cell(row.todayUSD, row.todayPartial)
                    cell(row.last7DaysUSD, row.last7DaysPartial)
                    cell(row.last30DaysUSD, row.last30DaysPartial)
                }
            }
            Divider().gridCellColumns(4)
            GridRow {
                HStack(spacing: 4) {
                    Text(tr("Итого"))
                    PulseInfoButton(title: tr("Как считается стоимость"), message: tr(costExplanation), edge: .trailing) {
                        Image(systemName: "questionmark.circle").foregroundStyle(.secondary)
                    }
                }
                total(\.todayUSD, \.todayPartial, \.tokensToday)
                total(\.last7DaysUSD, \.last7DaysPartial, \.tokens7Days)
                total(\.last30DaysUSD, \.last30DaysPartial, \.tokens30Days)
            }.fontWeight(.semibold)
        }.font(.callout).monospacedDigit()
    }

    private func cell(_ amount: Double?, _ partial: Bool?) -> some View {
        Text((amount != nil && partial == true ? "≥ " : "") + currency(amount))
            .lineLimit(1).minimumScaleFactor(0.75).gridColumnAlignment(.trailing)
    }

    private func total(_ usd: KeyPath<ServiceCost, Double?>, _ partial: KeyPath<ServiceCost, Bool?>,
                       _ tokens: KeyPath<ServiceCost, Int?>) -> some View {
        let amounts = store.costs.compactMap { $0[keyPath: usd] }
        let incomplete = store.costs.contains { $0[keyPath: partial] == true ||
            ($0[keyPath: usd] == nil && ($0[keyPath: tokens] ?? 0) > 0) }
        return cell(amounts.isEmpty ? nil : amounts.reduce(0, +), incomplete)
    }
}
