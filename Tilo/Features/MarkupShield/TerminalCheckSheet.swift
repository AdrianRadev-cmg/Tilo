//
//  TerminalCheckSheet.swift
//  Tilo
//
//  Liquid Glass Terminal Check sheet: card-fee presets and ATM / DCC verdict.
//

import SwiftUI

struct TerminalCheckSheet: View {
    let homeCode: String
    let localCode: String
    let initialLocalAmount: Double
    let initialMidMarketRate: Double
    var onClose: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var settings = CardFeeSettings.shared
    @State private var localAmountText = ""
    @State private var terminalQuoteText = ""
    @State private var customFeeText = ""
    @State private var midMarketRate: Double = 0
    @State private var isLoadingRate = false
    @State private var verdictTick = 0
    @State private var lastTrackedEvaluationKey: String?
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case localAmount
        case terminalQuote
        case customFee
    }

    private let mint = Color(red: 124 / 255, green: 199 / 255, blue: 164 / 255)

    private var localAmount: Double {
        MarkupShieldFormat.parseAmount(localAmountText) ?? 0
    }

    private var terminalQuote: Double {
        MarkupShieldFormat.parseAmount(terminalQuoteText) ?? 0
    }

    private var evaluation: MarkupShieldEvaluation {
        MarkupShieldCalculator.evaluate(
            localAmount: localAmount,
            midMarketRate: midMarketRate,
            cardFeePercent: settings.feePercent,
            terminalHomeQuote: terminalQuote
        )
    }

    private var verdictAnimation: Animation? {
        reduceMotion ? nil : .spring(response: 0.36, dampingFraction: 0.86)
    }

    private var includeFeeBinding: Binding<Bool> {
        Binding(
            get: { settings.includeFeeInMainConverter },
            set: { settings.includeFeeInMainConverter = $0 }
        )
    }

    var body: some View {
        NavigationStack {
            ZStack {
                canvas
                VStack(spacing: 16) {
                    topBar
                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 16) {
                            feeSelectorCard
                            terminalCheckCard
                            verdictCard
                        }
                        .padding(.bottom, 12)
                    }
                    .scrollDismissesKeyboard(.interactively)
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 16)
            }
            .toolbar(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") {
                        commitFocusedField()
                        focusedField = nil
                    }
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityLabel("Done")
                    .accessibilityHint("Double tap to dismiss the keyboard")
                }
            }
        }
        .preferredColorScheme(.dark)
        .environment(\.locale, MarkupShieldFormat.locale)
        .accessibilityAddTraits(.isModal)
        .sensoryFeedback(.selection, trigger: verdictTick)
        .onAppear {
            seedFields()
        }
        .task {
            await refreshRate()
        }
        .onChange(of: evaluation.verdict) { _, _ in
            verdictTick += 1
            trackEvaluationIfNeeded()
        }
        .onChange(of: settings.preset) { oldValue, newValue in
            guard oldValue != newValue else { return }
            Analytics.shared.trackCardFeePresetChanged(
                preset: newValue.rawValue,
                feePercent: settings.feePercent
            )
        }
        .transaction { transaction in
            if reduceMotion {
                transaction.animation = nil
            }
        }
    }

    // MARK: - Canvas

    private var canvas: some View {
        LinearGradient(
            gradient: Gradient(stops: [
                Gradient.Stop(color: Color(red: 0.18, green: 0.09, blue: 0.38), location: 0.00),
                Gradient.Stop(color: Color(red: 0.21, green: 0.10, blue: 0.42), location: 0.06),
                Gradient.Stop(color: Color(red: 0.24, green: 0.11, blue: 0.48), location: 0.09),
                Gradient.Stop(color: Color(red: 0.13, green: 0.05, blue: 0.26), location: 0.38),
                Gradient.Stop(color: Color(red: 0.08, green: 0.03, blue: 0.15), location: 1.00)
            ]),
            startPoint: .topTrailing,
            endPoint: .bottomLeading
        )
        .overlay(Color.black.opacity(0.30))
        .ignoresSafeArea()
    }

    // MARK: - Chrome

    private var topBar: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text("TERMINAL CHECK")
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(1.1)
                    .foregroundColor(.white.opacity(0.55))
                    .accessibilityAddTraits(.isHeader)

                Text("Markup Shield")
                    .font(.title.bold())
                    .foregroundColor(.white)
                    .accessibilityAddTraits(.isHeader)
            }

            Spacer(minLength: 8)

            Button {
                close()
            } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .foregroundColor(.white)
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
                    .background(glassCircle)
            }
            .buttonStyle(TiloPressableButtonStyle())
            .accessibilityLabel("Close Markup Shield")
            .accessibilityHint("Double tap to return to the converter")
        }
    }

    // MARK: - Fee selector

    private var feeSelectorCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Your card fee")
                .font(.headline)
                .foregroundColor(.white)

            Text("Tilo uses this fee when it compares a terminal quote with paying in local currency.")
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.68))
                .fixedSize(horizontal: false, vertical: true)

            presetPicker

            if settings.preset == .custom {
                customFeeField
            }

            includeFeeToggle
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(glassCard)
    }

    @ViewBuilder
    private var presetPicker: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: 8) {
                ForEach(CardFeePreset.allCases) { preset in
                    presetButton(preset)
                }
            }
        } else {
            HStack(spacing: 8) {
                ForEach(CardFeePreset.allCases) { preset in
                    presetButton(preset)
                }
            }
        }
    }

    private func presetButton(_ preset: CardFeePreset) -> some View {
        let selected = settings.preset == preset
        return Button {
            settings.selectPreset(preset)
            if preset == .custom {
                focusedField = .customFee
            }
        } label: {
            VStack(spacing: 2) {
                Text(preset.shortLabel)
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                Text(preset.detailLabel)
                    .font(.caption2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 44)
            .padding(.vertical, 8)
            .background {
                if selected {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(TiloPurpleCTA.gradient)
                } else {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.white.opacity(0.08))
                }
            }
        }
        .buttonStyle(TiloPressableButtonStyle())
        .accessibilityLabel(preset.selectorTitle)
        .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
        .accessibilityHint("Double tap to use this card fee")
    }

    private var customFeeField: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Custom fee percent")
                .font(.caption)
                .foregroundColor(.white.opacity(0.62))

            HStack(spacing: 8) {
                TextField("0.0", text: $customFeeText)
                    .keyboardType(.decimalPad)
                    .focused($focusedField, equals: .customFee)
                    .font(.title3.weight(.semibold).monospacedDigit())
                    .foregroundColor(.white)
                    .frame(minHeight: 44)
                    .accessibilityLabel("Custom card fee percent")
                    .accessibilityHint("Enter a fee from 0 to 25 percent")

                Text("%")
                    .font(.title3.weight(.semibold))
                    .foregroundColor(.white.opacity(0.7))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 12)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.white.opacity(0.08))
            )
        }
        .onChange(of: customFeeText) { _, newValue in
            guard focusedField == .customFee else { return }
            if let parsed = MarkupShieldFormat.parseAmount(newValue),
               parsed >= MarkupShieldCalculator.minimumFeePercent,
               parsed <= MarkupShieldCalculator.maximumFeePercent {
                settings.setCustomPercent(parsed)
            }
        }
    }

    private var includeFeeToggle: some View {
        Toggle(isOn: includeFeeBinding) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Include fee in main converter")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.white)
                Text("Shows a quiet fee pill and adjusts the converted amount.")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.62))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .tint(TiloPurpleCTA.solid)
        .frame(minHeight: 44)
        .accessibilityHint("When on, Convert applies your card fee to the shown amount")
    }

    // MARK: - Terminal check

    private var terminalCheckCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("ATM or card terminal")
                .font(.headline)
                .foregroundColor(.white)

            Text("Enter the local amount and the home-currency quote the machine is offering.")
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.68))
                .fixedSize(horizontal: false, vertical: true)

            amountField(
                title: "Amount in \(localCode)",
                text: $localAmountText,
                field: .localAmount,
                accessibilityLabel: "Local amount in \(localCode)"
            )

            amountField(
                title: "Terminal's quote in \(homeCode)",
                text: $terminalQuoteText,
                field: .terminalQuote,
                accessibilityLabel: "Terminal quote in \(homeCode)"
            )

            rateStatus
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(glassCard)
    }

    private func amountField(
        title: String,
        text: Binding<String>,
        field: Field,
        accessibilityLabel: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundColor(.white.opacity(0.62))

            TextField("0.00", text: text)
                .keyboardType(.decimalPad)
                .focused($focusedField, equals: field)
                .font(.title3.weight(.semibold).monospacedDigit())
                .foregroundColor(.white)
                .frame(minHeight: 44)
                .padding(.horizontal, 12)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.white.opacity(0.08))
                )
                .accessibilityLabel(accessibilityLabel)
        }
    }

    @ViewBuilder
    private var rateStatus: some View {
        if isLoadingRate && midMarketRate <= 0 {
            HStack(spacing: 8) {
                ProgressView()
                    .tint(.white)
                Text("Fetching mid-market rate…")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.62))
            }
            .frame(minHeight: 44)
        } else if midMarketRate > 0 {
            Text("Mid-market · 1 \(localCode) = \(MarkupShieldFormat.plainAmount(midMarketRate, currencyCode: homeCode)) \(homeCode)")
                .font(.caption.monospacedDigit())
                .foregroundColor(.white.opacity(0.62))
                .accessibilityLabel("Mid-market rate, 1 \(localCode) equals \(MarkupShieldFormat.amount(midMarketRate, currencyCode: homeCode))")
        } else {
            Text("Mid-market rate unavailable. Check your connection and try again.")
                .font(.caption)
                .foregroundColor(.white.opacity(0.62))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Verdict

    private var verdictCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(verdictHeadline)
                .font(.title3.weight(.bold))
                .foregroundColor(verdictAccent)
                .fixedSize(horizontal: false, vertical: true)
                .modifier(NumericTextTransition(enabled: !reduceMotion, value: verdictHeadline))
                .accessibilityAddTraits(.isHeader)

            if evaluation.isValid {
                VStack(spacing: 0) {
                    breakdownRow(
                        title: "Mid-market",
                        value: MarkupShieldFormat.amount(evaluation.midMarketHomeCost, currencyCode: homeCode)
                    )
                    hairline
                    breakdownRow(
                        title: "Your card (\(settings.presetSummary))",
                        value: MarkupShieldFormat.amount(evaluation.yourCardHomeCost, currencyCode: homeCode)
                    )
                    hairline
                    breakdownRow(
                        title: "Terminal quote",
                        value: MarkupShieldFormat.amount(evaluation.terminalHomeQuote, currencyCode: homeCode)
                    )
                    hairline
                    breakdownRow(
                        title: "Hidden markup",
                        value: hiddenMarkupCopy
                    )
                }
            } else {
                Text(emptyVerdictCopy)
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.62))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(glassCard)
        .animation(verdictAnimation, value: verdictHeadline)
        .accessibilityElement(children: .contain)
    }

    private var verdictHeadline: String {
        switch evaluation.verdict {
        case .payInLocal(let savings, _):
            return "Pay in \(localCode) — save \(MarkupShieldFormat.amount(savings, currencyCode: homeCode))"
        case .fairRate:
            return "Fair rate"
        case .terminalCheaper(let savings):
            return "Terminal quote is cheaper by \(MarkupShieldFormat.amount(savings, currencyCode: homeCode))"
        case .unavailable:
            return "Check the terminal quote"
        }
    }

    private var verdictAccent: Color {
        switch evaluation.verdict {
        case .payInLocal:
            return mint
        case .fairRate, .terminalCheaper, .unavailable:
            return .white
        }
    }

    private var emptyVerdictCopy: String {
        if localAmount <= 0 {
            return "Enter the local amount shown on the terminal."
        }
        if midMarketRate <= 0 {
            return "Tilo needs a mid-market rate before it can judge the quote."
        }
        if terminalQuote <= 0 {
            return "Enter the terminal's quote in \(homeCode) to see whether to pay in \(localCode)."
        }
        return "Enter a valid amount and quote to compare."
    }

    private var hiddenMarkupCopy: String {
        let amount = MarkupShieldFormat.amount(abs(evaluation.terminalMarkupAmount), currencyCode: homeCode)
        let percent = MarkupShieldFormat.signedPercent(evaluation.markupPercentVsCard)
        if evaluation.terminalMarkupAmount > 0.004 {
            return "\(amount) · \(percent)"
        }
        if evaluation.terminalMarkupAmount < -0.004 {
            return "−\(amount) · \(percent)"
        }
        return "\(MarkupShieldFormat.amount(0, currencyCode: homeCode)) · \(percent)"
    }

    private func breakdownRow(title: String, value: String) -> some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.62))
                    Text(value)
                        .font(.subheadline.monospacedDigit())
                        .foregroundColor(.white)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(alignment: .firstTextBaseline) {
                    Text(title)
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.62))
                    Spacer(minLength: 8)
                    Text(value)
                        .font(.subheadline.monospacedDigit())
                        .foregroundColor(.white)
                        .multilineTextAlignment(.trailing)
                }
            }
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }

    private var hairline: some View {
        Rectangle()
            .fill(Color.white.opacity(0.10))
            .frame(height: 0.5)
    }

    // MARK: - Glass

    private var glassCard: some View {
        Color.clear
            .glassEffect(
                .regular.tint(Color.white.opacity(0.10)),
                in: .rect(cornerRadius: 20)
            )
            .shadow(color: Color.black.opacity(0.22), radius: 10, x: 0, y: 4)
    }

    private var glassCircle: some View {
        Color.clear
            .glassEffect(
                .regular.tint(Color.white.opacity(0.12)),
                in: .circle
            )
    }

    // MARK: - Actions

    private func seedFields() {
        if initialLocalAmount > 0 {
            localAmountText = MarkupShieldFormat.plainAmount(initialLocalAmount, currencyCode: localCode)
        }
        customFeeText = MarkupShieldFormat.compactPercent(settings.customPercent)
            .replacingOccurrences(of: "%", with: "")
        midMarketRate = initialMidMarketRate
    }

    private func commitFocusedField() {
        if focusedField == .customFee, let parsed = MarkupShieldFormat.parseAmount(customFeeText) {
            settings.setCustomPercent(parsed)
            customFeeText = MarkupShieldFormat.compactPercent(settings.customPercent)
                .replacingOccurrences(of: "%", with: "")
        }
        trackEvaluationIfNeeded()
    }

    private func refreshRate() async {
        isLoadingRate = true
        if localCode == homeCode {
            midMarketRate = 1
        } else if let rate = await ExchangeRateService.shared.getRate(from: localCode, to: homeCode) {
            midMarketRate = rate
        } else if initialMidMarketRate > 0 {
            midMarketRate = initialMidMarketRate
        }
        isLoadingRate = false
        trackEvaluationIfNeeded()
    }

    private func trackEvaluationIfNeeded() {
        guard evaluation.isValid else { return }
        let key = [
            localCode,
            homeCode,
            String(format: "%.4f", evaluation.localAmount),
            String(format: "%.4f", evaluation.terminalHomeQuote),
            String(format: "%.2f", evaluation.cardFeePercent),
            verdictAnalyticsName
        ].joined(separator: "|")
        guard key != lastTrackedEvaluationKey else { return }
        lastTrackedEvaluationKey = key
        Analytics.shared.trackTerminalCheckEvaluated(
            localCurrency: localCode,
            homeCurrency: homeCode,
            feePercent: evaluation.cardFeePercent,
            verdict: verdictAnalyticsName
        )
    }

    private var verdictAnalyticsName: String {
        switch evaluation.verdict {
        case .payInLocal:
            return "pay_in_local"
        case .fairRate:
            return "fair_rate"
        case .terminalCheaper:
            return "terminal_cheaper"
        case .unavailable:
            return "unavailable"
        }
    }

    private func close() {
        onClose()
        dismiss()
    }
}

private struct NumericTextTransition: ViewModifier {
    let enabled: Bool
    let value: String

    func body(content: Content) -> some View {
        if enabled {
            content
                .contentTransition(.numericText())
                .animation(.snappy, value: value)
        } else {
            content
        }
    }
}

#Preview {
    TerminalCheckSheet(
        homeCode: "GBP",
        localCode: "EUR",
        initialLocalAmount: 100,
        initialMidMarketRate: 0.86,
        onClose: {}
    )
}
