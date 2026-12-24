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
        let rate = pair.exchangeRate ?? 1.0
        let amounts = Array(dataManager.getWidgetAmounts(for: pair.fromCode, count: 2))
        let cheatSheet = amounts.map { amount in
            (from: amount, to: amount * rate)
        }
        return StandByEntry(
            date: pair.lastUpdated,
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
        .widgetAccentable()
    }
}

// MARK: - StandBy small (night-mode bedside / desk)

private struct StandBySmallView: View {
    let entry: StandByEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(entry.currencyPair.fromCode) → \(entry.currencyPair.toCode)")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .widgetAccentable()

            Text(rateLine)
                .font(.system(size: 28, weight: .semibold).monospacedDigit())
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .widgetAccentable()

            Spacer(minLength: 4)

            VStack(alignment: .leading, spacing: 4) {
                ForEach(Array(entry.cheatSheet.prefix(2).enumerated()), id: \.offset) { _, row in
                    HStack {
                        Text(formatAmount(row.from, code: entry.currencyPair.fromCode))
                            .font(.system(size: 14, weight: .medium).monospacedDigit())
                            .foregroundStyle(.white.opacity(0.82))
                        Spacer(minLength: 6)
                        Text(formatAmount(row.to, code: entry.currencyPair.toCode))
                            .font(.system(size: 14, weight: .semibold).monospacedDigit())
                            .foregroundStyle(.white)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                }
            }
        }
        .padding(16)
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
            "\(formatAmount(row.from, code: entry.currencyPair.fromCode)) is \(formatAmount(row.to, code: entry.currencyPair.toCode))"
        }.joined(separator: ", ")
        return "Tilo. \(pair). \(rateLine). \(lines)"
    }
}

// MARK: - Lock Screen circular

private struct StandByCircularView: View {
    let entry: StandByEntry

    var body: some View {
        VStack(spacing: 1) {
            Text(entry.currencyPair.toCode)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white)
                .widgetAccentable()
            Text(compactRate)
                .font(.system(size: 13, weight: .bold).monospacedDigit())
                .foregroundStyle(.white)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .widgetAccentable()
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

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(entry.currencyPair.fromCode) → \(entry.currencyPair.toCode)")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .widgetAccentable()
            Text(rateLine)
                .font(.system(size: 15, weight: .bold).monospacedDigit())
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .widgetAccentable()
            if let first = entry.cheatSheet.first {
                Text("\(formatAmount(first.from, code: entry.currencyPair.fromCode)) → \(formatAmount(first.to, code: entry.currencyPair.toCode))")
                    .font(.system(size: 12, weight: .medium).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.86))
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
            convert = "\(formatAmount(first.from, code: entry.currencyPair.fromCode)) is \(formatAmount(first.to, code: entry.currencyPair.toCode))"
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
            Image(systemName: "lock.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.white)
                .widgetAccentable()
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

// MARK: - Formatting (en-GB, cached)

private let standByLocale = Locale(identifier: "en_GB")

private let standByAmountFormatter: NumberFormatter = {
    let formatter = NumberFormatter()
    formatter.locale = standByLocale
    formatter.numberStyle = .decimal
    formatter.usesGroupingSeparator = true
    formatter.minimumFractionDigits = 0
    formatter.maximumFractionDigits = 2
    return formatter
}()

private let standByZeroDecimalFormatter: NumberFormatter = {
    let formatter = NumberFormatter()
    formatter.locale = standByLocale
    formatter.numberStyle = .decimal
    formatter.usesGroupingSeparator = true
    formatter.minimumFractionDigits = 0
    formatter.maximumFractionDigits = 0
    return formatter
}()

private let standByRateFormatter: NumberFormatter = {
    let formatter = NumberFormatter()
    formatter.locale = standByLocale
    formatter.numberStyle = .decimal
    formatter.usesGroupingSeparator = true
    formatter.minimumFractionDigits = 2
    formatter.maximumFractionDigits = 2
    return formatter
}()

private let standByZeroDecimalCurrencies: Set<String> = [
    "JPY", "KRW", "VND", "IDR", "CLP", "ISK", "HUF"
]

private func formatAmount(_ amount: Double, code: String) -> String {
    let formatter = standByZeroDecimalCurrencies.contains(code.uppercased())
        ? standByZeroDecimalFormatter
        : standByAmountFormatter
    return formatter.string(from: NSNumber(value: amount)) ?? String(format: "%.2f", amount)
}

private func formatRate(_ rate: Double) -> String {
    standByRateFormatter.string(from: NSNumber(value: rate)) ?? String(format: "%.2f", rate)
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
                .containerBackground(for: .widget) {
                    standByGradient
                }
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
