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

    private var fromCurrency: String
    private var toCurrency: String
    private let exchangeService = ExchangeRateService.shared

    init(fromCurrency: String, toCurrency: String) {
        self.fromCurrency = fromCurrency
        self.toCurrency = toCurrency
    }

    func fetchRates(for timeframe: HistoricalTimeframe) async {
        loadState = rates.isEmpty ? .loading : loadState
        debugLog("📊 ViewModel fetchRates: \(fromCurrency) → \(toCurrency) \(timeframe.rawValue)")

        let outcome = await exchangeService.fetchHistoricalRates(
            from: fromCurrency,
            to: toCurrency,
            timeframe: timeframe
        )

        switch outcome {
        case .rates(let historicalData):
            rates = historicalData.map { ExchangeRate(date: $0.date, rate: $0.rate) }
            lastUpdated = historicalData.last?.date
            loadState = rates.count >= 2 ? .loaded : .unavailable
            debugLog("📊 Chart updated with \(rates.count) real points")
        case .unsupportedPair:
            rates = []
            lastUpdated = nil
            loadState = .unsupported
        case .unavailable:
            if rates.isEmpty {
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

    var startRate: Double {
        rates.first?.rate ?? 0.0
    }

    func periodChange(to selected: ExchangeRate?) -> (absolute: Double, percent: Double)? {
        guard let first = rates.first else { return nil }
        let endRate = selected?.rate ?? rates.last?.rate
        guard let endRate, first.rate != 0 else { return nil }
        let absolute = endRate - first.rate
        let percent = (absolute / first.rate) * 100
        return (absolute, percent)
    }

    func updateCurrencies(from: String, to: String) {
        self.fromCurrency = from
        self.toCurrency = to
        rates = []
        lastUpdated = nil
        loadState = .loading
    }
}

// MARK: - View
struct CurrencyChartView: View {
    @State private var fromCurrencyCode: String
    @State private var toCurrencyCode: String
    @State private var selectedRange: HistoricalTimeframe = .oneMonth
    @State private var selectedRate: ExchangeRate? = nil
    @State private var entitlements = ProEntitlementManager.shared
    @StateObject private var viewModel: CurrencyChartViewModel

    init(fromCurrency: String, toCurrency: String) {
        debugLog("🔄 CurrencyChartView init: \(fromCurrency) → \(toCurrency)")
        self._fromCurrencyCode = State(initialValue: fromCurrency)
        self._toCurrencyCode = State(initialValue: toCurrency)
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
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .task {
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
        .onChange(of: selectedRange) { _, newValue in
            selectedRate = nil
            Task {
                await viewModel.fetchRates(for: newValue)
            }
        }
        .onChange(of: fromCurrencyCode) { _, newValue in
            viewModel.updateCurrencies(from: newValue, to: toCurrencyCode)
            selectedRate = nil
            Task {
                await viewModel.fetchRates(for: selectedRange)
            }
        }
        .onChange(of: toCurrencyCode) { _, newValue in
            viewModel.updateCurrencies(from: fromCurrencyCode, to: newValue)
            selectedRate = nil
            Task {
                await viewModel.fetchRates(for: selectedRange)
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
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(headerRateText)
                    .font(.title3.weight(.semibold))
                    .foregroundColor(Color("grey100"))
                    .monospacedDigit()
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)

                Spacer(minLength: 8)

                if viewModel.loadState == .loaded, let change = viewModel.periodChange(to: selectedRate) {
                    changePill(change)
                }
            }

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

    private var headerRateText: String {
        let rate = selectedRate?.rate ?? viewModel.currentRate
        guard rate > 0 else {
            return "1 \(fromCurrencyCode) = — \(toCurrencyCode)"
        }
        return "1 \(fromCurrencyCode) = \(formatRate(rate)) \(toCurrencyCode)"
    }

    private var headerDateText: String {
        if let selected = selectedRate {
            return formatLongDate(selected.date)
        }
        if let last = viewModel.rates.last?.date {
            return formatLongDate(last)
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
        let isPositive = change.percent > 0.0005
        let isNegative = change.percent < -0.0005
        let colour: Color = {
            if isPositive { return Color(red: 0.35, green: 0.82, blue: 0.52) }
            if isNegative { return Color(red: 0.95, green: 0.42, blue: 0.42) }
            return Color.white.opacity(0.7)
        }()

        return Text(changePillText(change))
            .font(.caption.weight(.semibold))
            .monospacedDigit()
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

    private func changePillText(_ change: (absolute: Double, percent: Double)) -> String {
        let sign = change.percent > 0 ? "+" : ""
        return "\(sign)\(String(format: "%.1f", change.percent))%"
    }

    private func changeAccessibilityText(_ change: (absolute: Double, percent: Double)) -> String {
        let direction: String
        if change.percent > 0.0005 {
            direction = "up"
        } else if change.percent < -0.0005 {
            direction = "down"
        } else {
            direction = "unchanged"
        }
        return "\(direction) \(String(format: "%.1f", abs(change.percent))) percent over the selected period"
    }

    private var timeframeSelector: some View {
        HStack(spacing: 4) {
            ForEach(HistoricalTimeframe.allCases) { timeframe in
                Button {
                    selectedRange = timeframe
                } label: {
                    Text(timeframe.rawValue)
                        .font(.caption.weight(.semibold))
                        .foregroundColor(selectedRange == timeframe ? .white : Color.white.opacity(0.55))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .background(
                            Capsule()
                                .fill(selectedRange == timeframe ? Color.white.opacity(0.16) : Color.clear)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(timeframe.accessibilityLabel)
                .accessibilityAddTraits(selectedRange == timeframe ? .isSelected : [])
            }
        }
        .padding(4)
        .background(
            Capsule()
                .glassEffect(in: .capsule)
        )
        .overlay(
            Capsule()
                .stroke(Color.white.opacity(0.12), lineWidth: 0.5)
        )
        .accessibilityElement(children: .contain)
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
            CurrencyLineChart(
                rates: viewModel.rates,
                selectedRate: $selectedRate,
                highRate: viewModel.highRate,
                lowRate: viewModel.lowRate,
                timeframe: selectedRange
            )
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
                        .padding(.vertical, 7)
                        .background(
                            Capsule()
                                .fill(Color("primary500").opacity(0.6))
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Try again")
            }
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 180)
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }

    private func formatRate(_ rate: Double) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 4
        formatter.maximumFractionDigits = 4
        return formatter.string(from: NSNumber(value: rate)) ?? String(format: "%.4f", rate)
    }

    private func formatLongDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.dateFormat = "d MMM yyyy"
        return formatter.string(from: date)
    }
}

// MARK: - Chart
struct CurrencyLineChart: View {
    let rates: [ExchangeRate]
    @Binding var selectedRate: ExchangeRate?
    let highRate: Double
    let lowRate: Double
    let timeframe: HistoricalTimeframe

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
        VStack(alignment: .leading, spacing: 8) {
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
            .chartYAxis {
                AxisMarks(position: .trailing, values: .automatic(desiredCount: 3)) { value in
                    AxisGridLine()
                        .foregroundStyle(Color.white.opacity(0.08))
                    AxisValueLabel {
                        if let rate = value.as(Double.self) {
                            Text(axisRateLabel(rate))
                                .foregroundStyle(Color.white.opacity(0.45))
                                .font(.caption2)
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
            .chartOverlay { proxy in
                GeometryReader { geometry in
                    Rectangle()
                        .fill(Color.clear)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { drag in
                                    guard let plotFrame = proxy.plotFrame else { return }
                                    let x = drag.location.x - geometry[plotFrame].origin.x
                                    guard x >= 0, x <= geometry[plotFrame].width else { return }
                                    if let date = proxy.value(atX: x, as: Date.self),
                                       let closest = rates.min(by: {
                                           abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date))
                                       }) {
                                        selectedRate = closest
                                    }
                                }
                                .onEnded { _ in
                                    selectedRate = nil
                                }
                        )
                }
            }
            .frame(height: 180)
            .chartPlotStyle { plotArea in
                plotArea.background(Color.clear)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(chartAccessibilityLabel)
        .accessibilityHint("Drag horizontally to explore rates on different dates")
    }

    private var xAxisDates: [Date] {
        [rates.first?.date, rates.last?.date].compactMap { $0 }
    }

    private var chartAccessibilityLabel: String {
        let high = String(format: "%.4f", highRate)
        let low = String(format: "%.4f", lowRate)
        return "Exchange rate chart for the past \(timeframe.accessibilityLabel.lowercased()). High \(high), low \(low)."
    }

    private func axisRateLabel(_ rate: Double) -> String {
        if rate >= 100 {
            return String(format: "%.1f", rate)
        }
        return String(format: "%.3f", rate)
    }

    private func axisDateLabel(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        switch timeframe {
        case .oneWeek, .oneMonth:
            formatter.dateFormat = "d MMM"
        case .threeMonths, .oneYear:
            formatter.dateFormat = "MMM yyyy"
        }
        return formatter.string(from: date)
    }
}

#Preview(traits: .sizeThatFitsLayout) {
    CurrencyChartView(fromCurrency: "GBP", toCurrency: "EUR")
        .preferredColorScheme(.dark)
        .frame(width: 375, height: 320)
        .padding()
        .background(Color("grey800"))
}
