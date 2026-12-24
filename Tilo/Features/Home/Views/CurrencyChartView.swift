import SwiftUI
import Charts

// MARK: - Models
struct ExchangeRate: Identifiable, Equatable {
    var id: Date { date }
    let date: Date
    let rate: Double
}

enum ChartLoadState: Equatable {
    case loading
    case loaded
    case unsupported
    case unavailable
}

// MARK: - ViewModel
@MainActor
final class CurrencyChartViewModel: ObservableObject {
    @Published private(set) var rates: [ExchangeRate] = []
    @Published private(set) var loadState: ChartLoadState = .loading
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var loadedTimeframe: HistoricalTimeframe?
    @Published private(set) var ratePulseSnapshot: RatePulseSnapshot?

    private let fromCurrency: String
    private let toCurrency: String
    private let exchangeService = ExchangeRateService.shared

    init(fromCurrency: String, toCurrency: String) {
        self.fromCurrency = fromCurrency
        self.toCurrency = toCurrency
    }

    func fetchRates(for timeframe: HistoricalTimeframe) async {
        if rates.isEmpty {
            loadState = .loading
            ratePulseSnapshot = nil
        }
        debugLog("📊 ViewModel fetchRates: \(fromCurrency) → \(toCurrency) \(timeframe.rawValue)")

        let outcome = await exchangeService.fetchHistoricalRates(
            from: fromCurrency,
            to: toCurrency,
            timeframe: timeframe
        )

        guard !Task.isCancelled else { return }

        switch outcome {
        case .rates(let historicalData):
            rates = historicalData.map { ExchangeRate(date: $0.date, rate: $0.rate) }
            lastUpdated = historicalData.last?.date
            loadedTimeframe = timeframe
            loadState = rates.count >= 2 ? .loaded : .unavailable
            ratePulseSnapshot = loadState == .loaded
                ? RatePulseAnalyzer.analyse(
                    fromCode: fromCurrency,
                    toCode: toCurrency,
                    range: timeframe,
                    points: historicalData
                )
                : nil
            debugLog("📊 Chart updated with \(rates.count) real points")
        case .unsupportedPair:
            rates = []
            lastUpdated = nil
            loadedTimeframe = nil
            ratePulseSnapshot = nil
            loadState = .unsupported
        case .unavailable:
            if rates.isEmpty {
                loadedTimeframe = nil
                ratePulseSnapshot = nil
                loadState = .unavailable
            }
        }
    }

    var currentRate: Double {
        rates.last?.rate ?? 0.0
    }

    var highRate: Double {
        rates.map(\.rate).max() ?? 0.0
    }

    var lowRate: Double {
        rates.map(\.rate).min() ?? 0.0
    }

    func periodChange(to selected: ExchangeRate?) -> (absolute: Double, percent: Double)? {
        guard let first = rates.first else { return nil }
        let endRate = selected?.rate ?? rates.last?.rate
        guard let endRate, first.rate != 0 else { return nil }
        let absolute = endRate - first.rate
        let percent = (absolute / first.rate) * 100
        return (absolute, percent)
    }
}

// MARK: - View
struct CurrencyChartView: View {
    private let fromCurrencyCode: String
    private let toCurrencyCode: String
    @State private var selectedRange: HistoricalTimeframe = .oneMonth
    @State private var selectedRate: ExchangeRate? = nil
    @State private var entitlements = ProEntitlementManager.shared
    @StateObject private var viewModel: CurrencyChartViewModel
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(fromCurrency: String, toCurrency: String) {
        debugLog("🔄 CurrencyChartView init: \(fromCurrency) → \(toCurrency)")
        self.fromCurrencyCode = fromCurrency
        self.toCurrencyCode = toCurrency
        self._viewModel = StateObject(wrappedValue: CurrencyChartViewModel(
            fromCurrency: fromCurrency,
            toCurrency: toCurrency
        ))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            headerView
            timeframeSelector
            chartContent
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .allowsHitTesting(entitlements.isPro)
        .accessibilityHidden(!entitlements.isPro)
        .background(chartCardBackground)
        .overlay(chartCardHighlight)
        .overlay {
            if !entitlements.isPro {
                ProLockedOverlay(
                    title: "Rate history charts",
                    detail: "See how a currency has moved.",
                    source: "rate_history",
                    compact: true
                )
            }
        }
        .task(id: selectedRange) {
            selectedRate = nil
            await viewModel.fetchRates(for: selectedRange)
        }
        .onChange(of: selectedRate) { oldValue, newValue in
            if newValue != nil && oldValue == nil {
                Analytics.shared.track(Analytics.Event.chartInteraction, with: [
                    "from_currency": fromCurrencyCode,
                    "to_currency": toCurrencyCode
                ])
            }
        }
        .sensoryFeedback(.selection, trigger: selectedRate?.date)
        .accessibilityElement(children: .contain)
    }

    private var chartCardBackground: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16)
                .glassEffect(in: .rect(cornerRadius: 16))

            RoundedRectangle(cornerRadius: 16)
                .fill(Color(red: 20/255, green: 8/255, blue: 58/255).opacity(0.75))
        }
        .shadow(color: Color.black.opacity(0.2), radius: 8, x: 0, y: 4)
    }

    private var chartCardHighlight: some View {
        RoundedRectangle(cornerRadius: 16)
            .fill(
                LinearGradient(
                    gradient: Gradient(colors: [
                        Color.white.opacity(0.08),
                        Color.white.opacity(0.02),
                        Color.clear
                    ]),
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .allowsHitTesting(false)
    }

    @ViewBuilder
    private var headerView: some View {
        VStack(alignment: .leading, spacing: 8) {
            rateAndChangeRow

            HStack(spacing: 6) {
                Text(headerDateText)
                    .font(.caption)
                    .foregroundColor(Color.white.opacity(0.55))

                if viewModel.loadState == .loaded {
                    Text("·")
                        .font(.caption)
                        .foregroundColor(Color.white.opacity(0.35))

                    Text(sourceCaption)
                        .font(.caption)
                        .foregroundColor(Color.white.opacity(0.45))
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(headerAccessibilityLabel)
    }

    @ViewBuilder
    private var rateAndChangeRow: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 6) {
                rateHeaderText
                changePillIfNeeded
            }
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                rateHeaderText
                Spacer(minLength: 8)
                changePillIfNeeded
            }
        }
    }

    private var rateHeaderText: some View {
        Text(headerRateText)
            .font(.title3.weight(.semibold))
            .foregroundColor(Color("grey100"))
            .monospacedDigit()
            .minimumScaleFactor(0.7)
            .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
    }

    @ViewBuilder
    private var changePillIfNeeded: some View {
        if viewModel.loadState == .loaded, let change = viewModel.periodChange(to: selectedRate) {
            changePill(change)
        }
    }

    private var headerRateText: String {
        let rate = selectedRate?.rate ?? viewModel.currentRate
        guard rate > 0 else {
            return "1 \(fromCurrencyCode) = — \(toCurrencyCode)"
        }
        return "1 \(fromCurrencyCode) = \(Self.formatRate(rate)) \(toCurrencyCode)"
    }

    private var headerDateText: String {
        if let selected = selectedRate {
            return Self.formatLongDate(selected.date)
        }
        if let last = viewModel.rates.last?.date {
            return Self.formatLongDate(last)
        }
        return "ECB reference rates"
    }

    private var sourceCaption: String {
        "ECB · Frankfurter"
    }

    private var headerAccessibilityLabel: String {
        var parts = [headerRateText, headerDateText]
        if let change = viewModel.periodChange(to: selectedRate) {
            parts.append(changeAccessibilityText(change))
        }
        if viewModel.loadState == .loaded {
            parts.append(sourceCaption)
        }
        return parts.joined(separator: ", ")
    }

    private func changePill(_ change: (absolute: Double, percent: Double)) -> some View {
        let isZero = abs(change.percent) < Self.changeZeroThreshold
        let isPositive = change.percent >= Self.changeZeroThreshold
        let isNegative = change.percent <= -Self.changeZeroThreshold
        let colour: Color = {
            if isPositive { return Color(red: 0.35, green: 0.82, blue: 0.52) }
            if isNegative { return Color(red: 0.95, green: 0.42, blue: 0.42) }
            return Color.white.opacity(0.7)
        }()

        return HStack(spacing: 3) {
            if isPositive {
                Image(systemName: "arrow.up.right")
                    .imageScale(.small)
            } else if isNegative {
                Image(systemName: "arrow.down.right")
                    .imageScale(.small)
            }

            Text(changePillText(change, isZero: isZero))
                .monospacedDigit()
        }
        .font(.caption.weight(.semibold))
        .foregroundColor(colour)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            Capsule()
                .fill(colour.opacity(0.14))
        )
        .overlay(
            Capsule()
                .stroke(colour.opacity(0.22), lineWidth: 0.5)
        )
        .accessibilityLabel(changeAccessibilityText(change))
    }

    private func changePillText(_ change: (absolute: Double, percent: Double), isZero: Bool) -> String {
        if isZero {
            return "0.00%"
        }
        let sign = change.percent > 0 ? "+" : ""
        return "\(sign)\(String(format: "%.2f", change.percent))%"
    }

    private func changeAccessibilityText(_ change: (absolute: Double, percent: Double)) -> String {
        if abs(change.percent) < Self.changeZeroThreshold {
            return "unchanged over the selected period"
        }
        let direction = change.percent > 0 ? "up" : "down"
        return "\(direction) \(String(format: "%.2f", abs(change.percent))) percent over the selected period"
    }

    private var timeframeSelector: some View {
        Picker("Rate history timeframe", selection: $selectedRange) {
            ForEach(HistoricalTimeframe.allCases) { timeframe in
                Text(timeframe.rawValue)
                    .tag(timeframe)
                    .accessibilityLabel(timeframe.accessibilityLabel)
            }
        }
        .pickerStyle(.segmented)
        .accessibilityLabel("Rate history timeframe")
    }

    @ViewBuilder
    private var chartContent: some View {
        switch viewModel.loadState {
        case .loading:
            ProgressView()
                .tint(.white)
                .frame(height: 180)
                .frame(maxWidth: .infinity)
                .accessibilityLabel("Loading rate history")
        case .unsupported:
            emptyState(
                title: "Rate history isn't available for this pair yet.",
                detail: "Historical ECB rates cover major currencies such as GBP, EUR, USD and JPY."
            )
        case .unavailable:
            emptyState(
                title: "Couldn't load rate history.",
                detail: "Check your connection, then try again.",
                showsRetry: true
            )
        case .loaded:
            VStack(alignment: .leading, spacing: 10) {
                ratePulseLine
                CurrencyLineChart(
                    rates: viewModel.rates,
                    selectedRate: $selectedRate,
                    highRate: viewModel.highRate,
                    lowRate: viewModel.lowRate,
                    timeframe: selectedRange
                )
            }
            .animation(
                .easeOut(duration: reduceMotion ? 0.15 : 0.2),
                value: viewModel.ratePulseSnapshot != nil
            )
        }
    }

    @ViewBuilder
    private var ratePulseLine: some View {
        if let snapshot = viewModel.ratePulseSnapshot {
            RatePulseBadgeView(snapshot: snapshot)
                .transition(.opacity)
        }
    }

    private func emptyState(title: String, detail: String, showsRetry: Bool = false) -> some View {
        VStack(spacing: 10) {
            Image(systemName: "chart.line.flattrend.xyaxis")
                .font(.title3.weight(.light))
                .foregroundColor(Color.white.opacity(0.45))
                .accessibilityHidden(true)

            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)

            Text(detail)
                .font(.caption)
                .foregroundColor(Color.white.opacity(0.55))
                .multilineTextAlignment(.center)

            if showsRetry {
                Button {
                    Task { await viewModel.fetchRates(for: selectedRange) }
                } label: {
                    Text("Try again")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .background(
                            Capsule()
                                .fill(TiloPurpleCTA.gradient)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Try again")
            }
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 180)
        .padding(.vertical, 8)
        .accessibilityElement(children: .contain)
    }

    private static let changeZeroThreshold = 0.005
    private static let gbLocale = Locale(identifier: "en_GB")

    private static let longDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = gbLocale
        formatter.dateFormat = "d MMM yyyy"
        return formatter
    }()

    static func formatRate(_ rate: Double) -> String {
        let digits = abs(rate) >= 100 ? 2 : 4
        return rate.formatted(
            .number
                .precision(.fractionLength(digits))
                .locale(gbLocale)
        )
    }

    static func formatLongDate(_ date: Date) -> String {
        longDateFormatter.string(from: date)
    }
}

// MARK: - Chart
struct CurrencyLineChart: View {
    let rates: [ExchangeRate]
    @Binding var selectedRate: ExchangeRate?
    let highRate: Double
    let lowRate: Double
    let timeframe: HistoricalTimeframe

    @State private var rawSelectedDate: Date?

    private var yDomain: ClosedRange<Double> {
        let padding = max((highRate - lowRate) * 0.08, highRate * 0.002)
        let lower = max(lowRate - padding, 0)
        let upper = highRate + padding
        if lower >= upper {
            return (lowRate * 0.99)...(highRate * 1.01 + 0.0001)
        }
        return lower...upper
    }

    var body: some View {
        Chart {
            ForEach(rates) { rate in
                AreaMark(
                    x: .value("Date", rate.date),
                    yStart: .value("Low", yDomain.lowerBound),
                    yEnd: .value("Rate", rate.rate)
                )
                .foregroundStyle(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.22),
                            Color.white.opacity(0.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .interpolationMethod(.catmullRom)

                LineMark(
                    x: .value("Date", rate.date),
                    y: .value("Rate", rate.rate)
                )
                .interpolationMethod(.catmullRom)
                .foregroundStyle(Color.white.opacity(0.92))
                .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }

            if let selected = selectedRate ?? rates.last {
                RuleMark(x: .value("Date", selected.date))
                    .foregroundStyle(Color.white.opacity(selectedRate == nil ? 0.0 : 0.28))
                    .lineStyle(StrokeStyle(lineWidth: 1))

                PointMark(
                    x: .value("Date", selected.date),
                    y: .value("Rate", selected.rate)
                )
                .symbol {
                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.28))
                            .frame(width: 22, height: 22)
                        Circle()
                            .fill(Color.white)
                            .frame(width: 8, height: 8)
                    }
                }
            }
        }
        .chartYScale(domain: yDomain)
        .chartXSelection(value: $rawSelectedDate)
        .chartYAxis {
            AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { value in
                AxisGridLine()
                    .foregroundStyle(Color.white.opacity(0.08))
                AxisValueLabel {
                    if let rate = value.as(Double.self) {
                        Text(Self.axisRateLabel(rate))
                            .foregroundStyle(Color.white.opacity(0.45))
                            .font(.caption2)
                            .monospacedDigit()
                    }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: xAxisDates) { value in
                AxisGridLine()
                    .foregroundStyle(Color.clear)
                AxisValueLabel {
                    if let date = value.as(Date.self) {
                        Text(axisDateLabel(date))
                            .foregroundStyle(Color.white.opacity(0.45))
                            .font(.caption2)
                    }
                }
            }
        }
        .frame(height: 180)
        .chartPlotStyle { plotArea in
            plotArea.background(Color.clear)
        }
        .onChange(of: rawSelectedDate) { _, newDate in
            snapSelection(to: newDate)
        }
        .onChange(of: rates) { _, _ in
            rawSelectedDate = nil
            selectedRate = nil
        }
        .accessibilityLabel(chartAccessibilityLabel)
    }

    private var xAxisDates: [Date] {
        [rates.first?.date, rates.last?.date].compactMap { $0 }
    }

    private var chartAccessibilityLabel: String {
        let high = CurrencyChartView.formatRate(highRate)
        let low = CurrencyChartView.formatRate(lowRate)
        return "Exchange rate chart for the past \(timeframe.accessibilityLabel.lowercased()). High \(high), low \(low)."
    }

    private func snapSelection(to date: Date?) {
        guard let date else {
            selectedRate = nil
            return
        }

        selectedRate = rates.min(by: {
            abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date))
        })
    }

    private static func axisRateLabel(_ rate: Double) -> String {
        CurrencyChartView.formatRate(rate)
    }

    private func axisDateLabel(_ date: Date) -> String {
        switch timeframe {
        case .oneWeek, .oneMonth:
            return Self.shortDateFormatter.string(from: date)
        case .threeMonths, .oneYear:
            return Self.monthYearFormatter.string(from: date)
        }
    }

    private static let gbLocale = Locale(identifier: "en_GB")

    private static let shortDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = gbLocale
        formatter.dateFormat = "d MMM"
        return formatter
    }()

    private static let monthYearFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = gbLocale
        formatter.dateFormat = "MMM yyyy"
        return formatter
    }()
}

#Preview(traits: .sizeThatFitsLayout) {
    CurrencyChartView(fromCurrency: "GBP", toCurrency: "EUR")
        .preferredColorScheme(.dark)
        .frame(width: 375, height: 320)
        .padding()
        .background(Color("grey800"))
}
