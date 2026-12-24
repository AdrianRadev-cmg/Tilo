//
//  TiloStandByWidget.swift
//  TiloWidget
//
//  StandBy, Home Screen small, and Lock Screen quick-launch widget.
//

import SwiftUI
import WidgetKit

// MARK: - Entry

struct StandByEntry: TimelineEntry {
    let date: Date
    let currencyPair: CurrencyPair
    let cheatSheet: [(from: Double, to: Double)]
    let isPro: Bool

    static var placeholder: StandByEntry {
        StandByEntry(
            date: Date(),
            currencyPair: CurrencyPair(
                fromCode: "GBP",
                fromName: "British Pound",
                fromFlag: "🇬🇧",
                toCode: "JPY",
                toName: "Japanese Yen",
                toFlag: "🇯🇵",
                exchangeRate: 192.31
            ),
            cheatSheet: [(10, 1_923.10), (50, 9_615.50)],
            isPro: true
        )
    }
}

// MARK: - Provider

struct StandByProvider: TimelineProvider {
    func placeholder(in context: Context) -> StandByEntry {
        StandByEntry.placeholder
    }

    func getSnapshot(in context: Context, completion: @escaping (StandByEntry) -> Void) {
        completion(makeEntry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<StandByEntry>) -> Void) {
        let entry = makeEntry()
        let nextUpdate = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date()
        completion(Timeline(entries: [entry], policy: .after(nextUpdate)))
    }

    private func makeEntry() -> StandByEntry {
        let dataManager = SharedCurrencyDataManager.shared
        let pair = dataManager.currentCurrencyPair ?? CurrencyPair(
            fromCode: "GBP",
            fromName: "British Pound",
            fromFlag: "🇬🇧",
            toCode: "EUR",
            toName: "Euro",
            toFlag: "🇪🇺"
        )
        let cheatSheet: [(from: Double, to: Double)]
        if let rate = pair.exchangeRate, rate > 0 {
            let amounts = Array(dataManager.getWidgetAmounts(for: pair.fromCode, count: 2))
            cheatSheet = amounts.map { amount in
                (from: amount, to: amount * rate)
            }
        } else {
            cheatSheet = []
        }
        return StandByEntry(
            date: Date(),
            currencyPair: pair,
            cheatSheet: cheatSheet,
            isPro: dataManager.isPro
        )
    }
}

// MARK: - Entry view

struct TiloStandByEntryView: View {
    var entry: StandByEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        Group {
            if entry.isPro {
                switch family {
                case .accessoryCircular:
                    StandByCircularView(entry: entry)
                case .accessoryRectangular:
                    StandByRectangularView(entry: entry)
                default:
                    StandBySmallView(entry: entry)
                }
            } else {
                StandByLockedView(family: family)
            }
        }
        .containerBackground(for: .widget) {
            if family == .accessoryCircular || family == .accessoryRectangular {
                Color.clear
            } else {
                standByGradient
            }
        }
    }
}

// MARK: - StandBy small (night-mode bedside / desk)

private struct StandBySmallView: View {
    let entry: StandByEntry
    @Environment(\.showsWidgetContainerBackground) private var showsWidgetContainerBackground
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(entry.currencyPair.fromCode) → \(entry.currencyPair.toCode)")
                .font(.system(size: 13, weight: .semibold))
                .textCase(.uppercase)
                .foregroundStyle(.white.opacity(0.70))
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Text(rateLine)
                .font(.system(size: 35, weight: .bold).monospacedDigit())
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .widgetAccentable()

            Spacer(minLength: 4)

            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(entry.cheatSheet.prefix(2).enumerated()), id: \.offset) { _, row in
                    HStack {
                        Text(formatMoney(row.from, code: entry.currencyPair.fromCode))
                            .font(.system(size: 15, weight: .medium).monospacedDigit())
                            .foregroundStyle(.white.opacity(isLuminanceReduced ? 0.58 : 0.82))
                        Spacer(minLength: 6)
                        Text(formatMoney(row.to, code: entry.currencyPair.toCode))
                            .font(.system(size: 16, weight: .semibold).monospacedDigit())
                            .foregroundStyle(.white.opacity(isLuminanceReduced ? 0.72 : 1))
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                }
            }
        }
        .padding(showsWidgetContainerBackground ? 16 : 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
    }

    private var rateLine: String {
        guard let rate = entry.currencyPair.exchangeRate, rate > 0 else {
            return "Open Tilo"
        }
        return formatRate(rate)
    }

    private var accessibilitySummary: String {
        let pair = "\(entry.currencyPair.fromCode) to \(entry.currencyPair.toCode)"
        let lines = entry.cheatSheet.prefix(2).map { row in
            "\(formatMoney(row.from, code: entry.currencyPair.fromCode)) is \(formatMoney(row.to, code: entry.currencyPair.toCode))"
        }.joined(separator: ", ")
        return "Tilo. \(pair). \(rateLine). \(lines)"
    }
}

// MARK: - Lock Screen circular

private struct StandByCircularView: View {
    let entry: StandByEntry

    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 1) {
                Text(entry.currencyPair.toCode)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white)
                Text(compactRate)
                    .font(.system(size: 13, weight: .bold).monospacedDigit())
                    .foregroundStyle(.white)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .widgetAccentable()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Tilo \(entry.currencyPair.fromCode) to \(entry.currencyPair.toCode), \(compactRate)")
    }

    private var compactRate: String {
        guard let rate = entry.currencyPair.exchangeRate, rate > 0 else { return "—" }
        return formatRate(rate)
    }
}

// MARK: - Lock Screen rectangular

private struct StandByRectangularView: View {
    let entry: StandByEntry
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(entry.currencyPair.fromCode) → \(entry.currencyPair.toCode)")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white.opacity(isLuminanceReduced ? 0.62 : 0.86))
            Text(rateLine)
                .font(.system(size: 15, weight: .bold).monospacedDigit())
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .widgetAccentable()
            if let first = entry.cheatSheet.first {
                Text("\(formatMoney(first.from, code: entry.currencyPair.fromCode)) → \(formatMoney(first.to, code: entry.currencyPair.toCode))")
                    .font(.system(size: 12, weight: .medium).monospacedDigit())
                    .foregroundStyle(.white.opacity(isLuminanceReduced ? 0.58 : 0.86))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
    }

    private var rateLine: String {
        guard let rate = entry.currencyPair.exchangeRate, rate > 0 else {
            return "Open Tilo to refresh"
        }
        return "1 = \(formatRate(rate))"
    }

    private var accessibilitySummary: String {
        let convert: String
        if let first = entry.cheatSheet.first {
            convert = "\(formatMoney(first.from, code: entry.currencyPair.fromCode)) is \(formatMoney(first.to, code: entry.currencyPair.toCode))"
        } else {
            convert = ""
        }
        return "Tilo \(entry.currencyPair.fromCode) to \(entry.currencyPair.toCode). \(rateLine). \(convert)"
    }
}

// MARK: - Locked (matches TiloWidget Pro gating)

private struct StandByLockedView: View {
    let family: WidgetFamily

    var body: some View {
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: "lock.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .accessibilityLabel("Tilo Pro. Unlock widgets in the app")
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text("Tilo Pro")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                Text("Unlock widgets in the app")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(.white.opacity(0.75))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Tilo Pro. Unlock widgets in the app")
        default:
            VStack(spacing: 8) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))
                Text("Tilo Pro")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                Text("Unlock widgets in the app")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(.white.opacity(0.65))
                    .multilineTextAlignment(.center)
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Tilo Pro. Unlock widgets in the app")
        }
    }
}

// MARK: - Formatting (en-GB, Sendable)

private let standByLocale = Locale(identifier: "en_GB")

private let standByZeroDecimalCurrencies: Set<String> = [
    "JPY", "KRW", "VND", "IDR", "CLP", "ISK", "HUF"
]

private func formatAmount(_ amount: Double, code: String) -> String {
    if standByZeroDecimalCurrencies.contains(code.uppercased()) {
        return amount.rounded().formatted(
            .number
                .locale(standByLocale)
                .precision(.fractionLength(0))
                .grouping(.automatic)
        )
    }
    return amount.formatted(
        .number
            .locale(standByLocale)
            .precision(.fractionLength(0...2))
            .grouping(.automatic)
    )
}

private func formatMoney(_ amount: Double, code: String) -> String {
    let number = formatAmount(amount, code: code)
    let symbol = standByCurrencySymbol(for: code)
    if symbol == code.uppercased() || symbol.count > 2 {
        return "\(symbol) \(number)"
    }
    let noSpace: Set<String> = ["$", "€", "£", "¥", "₩", "₹", "₽", "฿", "₺", "₪", "₱", "₫", "₦"]
    if noSpace.contains(symbol) {
        return "\(symbol)\(number)"
    }
    return "\(symbol) \(number)"
}

private func formatRate(_ rate: Double) -> String {
    guard rate.isFinite else { return "—" }
    let magnitude = abs(rate)
    let fraction: ClosedRange<Int>
    if magnitude < 0.01 {
        fraction = 4...6
    } else if magnitude < 1 {
        fraction = 4...4
    } else if magnitude < 10 {
        fraction = 3...4
    } else {
        fraction = 2...2
    }
    return rate.formatted(
        .number
            .locale(standByLocale)
            .precision(.fractionLength(fraction))
            .grouping(.automatic)
    )
}

private func standByCurrencySymbol(for code: String) -> String {
    switch code.uppercased() {
    case "USD", "CAD", "AUD", "NZD", "SGD", "HKD", "MXN", "ARS", "CLP", "COP": return "$"
    case "EUR": return "€"
    case "GBP": return "£"
    case "JPY", "CNY": return "¥"
    case "KRW": return "₩"
    case "INR": return "₹"
    case "THB": return "฿"
    case "CHF": return "Fr"
    case "SEK", "NOK", "DKK", "ISK": return "kr"
    case "PLN": return "zł"
    case "CZK": return "Kč"
    case "HUF": return "Ft"
    case "TRY": return "₺"
    case "ZAR": return "R"
    case "BRL": return "R$"
    case "ILS": return "₪"
    case "AED": return "د.إ"
    case "SAR", "QAR": return "﷼"
    case "PHP": return "₱"
    case "MYR": return "RM"
    case "IDR": return "Rp"
    case "VND": return "₫"
    default: return code.uppercased()
    }
}

private var standByGradient: some View {
    LinearGradient(
        gradient: Gradient(stops: [
            Gradient.Stop(color: Color(red: 0.22, green: 0.12, blue: 0.45), location: 0.00),
            Gradient.Stop(color: Color(red: 0.18, green: 0.09, blue: 0.38), location: 0.30),
            Gradient.Stop(color: Color(red: 0.12, green: 0.05, blue: 0.28), location: 0.70),
            Gradient.Stop(color: Color(red: 0.08, green: 0.03, blue: 0.18), location: 1.00)
        ]),
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

// MARK: - Widget

struct TiloStandByWidget: Widget {
    let kind: String = "TiloStandByWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: StandByProvider()) { entry in
            TiloStandByEntryView(entry: entry)
                .widgetURL(entry.isPro ? TiloDeepLink.convert.url : TiloDeepLink.pro.url)
        }
        .configurationDisplayName("Tilo StandBy")
        .description("Live pair and rate for StandBy and the Lock Screen.")
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular])
        .contentMarginsDisabled()
    }
}

#Preview("StandBy Small", as: .systemSmall) {
    TiloStandByWidget()
} timeline: {
    StandByEntry.placeholder
}

#Preview("Lock Screen Circular", as: .accessoryCircular) {
    TiloStandByWidget()
} timeline: {
    StandByEntry.placeholder
}

#Preview("Lock Screen Rectangular", as: .accessoryRectangular) {
    TiloStandByWidget()
} timeline: {
    StandByEntry.placeholder
}
