//
//  BanknoteStackView.swift
//  Tilo
//
//  Apple Wallet–style pocket banknote stack with live conversion and cash tally.
//

import PassKit
import SwiftUI

struct BanknoteStackView: View {
    let sourceCode: String
    let sourceName: String
    let sourceFlag: String
    let targetCode: String
    let targetName: String
    let targetFlag: String
    let initialRate: Double
    var onUseTotal: (Double, Currency) -> Void
    var onClose: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .title) private var noteHeight: CGFloat = 168
    @ScaledMetric(relativeTo: .body) private var peekHeight: CGFloat = 48

    @State private var selectedCurrency: Currency
    @State private var selectedNoteID: String?
    @State private var cashCounter = BanknoteCashCounter()
    @State private var convertedByNoteID: [String: Double] = [:]
    @State private var pairRate: Double
    @State private var rateUpdatedAt = Date()
    @State private var showCurrencySelector = false
    @State private var showWalletPreview = false
    @State private var walletPreviewState: WalletPassPreviewState = .comingSoon
    @State private var walletPass: PKPass?
    @State private var isSavingPass = false
    @State private var selectionTick = 0
    @State private var counterTick = 0
    @State private var didTrackOpen = false

    init(
        sourceCode: String,
        sourceName: String,
        sourceFlag: String,
        targetCode: String,
        targetName: String,
        targetFlag: String,
        initialRate: Double,
        onUseTotal: @escaping (Double, Currency) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.sourceCode = sourceCode
        self.sourceName = sourceName
        self.sourceFlag = sourceFlag
        self.targetCode = targetCode
        self.targetName = targetName
        self.targetFlag = targetFlag
        self.initialRate = initialRate
        self.onUseTotal = onUseTotal
        self.onClose = onClose
        _selectedCurrency = State(
            initialValue: Currency(code: sourceCode, name: sourceName, flag: sourceFlag)
        )
        _pairRate = State(initialValue: initialRate)
    }

    private var series: BanknoteSeries {
        BanknoteCatalog.series(for: selectedCurrency.code)
    }

    private var notes: [Banknote] {
        series.notes
    }

    private var selectedNote: Banknote? {
        notes.first { $0.id == selectedNoteID } ?? notes.last
    }

    private var stackAnimation: Animation? {
        reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.42, dampingFraction: 0.84)
    }

    private var collapsedNoteHeight: CGFloat {
        max(peekHeight, 48)
    }

    var body: some View {
        ZStack {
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

            VStack(spacing: 16) {
                topBar
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 16) {
                        headerCopy
                        noteStack
                        rateCaption
                    }
                    .padding(.bottom, 8)
                }
                cashBar
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 16)
        }
        .preferredColorScheme(.dark)
        .accessibilityAddTraits(.isModal)
        .sensoryFeedback(.selection, trigger: selectionTick)
        .sensoryFeedback(.selection, trigger: counterTick)
        .task {
            if !didTrackOpen {
                didTrackOpen = true
                Analytics.shared.trackBanknoteStackOpened(
                    fromCurrency: selectedCurrency.code,
                    toCurrency: targetCode
                )
            }
            if selectedNoteID == nil {
                selectedNoteID = notes.last?.id
            }
            await refreshRateAndConversions()
        }
        .onChange(of: selectedCurrency.code) { _, _ in
            cashCounter.clear()
            selectedNoteID = notes.last?.id
            Task { await refreshRateAndConversions() }
        }
        .sheet(isPresented: $showCurrencySelector) {
            CurrencySelector { currency in
                selectedCurrency = currency
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showWalletPreview) {
            WalletPassPreviewView(
                request: walletRequest,
                state: walletPreviewState,
                onRetry: {
                    Task { await saveToWallet() }
                }
            )
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .accessibilityAddTraits(.isModal)
        }
        .sheet(isPresented: Binding(
            get: { walletPass != nil },
            set: { if !$0 { walletPass = nil } }
        )) {
            if let walletPass {
                AddPassesView(pass: walletPass) {
                    self.walletPass = nil
                }
            }
        }
    }

    // MARK: - Chrome

    private var topBar: some View {
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                iconButton(
                    systemName: "xmark",
                    label: "Close pocket notes",
                    hint: "Double tap to return to the converter"
                ) {
                    dismiss()
                }

                Spacer(minLength: 8)

                Button {
                    showCurrencySelector = true
                } label: {
                    HStack(spacing: 6) {
                        Text(selectedCurrency.flag)
                            .accessibilityHidden(true)
                        Text(selectedCurrency.code)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.white)
                            .monospacedDigit()
                        Image(systemName: "chevron.down")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.white.opacity(0.78))
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .contentShape(Capsule())
                }
                .buttonStyle(TiloPressableButtonStyle())
                .glassEffect(.regular.interactive(), in: .capsule)
                .overlay(
                    Capsule()
                        .stroke(Color.white.opacity(0.16), lineWidth: 0.5)
                )
                .accessibilityLabel("Currency \(selectedCurrency.code)")
                .accessibilityHint("Double tap to choose a different banknote currency")

                Spacer(minLength: 8)

                walletButton
            }
        }
    }

    private var walletButton: some View {
        Button {
            Task { await saveToWallet() }
        } label: {
            ZStack {
                if isSavingPass {
                    ProgressView()
                        .tint(.white)
                } else {
                    Image(systemName: "wallet.pass")
                        .font(.body.weight(.semibold))
                        .foregroundColor(.white)
                }
            }
            .frame(width: 44, height: 44)
            .contentShape(Circle())
        }
        .buttonStyle(TiloPressableButtonStyle())
        .glassEffect(.regular.interactive(), in: .circle)
        .overlay(
            Circle()
                .stroke(Color.white.opacity(0.16), lineWidth: 0.5)
        )
        .disabled(isSavingPass)
        .accessibilityLabel("Save to Wallet")
        .accessibilityHint("Double tap to save a cheat-sheet for this currency pair")
        .accessibilityValue(isSavingPass ? "Saving" : "")
    }

    private var headerCopy: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Pocket notes")
                .font(.title2.weight(.bold))
                .foregroundColor(.white)
                .accessibilityAddTraits(.isHeader)
            Text("Tap a note to convert it, then tally the cash in your pocket.")
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.68))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var noteStack: some View {
        let stackNotes = notes
        return ZStack(alignment: .top) {
            ForEach(Array(stackNotes.enumerated()), id: \.element.id) { index, note in
                let isSelected = note.id == selectedNote?.id
                Button {
                    focus(note)
                } label: {
                    BanknoteCard(
                        note: note,
                        isFocused: isSelected,
                        convertedText: convertedText(for: note)
                    )
                    .frame(height: isSelected ? noteHeight : collapsedNoteHeight + 28)
                }
                .buttonStyle(TiloPressableButtonStyle())
                .offset(y: stackOffset(for: index, selectedID: selectedNote?.id, notes: stackNotes))
                .zIndex(isSelected ? 20 : Double(index))
                .accessibilityLabel(noteAccessibilityLabel(note))
                .accessibilityHint("Double tap to bring this banknote into focus")
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: stackHeight(selectedID: selectedNote?.id, notes: stackNotes), alignment: .top)
        .animation(stackAnimation, value: selectedNoteID)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(selectedCurrency.name) banknotes")
    }

    @ViewBuilder
    private var rateCaption: some View {
        if selectedNote != nil {
            Text(rateCaptionCopy)
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.68))
                .monospacedDigit()
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel(rateCaptionCopy)
        }
    }

    private var cashBar: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Tap to count cash")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.white.opacity(0.62))
                    Text(cashTotalCopy)
                        .font(.title3.weight(.bold))
                        .foregroundColor(.white)
                        .monospacedDigit()
                }
                Spacer()
                Text(noteCountCopy)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.white.opacity(0.78))
                    .monospacedDigit()
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Cash total \(cashTotalCopy), \(noteCountCopy)")

            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 10) {
                    addNoteButton
                    clearButton
                    useTotalButton
                }
            } else {
                HStack(spacing: 10) {
                    addNoteButton
                    clearButton
                }
                useTotalButton
            }
        }
        .padding(16)
        .background(glassCard)
    }

    private var addNoteButton: some View {
        Button {
            addFocusedNote()
        } label: {
            Text("+1 note")
                .font(.body.weight(.semibold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 44)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(TiloPurpleCTA.gradient)
                )
        }
        .buttonStyle(TiloPressableButtonStyle())
        .disabled(selectedNote == nil)
        .accessibilityLabel("Add one note")
        .accessibilityHint("Double tap to add the focused banknote to the cash total")
    }

    private var clearButton: some View {
        Button {
            cashCounter.clear()
            counterTick += 1
        } label: {
            Text("Clear")
                .font(.body.weight(.semibold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 44)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.white.opacity(0.10))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.white.opacity(0.16), lineWidth: 0.5)
                )
        }
        .buttonStyle(TiloPressableButtonStyle())
        .disabled(cashCounter.noteCount == 0)
        .opacity(cashCounter.noteCount == 0 ? 0.45 : 1)
        .accessibilityLabel("Clear")
        .accessibilityHint("Double tap to reset the cash total")
    }

    private var useTotalButton: some View {
        Button {
            useTotal()
        } label: {
            Text("Use total in converter")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 44)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.white.opacity(0.10))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Color.white.opacity(0.16), lineWidth: 0.5)
                )
        }
        .buttonStyle(TiloPressableButtonStyle())
        .disabled(cashCounter.total <= 0)
        .opacity(cashCounter.total <= 0 ? 0.45 : 1)
        .accessibilityLabel("Use total in converter")
        .accessibilityHint("Double tap to apply the cash total to the converter")
    }

    private var glassCard: some View {
        ZStack {
            Color.clear
                .glassEffect(in: .rect(cornerRadius: 20))
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(red: 20/255, green: 8/255, blue: 58/255).opacity(0.75))
        }
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.white.opacity(0.14), lineWidth: 0.5)
        )
        .shadow(color: Color.black.opacity(0.22), radius: 10, x: 0, y: 4)
    }

    private var cashTotalCopy: String {
        BanknoteCatalog.formatDenomination(cashCounter.total, currencyCode: selectedCurrency.code)
    }

    private var noteCountCopy: String {
        cashCounter.noteCount == 1 ? "1 note" : "\(cashCounter.noteCount) notes"
    }

    private var rateCaptionCopy: String {
        if pairRate > 0 {
            return "1 \(selectedCurrency.code) = \(BanknoteCatalog.formatRate(pairRate)) \(targetCode) · Tap +1 to tally"
        }
        return "Rate unavailable · Tap +1 to tally"
    }

    private var walletRequest: WalletPassRequest {
        WalletPassRequest(
            fromCode: selectedCurrency.code,
            fromName: selectedCurrency.name,
            toCode: targetCode,
            toName: targetName,
            rate: pairRate > 0 ? pairRate : nil,
            updatedAt: rateUpdatedAt,
            denominations: notes.map(\.denomination)
        )
    }

    // MARK: - Actions

    private func focus(_ note: Banknote) {
        guard selectedNoteID != note.id else { return }
        selectedNoteID = note.id
        selectionTick += 1
    }

    private func addFocusedNote() {
        guard let selectedNote else { return }
        cashCounter.add(denomination: selectedNote.denomination)
        counterTick += 1
    }

    private func useTotal() {
        guard cashCounter.total > 0 else { return }
        Analytics.shared.trackBanknoteTotalApplied(
            fromCurrency: selectedCurrency.code,
            toCurrency: targetCode
        )
        onUseTotal(cashCounter.total, selectedCurrency)
        dismiss()
    }

    private func saveToWallet() async {
        isSavingPass = true
        Analytics.shared.trackWalletPassRequested(
            fromCurrency: selectedCurrency.code,
            toCurrency: targetCode
        )
        let outcome = await WalletPassService.fetchPass(for: walletRequest)
        isSavingPass = false

        switch outcome {
        case .pass(let pass):
            walletPass = pass
        case .preview:
            walletPreviewState = .comingSoon
            showWalletPreview = true
        case .failed:
            walletPreviewState = .failed
            showWalletPreview = true
        }
    }

    private func refreshRateAndConversions() async {
        let from = selectedCurrency.code
        if from == targetCode {
            pairRate = 1
        } else if let rate = await ExchangeRateService.shared.getRate(from: from, to: targetCode) {
            pairRate = rate
        } else if from == sourceCode, initialRate > 0 {
            pairRate = initialRate
        } else {
            pairRate = 0
        }
        rateUpdatedAt = Date()

        var next: [String: Double] = [:]
        for note in notes {
            if pairRate > 0 {
                next[note.id] = note.denomination * pairRate
            }
        }
        convertedByNoteID = next
    }

    private func convertedText(for note: Banknote) -> String? {
        guard let converted = convertedByNoteID[note.id] else { return nil }
        return BanknoteCatalog.formatConverted(converted, currencyCode: targetCode)
    }

    // MARK: - Layout helpers

    private func stackOffset(for index: Int, selectedID: String?, notes: [Banknote]) -> CGFloat {
        guard let selectedID, let selectedIndex = notes.firstIndex(where: { $0.id == selectedID }) else {
            return CGFloat(index) * collapsedNoteHeight
        }
        if index <= selectedIndex {
            return CGFloat(index) * collapsedNoteHeight
        }
        return CGFloat(selectedIndex) * collapsedNoteHeight
            + noteHeight
            + CGFloat(index - selectedIndex - 1) * collapsedNoteHeight
            + 8
    }

    private func stackHeight(selectedID: String?, notes: [Banknote]) -> CGFloat {
        guard !notes.isEmpty else { return noteHeight }
        var maxExtent: CGFloat = 0
        for (index, note) in notes.enumerated() {
            let isSelected = note.id == (selectedID ?? notes.last?.id)
            let height = isSelected ? noteHeight : collapsedNoteHeight + 28
            let extent = stackOffset(for: index, selectedID: selectedID, notes: notes) + height
            maxExtent = max(maxExtent, extent)
        }
        return maxExtent + 8
    }

    private func iconButton(
        systemName: String,
        label: String,
        hint: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.body.weight(.semibold))
                .foregroundColor(.white)
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(TiloPressableButtonStyle())
        .glassEffect(.regular.interactive(), in: .circle)
        .overlay(
            Circle()
                .stroke(Color.white.opacity(0.16), lineWidth: 0.5)
        )
        .accessibilityLabel(label)
        .accessibilityHint(hint)
    }

    private func noteAccessibilityLabel(_ note: Banknote) -> String {
        let denomination = BanknoteCatalog.formatDenomination(note.denomination, currencyCode: note.currencyCode)
        if let converted = convertedText(for: note) {
            return "\(denomination) banknote, \(converted)"
        }
        return "\(denomination) banknote"
    }
}

private struct BanknoteCard: View {
    let note: Banknote
    let isFocused: Bool
    let convertedText: String?

    private var ink: Color { Color(banknoteHex: note.inkHex) }
    private var primary: Color { Color(banknoteHex: note.primaryHex) }
    private var secondary: Color { Color(banknoteHex: note.secondaryHex) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [primary, secondary],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            BanknoteGuilloche(ink: ink)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(note.currencyCode)
                        .font(.caption.weight(.bold))
                        .tracking(1.1)
                    Spacer()
                    if !isFocused {
                        Text(BanknoteCatalog.formatDenomination(note.denomination, currencyCode: note.currencyCode))
                            .font(.title3.weight(.bold))
                            .monospacedDigit()
                    }
                }

                if isFocused {
                    Spacer(minLength: 0)
                    HStack(alignment: .bottom) {
                        Text(BanknoteCatalog.formatDenomination(note.denomination, currencyCode: note.currencyCode))
                            .font(.largeTitle.weight(.bold))
                            .monospacedDigit()
                            .minimumScaleFactor(0.7)
                            .lineLimit(1)
                        Spacer()
                        if let convertedText {
                            Text(convertedText)
                                .font(.headline.weight(.semibold))
                                .monospacedDigit()
                        }
                    }
                }
            }
            .foregroundColor(ink)
            .padding(16)
        }
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(ink.opacity(0.28), lineWidth: 0.6)
                .padding(8)
        )
        .shadow(color: Color.black.opacity(isFocused ? 0.28 : 0.16), radius: isFocused ? 14 : 6, x: 0, y: 6)
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct BanknoteGuilloche: View {
    let ink: Color

    var body: some View {
        GeometryReader { geometry in
            let height = geometry.size.height
            let centre = CGPoint(x: geometry.size.width * 0.78, y: height * 0.52)
            let base = max(height * 0.18, 10)
            ZStack {
                ForEach(0..<4, id: \.self) { ring in
                    Circle()
                        .stroke(ink.opacity(0.10), lineWidth: 1)
                        .frame(width: base + CGFloat(ring) * height * 0.16, height: base + CGFloat(ring) * height * 0.16)
                        .position(centre)
                }
            }
        }
        .allowsHitTesting(false)
    }
}

private extension Color {
    init(banknoteHex: String) {
        let rgb = BanknoteRGB(hex: banknoteHex)
        self.init(red: rgb.red, green: rgb.green, blue: rgb.blue)
    }
}

#Preview {
    BanknoteStackView(
        sourceCode: "JPY",
        sourceName: "Japanese Yen",
        sourceFlag: "🇯🇵",
        targetCode: "GBP",
        targetName: "British Pound",
        targetFlag: "🇬🇧",
        initialRate: 0.0052,
        onUseTotal: { _, _ in },
        onClose: {}
    )
}
