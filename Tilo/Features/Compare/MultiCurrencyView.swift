//
//  MultiCurrencyView.swift
//  Tilo
//
//  Compare three or more currencies at once. Tilo Pro.
//

import SwiftUI

struct MultiCurrencyView: View {
    @State private var entitlements = ProEntitlementManager.shared
    @State private var model = MultiCurrencyModel()
    @State private var showSelector = false
    @State private var isEditing = false
    @FocusState private var amountFocused: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var amountSize: CGFloat = 32

    var body: some View {
        ZStack(alignment: .top) {
            background

            GeometryReader { geometry in
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 20) {
                        header
                        amountCard
                        currencyList
                    }
                    .padding(.horizontal, max(16, geometry.size.width * 0.04))
                    .padding(.top, max(36, geometry.size.height * 0.02 + 16))
                    .padding(.bottom, 40)
                    .allowsHitTesting(entitlements.isPro)
                    .accessibilityHidden(!entitlements.isPro)
                }
                .scrollDismissesKeyboard(.interactively)
            }

            if !entitlements.isPro {
                ProLockedOverlay(
                    title: "Multi-currency view",
                    detail: "Compare several currencies at once.",
                    source: "multi_currency"
                )
                .padding(.horizontal, 20)
                .padding(.vertical, 80)
            }
        }
        .task {
            await model.refreshRates()
        }
        .sheet(isPresented: $showSelector) {
            CurrencySelector { currency in
                model.add(currency)
                showSelector = false
                Task { await model.refreshRates() }
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .onChange(of: entitlements.isPro) { _, isPro in
            if isPro {
                Task { await model.refreshRates() }
            }
        }
        .transaction { transaction in
            if reduceMotion {
                transaction.animation = nil
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    amountFocused = false
                }
            }
        }
    }

    private var background: some View {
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

    private var header: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 12) {
                    headerTitle
                    editButton
                }
            } else {
                HStack(alignment: .firstTextBaseline) {
                    headerTitle
                    Spacer()
                    editButton
                }
            }
        }
    }

    private var headerTitle: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text("Compare")
                    .font(.largeTitle.bold())
                    .foregroundColor(.white)
                    .accessibilityAddTraits(.isHeader)

                if !entitlements.isPro {
                    ProBadge()
                }
            }

            Text("See one amount in several currencies at once.")
                .font(.callout)
                .foregroundColor(Color(red: 0.85, green: 0.85, blue: 0.85))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var editButton: some View {
        Button {
            let generator = UIImpactFeedbackGenerator(style: .light)
            generator.impactOccurred()
            isEditing.toggle()
        } label: {
            Text(isEditing ? "Done" : "Edit")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.white.opacity(0.85))
                .padding(.horizontal, 14)
                .frame(minWidth: 44, minHeight: 44)
                .background(
                    Capsule()
                        .fill(Color.white.opacity(0.10))
                )
                .overlay(
                    Capsule()
                        .stroke(Color.white.opacity(0.14), lineWidth: 0.5)
                )
        }
        .buttonStyle(.plain)
        .disabled(!entitlements.isPro)
        .opacity(entitlements.isPro ? 1 : 0.45)
        .accessibilityLabel(isEditing ? "Done" : "Edit")
    }

    private var amountCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Amount in \(model.activeCode)")
                .font(.caption.weight(.semibold))
                .foregroundColor(.white.opacity(0.55))

            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Text(model.activeFlag)
                                .font(.title2)
                                .accessibilityHidden(true)
                            Text(model.activeCode)
                                .font(.headline)
                                .foregroundColor(.white.opacity(0.7))
                        }
                        amountField
                    }
                } else {
                    HStack(spacing: 8) {
                        Text(model.activeFlag)
                            .font(.title2)
                            .accessibilityHidden(true)

                        amountField

                        Text(model.activeCode)
                            .font(.headline)
                            .foregroundColor(.white.opacity(0.7))
                    }
                }
            }
        }
        .padding(18)
        .background(glassCardBackground)
        .overlay(glassCardHighlight)
        .allowsHitTesting(entitlements.isPro)
    }

    private var amountField: some View {
        TextField("0", text: $model.amountText)
            .keyboardType(.decimalPad)
            .font(.system(size: amountSize, weight: .semibold))
            .foregroundColor(.white)
            .monospacedDigit()
            .focused($amountFocused)
            .disabled(!entitlements.isPro)
            .frame(minHeight: 44)
            .onChange(of: model.amountText) { _, _ in
                model.recalculate()
            }
            .accessibilityLabel("Amount in \(model.activeCode)")
    }

    private var currencyList: some View {
        VStack(spacing: 10) {
            ForEach(Array(model.currencies.enumerated()), id: \.element.code) { index, currency in
                currencyRow(currency, index: index)
            }

            Button {
                let generator = UIImpactFeedbackGenerator(style: .light)
                generator.impactOccurred()
                if entitlements.isPro {
                    showSelector = true
                } else {
                    PaywallPresenter.shared.present(source: "multi_currency")
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "plus")
                        .font(.subheadline.weight(.semibold))
                    Text("Add currency")
                        .font(.subheadline.weight(.semibold))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 44)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 14)
                        .fill(Color.white.opacity(0.08))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(Color.white.opacity(0.12), lineWidth: 0.5)
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add currency")
        }
    }

    private func currencyRow(_ currency: Currency, index: Int) -> some View {
        let isActive = currency.code == model.activeCode

        return HStack(spacing: 12) {
            if isEditing && entitlements.isPro {
                VStack(spacing: 0) {
                    Button {
                        model.moveUp(index)
                    } label: {
                        Image(systemName: "chevron.up")
                            .font(.caption.weight(.bold))
                            .foregroundColor(index == 0 ? .white.opacity(0.25) : .white.opacity(0.8))
                            .frame(width: 44, height: 44)
                    }
                    .disabled(index == 0)
                    .accessibilityLabel("Move \(currency.code) up")

                    Button {
                        model.moveDown(index)
                    } label: {
                        Image(systemName: "chevron.down")
                            .font(.caption.weight(.bold))
                            .foregroundColor(index == model.currencies.count - 1 ? .white.opacity(0.25) : .white.opacity(0.8))
                            .frame(width: 44, height: 44)
                    }
                    .disabled(index == model.currencies.count - 1)
                    .accessibilityLabel("Move \(currency.code) down")
                }
            }

            Button {
                let generator = UISelectionFeedbackGenerator()
                generator.selectionChanged()
                if entitlements.isPro {
                    model.makeActive(currency)
                    amountFocused = true
                } else {
                    PaywallPresenter.shared.present(source: "multi_currency")
                }
            } label: {
                Group {
                    if dynamicTypeSize.isAccessibilitySize {
                        VStack(alignment: .leading, spacing: 8) {
                            currencyIdentity(currency)
                            Text(model.formattedAmount(for: currency.code))
                                .font(.title3.weight(.semibold))
                                .foregroundColor(.white)
                                .monospacedDigit()
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    } else {
                        HStack(spacing: 12) {
                            currencyIdentity(currency)
                            Spacer(minLength: 8)
                            Text(model.formattedAmount(for: currency.code))
                                .font(.title3.weight(.semibold))
                                .foregroundColor(.white)
                                .monospacedDigit()
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                        }
                    }
                }
                .frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(currency.name), \(model.formattedAmount(for: currency.code))")
            .accessibilityHint("Double tap to enter an amount in \(currency.code)")
            .accessibilityAddTraits(isActive ? .isSelected : [])

            if isEditing && entitlements.isPro {
                Button {
                    model.remove(currency)
                } label: {
                    Image(systemName: "minus.circle.fill")
                        .font(.title3)
                        .foregroundColor(model.currencies.count > 3 ? Color.white.opacity(0.7) : Color.white.opacity(0.25))
                        .frame(width: 44, height: 44)
                }
                .disabled(model.currencies.count <= 3)
                .accessibilityLabel("Remove \(currency.code)")
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(glassCardBackground)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(isActive ? Color.white.opacity(0.28) : Color.clear, lineWidth: 1)
        )
        .overlay(glassCardHighlight)
    }

    private func currencyIdentity(_ currency: Currency) -> some View {
        HStack(spacing: 12) {
            Text(currency.flag)
                .font(.title2)
                .frame(width: 36, height: 36)
                .background(Circle().fill(Color.white.opacity(0.10)))
                .overlay(
                    Circle()
                        .stroke(Color.white.opacity(0.14), lineWidth: 0.5)
                )
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(currency.code)
                    .font(.headline)
                    .foregroundColor(.white)
                Text(currency.name)
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.55))
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
            }
        }
    }

    private var glassCardBackground: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16)
                .glassEffect(in: .rect(cornerRadius: 16))
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(red: 20/255, green: 8/255, blue: 58/255).opacity(0.75))
        }
        .shadow(color: Color.black.opacity(0.2), radius: 8, x: 0, y: 4)
    }

    private var glassCardHighlight: some View {
        RoundedRectangle(cornerRadius: 16)
            .fill(
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.08),
                        Color.white.opacity(0.02),
                        Color.clear
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .allowsHitTesting(false)
    }
}

@MainActor
@Observable
final class MultiCurrencyModel {
    var currencies: [Currency] = []
    var activeCode: String = "GBP"
    var amountText: String = "100"
    private(set) var converted: [String: Double] = [:]
    private var rates: [String: Double] = [:]

    private let storageKey = "tiloPro.multiCurrencyCodes"
    private let exchangeService = ExchangeRateService.shared

    var activeFlag: String {
        currencies.first(where: { $0.code == activeCode })?.flag ?? "🏳️"
    }

    init() {
        currencies = Self.loadCurrencies()
        activeCode = currencies.first?.code ?? LocaleCurrencyDefaults.getHomeCurrency().code
        recalculate()
    }

    func refreshRates() async {
        var fetched: [String: Double] = [:]
        for currency in currencies {
            if let rate = await exchangeService.getRate(from: "USD", to: currency.code) {
                fetched[currency.code] = rate
            }
        }
        rates = fetched
        recalculate()
    }

    func makeActive(_ currency: Currency) {
        guard currency.code != activeCode else { return }
        if let currentValue = converted[currency.code] {
            amountText = Self.formatAmount(currentValue, code: currency.code)
        }
        activeCode = currency.code
        recalculate()
        persist()
    }

    func add(_ currency: Currency) {
        guard !currencies.contains(where: { $0.code == currency.code }) else { return }
        currencies.append(currency)
        persist()
        Task { await refreshRates() }
    }

    func remove(_ currency: Currency) {
        guard currencies.count > 3 else { return }
        currencies.removeAll { $0.code == currency.code }
        if activeCode == currency.code {
            activeCode = currencies.first?.code ?? activeCode
        }
        persist()
        recalculate()
    }

    func moveUp(_ index: Int) {
        guard index > 0 else { return }
        currencies.swapAt(index, index - 1)
        persist()
    }

    func moveDown(_ index: Int) {
        guard index < currencies.count - 1 else { return }
        currencies.swapAt(index, index + 1)
        persist()
    }

    func recalculate() {
        let amount = Self.parseAmount(amountText)
        var next: [String: Double] = [:]
        let activeRate = rates[activeCode] ?? 1

        for currency in currencies {
            if currency.code == activeCode {
                next[currency.code] = amount
                continue
            }
            let targetRate = rates[currency.code]
            if let targetRate, activeRate != 0 {
                next[currency.code] = amount * (targetRate / activeRate)
            }
        }
        converted = next
    }

    func formattedAmount(for code: String) -> String {
        guard let value = converted[code] else { return "—" }
        return Self.formatAmount(value, code: code)
    }

    private func persist() {
        let codes = currencies.map(\.code)
        if let data = try? JSONEncoder().encode(codes) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    private static func loadCurrencies() -> [Currency] {
        if let data = UserDefaults.standard.data(forKey: "tiloPro.multiCurrencyCodes"),
           let codes = try? JSONDecoder().decode([String].self, from: data) {
            let resolved = codes.compactMap { code in Currency.mockData.first { $0.code == code } }
            if resolved.count >= 3 {
                return resolved
            }
        }

        let home = LocaleCurrencyDefaults.getHomeCurrency()
        let travel = LocaleCurrencyDefaults.getTravelDestinationCurrency()
        var defaults: [Currency] = [
            Currency(code: home.code, name: home.name, flag: home.flag),
            Currency(code: travel.code, name: travel.name, flag: travel.flag)
        ]

        for extra in [
            Currency(code: "USD", name: "US Dollar", flag: "🇺🇸"),
            Currency(code: "EUR", name: "Euro", flag: "🇪🇺"),
            Currency(code: "JPY", name: "Japanese Yen", flag: "🇯🇵"),
            Currency(code: "THB", name: "Thai Baht", flag: "🇹🇭"),
            Currency(code: "GBP", name: "British Pound", flag: "🇬🇧")
        ] {
            guard defaults.count < 4 else { break }
            if !defaults.contains(where: { $0.code == extra.code }) {
                defaults.append(extra)
            }
        }

        return defaults
    }

    private static func parseAmount(_ text: String) -> Double {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.numberStyle = .decimal
        if let number = formatter.number(from: text) {
            return number.doubleValue
        }
        let normalised = text.replacingOccurrences(of: ",", with: "")
        return Double(normalised) ?? 0
    }

    private static func formatAmount(_ amount: Double, code: String) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        let zeroDecimal: Set<String> = ["JPY", "KRW", "VND", "IDR", "CLP"]
        if zeroDecimal.contains(code) {
            formatter.minimumFractionDigits = 0
            formatter.maximumFractionDigits = 0
        } else {
            formatter.minimumFractionDigits = 2
            formatter.maximumFractionDigits = 2
        }
        return formatter.string(from: NSNumber(value: amount)) ?? String(format: "%.2f", amount)
    }
}

#Preview {
    MultiCurrencyView()
        .preferredColorScheme(.dark)
}
