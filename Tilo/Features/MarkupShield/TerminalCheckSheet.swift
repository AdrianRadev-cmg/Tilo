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
    @State private var lastTrackedEvaluationKey: String?
    @State private var showCustomFeeClampCue = false
    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case localAmount
        case terminalQuote
        case customFee
    }

    private enum VerdictCategory: Equatable {
        case payInLocal
        case fairRate
        case terminalCheaper
        case unavailable
    }

    private let mint = Color(red: 124 / 255, green: 199 / 255, blue: 164 / 255)
    private let markupAccent = Color(red: 0.89, green: 0.58, blue: 0.38)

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

    private var verdictCategory: VerdictCategory {
        switch evaluation.verdict {
        case .payInLocal:
            return .payInLocal
        case .fairRate:
            return .fairRate
        case .terminalCheaper:
            return .terminalCheaper
        case .unavailable:
            return .unavailable
        }
    }

    private var verdictAnimation: Animation {
        reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.36, dampingFraction: 0.86)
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
                            feePresetBar
                            terminalCheckCard
                            verdictCard
                            includeFeeToggle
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
        .sensoryFeedback(.selection, trigger: verdictCategory)
        .onAppear {
            seedFields()
        }
        .task {
            await refreshRate()
        }
        .onChange(of: focusedField) { oldValue, newValue in
            if oldValue != nil && newValue == nil {
                commitCustomFeeIfNeeded()
                trackEvaluationIfNeeded()
            }
        }
        .onChange(of: settings.preset) { oldValue, newValue in
            guard oldValue != newValue else { return }
            Analytics.shared.trackCardFeePresetChanged(
                preset: newValue.rawValue,
                feePercent: settings.feePercent
            )
        }
        .onDisappear {
            trackEvaluationIfNeeded()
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

    // MARK: - Fee presets

    private var feePresetBar: some View {
        VStack(alignment: .leading, spacing: 10) {
            presetPicker

            if settings.preset == .custom {
                customFeeField
            }
        }
        .padding(12)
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
            Text(preset.selectorTitle)
                .font(.caption.weight(.semibold).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 44)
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
            Text("Custom card fee (%)")
                .font(.caption)
                .foregroundColor(.white.opacity(0.62))

            HStack(spacing: 8) {
                TextField("0", text: $customFeeText)
                    .keyboardType(.decimalPad)
                    .focused($focusedField, equals: .customFee)
                    .font(.title3.weight(.semibold).monospacedDigit())
                    .foregroundColor(.white)
                    .frame(minHeight: 44)
                    .accessibilityLabel("Custom card fee (%)")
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

            if showCustomFeeClampCue {
                Text("0–25% max")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.55))
                    .accessibilityLabel("Custom fee is limited to 0 to 25 percent")
            }
        }
        .onChange(of: customFeeText) { _, newValue in
            guard focusedField == .customFee else { return }
            applyCustomFeeText(newValue)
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
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .background(glassCard)
        .accessibilityHint("When on, Convert applies your card fee to the shown amount")
    }

    // MARK: - Terminal check

    private var terminalCheckCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("ATM or card terminal")
                .font(.headline)
                .foregroundColor(.white)

            amountField(
                title: "Amount in \(localCode)",
                text: $localAmountText,
                field: .localAmount,
                currencyCode: localCode,
                accessibilityLabel: "Local amount in \(localCode)"
            )

            amountField(
                title: "Terminal's quote in \(homeCode)",
                text: $terminalQuoteText,
                field: .terminalQuote,
                currencyCode: homeCode,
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
        currencyCode: String,
        accessibilityLabel: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption)
                .foregroundColor(.white.opacity(0.62))

            HStack(spacing: 8) {
                Text(MarkupShieldFormat.currencySymbol(for: currencyCode))
                    .font(.title3.weight(.semibold))
                    .foregroundColor(.white.opacity(0.72))
                    .accessibilityHidden(true)

                TextField(MarkupShieldFormat.placeholder(for: currencyCode), text: text)
                    .keyboardType(.decimalPad)
                    .focused($focusedField, equals: field)
                    .font(.title3.weight(.semibold).monospacedDigit())
                    .foregroundColor(.white)
                    .frame(minHeight: 44)
                    .accessibilityLabel(accessibilityLabel)

                Text(currencyCode)
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundColor(.white.opacity(0.55))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 12)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.white.opacity(0.08))
            )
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
            Text("Mid-market · 1 \(localCode) = \(MarkupShieldFormat.exchangeRate(midMarketRate)) \(homeCode)")
                .font(.caption.monospacedDigit())
                .foregroundColor(.white.opacity(0.62))
                .accessibilityLabel("Mid-market rate, 1 \(localCode) equals \(MarkupShieldFormat.exchangeRate(midMarketRate)) \(homeCode)")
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
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: verdictSymbol)
                    .font(.title3.weight(.semibold))
                    .foregroundColor(verdictAccent)
                    .accessibilityHidden(true)

                Text(verdictHeadline)
                    .font(.title3.weight(.bold))
                    .foregroundColor(verdictAccent)
                    .fixedSize(horizontal: false, vertical: true)
                    .modifier(NumericTextTransition(enabled: !reduceMotion, value: verdictHeadline))
            }
            .accessibilityElement(children: .combine)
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
                        value: hiddenMarkupCopy,
                        valueColor: hiddenMarkupColor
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

    private var verdictSymbol: String {
        switch evaluation.verdict {
        case .payInLocal:
            return "checkmark.shield.fill"
        case .fairRate:
            return "equal.circle.fill"
        case .terminalCheaper:
            return "exclamationmark.triangle.fill"
        case .unavailable:
            return "shield.lefthalf.filled"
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

    private var hiddenMarkupColor: Color {
        abs(evaluation.markupPercentVsCard) >= 3 ? markupAccent : .white
    }

    private func breakdownRow(title: String, value: String, valueColor: Color = .white) -> some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.62))
                    Text(value)
                        .font(.subheadline.monospacedDigit())
                        .foregroundColor(valueColor)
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
                        .foregroundColor(valueColor)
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
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(Color.white.opacity(0.14), lineWidth: 0.5)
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

    private func applyCustomFeeText(_ newValue: String) {
        let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            settings.setCustomPercent(0)
            showCustomFeeClampCue = false
            return
        }
        guard let parsed = MarkupShieldFormat.parseAmount(trimmed) else { return }
        let clamped = MarkupShieldCalculator.clampFeePercent(parsed)
        settings.setCustomPercent(clamped)
        showCustomFeeClampCue = parsed > MarkupShieldCalculator.maximumFeePercent
            || parsed < MarkupShieldCalculator.minimumFeePercent
    }

    private func commitCustomFeeIfNeeded() {
        applyCustomFeeText(customFeeText)
        customFeeText = MarkupShieldFormat.compactPercent(settings.customPercent)
            .replacingOccurrences(of: "%", with: "")
        if settings.customPercent < MarkupShieldCalculator.maximumFeePercent {
            showCustomFeeClampCue = false
        }
    }

    private func commitFocusedField() {
        if focusedField == .customFee {
            commitCustomFeeIfNeeded()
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
        trackEvaluationIfNeeded()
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
