//
//  MultiCurrencyModel.swift
//  Tilo
//
//  Shared Pair / Multi basket, persistence, and conversion math.
//

import Foundation

enum ConverterMode: String, CaseIterable {
    case pair = "Pair"
    case multi = "Multi"
}

@MainActor
@Observable
final class MultiCurrencyModel {
    static let minCurrencies = 2
    static let maxCurrencies = 6
    static let storageKey = "tiloPro.multiCurrencyCodes"

    var currencies: [Currency] = []
    var activeCode: String = "GBP"
    var activeAmount: Double = 100
    var amountText: String = "100"
    private(set) var converted: [String: Double] = [:]

    private var rates: [String: Double] = [:]
    private let defaults: UserDefaults
    private let exchangeService: ExchangeRateService

    init(
        defaults: UserDefaults = .standard,
        exchangeService: ExchangeRateService = .shared
    ) {
        self.defaults = defaults
        self.exchangeService = exchangeService
        currencies = Self.loadPersistedCurrencies(from: defaults) ?? []
        activeCode = currencies.first?.code ?? "GBP"
        recalculate()
    }

    var activeFlag: String {
        currency(for: activeCode)?.flag ?? "🏳️"
    }

    func visibleCurrencies(isPro: Bool, baseCode: String, targetCode: String) -> [Currency] {
        if isPro {
            return currencies
        }
        if currencies.count >= Self.minCurrencies {
            return Array(currencies.prefix(Self.minCurrencies))
        }
        return [baseCode, targetCode].compactMap { Self.currency(for: $0) }
    }

    func syncFromPair(baseCode: String, targetCode: String, amount: Double, isPro: Bool) {
        if isPro {
            if currencies.count < Self.minCurrencies {
                currencies = Self.seedProBasket(baseCode: baseCode, targetCode: targetCode)
            }
            insertPairIfNeeded(baseCode: baseCode, targetCode: targetCode)
        } else {
            currencies = [baseCode, targetCode].compactMap { Self.currency(for: $0) }
            if currencies.count < Self.minCurrencies, let base = Self.currency(for: baseCode) {
                currencies = [base, base]
            }
        }

        activeCode = baseCode
        activeAmount = amount
        amountText = Self.formatAmount(amount, code: baseCode)
        persistIfNeeded(isPro: isPro)
        recalculate()
    }

    func refreshRates() async {
        var fetched: [String: Double] = [:]
        for currency in currencies {
            if let rate = await exchangeService.getRate(from: "USD", to: currency.code) {
                fetched[currency.code] = rate
            }
        }
        if !fetched.isEmpty {
            rates = fetched
        }
        recalculate()
    }

    func applyRates(_ nextRates: [String: Double]) {
        rates = nextRates
        recalculate()
    }

    func makeActive(_ currency: Currency) {
        guard currency.code != activeCode else { return }
        if let currentValue = converted[currency.code] {
            activeAmount = currentValue
            amountText = Self.formatAmount(currentValue, code: currency.code)
        } else {
            activeAmount = 0
            amountText = ""
        }
        activeCode = currency.code
        recalculate()
    }

    func seedCachedRates() {
        guard let cached = exchangeService.cachedUSDRates(), !cached.isEmpty else { return }
        applyRates(cached)
    }

    func setActiveAmount(_ amount: Double) {
        activeAmount = amount
        amountText = Self.formatAmount(amount, code: activeCode)
        recalculate()
    }

    func updateAmountText(_ text: String) {
        amountText = text
        activeAmount = Self.parseAmount(text)
        recalculate()
    }

    @discardableResult
    func beginAddCurrency(isPro: Bool) -> Bool {
        guard isPro else {
            PaywallPresenter.shared.present(source: "multi_currency")
            return false
        }
        return currencies.count < Self.maxCurrencies
    }

    func add(_ currency: Currency, isPro: Bool) {
        guard isPro else {
            PaywallPresenter.shared.present(source: "multi_currency")
            return
        }
        guard currencies.count < Self.maxCurrencies else { return }
        guard !currencies.contains(where: { $0.code == currency.code }) else { return }
        currencies.append(currency)
        persist()
        recalculate()
    }

    func replace(code: String, with currency: Currency, isPro: Bool) {
        guard let index = currencies.firstIndex(where: { $0.code == code }) else { return }
        guard !currencies.contains(where: { $0.code == currency.code }) else { return }
        currencies[index] = currency
        if activeCode == code {
            activeCode = currency.code
        }
        persistIfNeeded(isPro: isPro)
        recalculate()
    }

    func remove(_ currency: Currency) {
        guard currencies.count > Self.minCurrencies else { return }
        currencies.removeAll { $0.code == currency.code }
        if activeCode == currency.code {
            activeCode = currencies.first?.code ?? activeCode
            if let value = converted[activeCode] {
                activeAmount = value
                amountText = Self.formatAmount(value, code: activeCode)
            }
        }
        persist()
        recalculate()
    }

    func moveUp(_ index: Int) {
        guard index > 0, index < currencies.count else { return }
        currencies.swapAt(index, index - 1)
        persist()
    }

    func moveDown(_ index: Int) {
        guard index >= 0, index < currencies.count - 1 else { return }
        currencies.swapAt(index, index + 1)
        persist()
    }

    func move(_ code: String, to targetCode: String) {
        guard let from = currencies.firstIndex(where: { $0.code == code }),
              let to = currencies.firstIndex(where: { $0.code == targetCode }),
              from != to else { return }
        let item = currencies.remove(at: from)
        currencies.insert(item, at: to)
        persist()
    }

    func recalculate() {
        var next: [String: Double] = [:]
        let activeRate = rates[activeCode] ?? 1

        for currency in currencies {
            if currency.code == activeCode {
                next[currency.code] = activeAmount
                continue
            }
            if let targetRate = rates[currency.code], activeRate != 0 {
                next[currency.code] = activeAmount * (targetRate / activeRate)
            }
        }
        converted = next
    }

    func formattedAmount(for code: String) -> String {
        guard let value = converted[code] else { return "—" }
        return Self.formatAmount(value, code: code)
    }

    func unitRateText(for code: String) -> String {
        guard code != activeCode else { return "" }
        guard let target = converted[code], activeAmount != 0 else {
            return "1 \(activeCode) = — \(code)"
        }
        let rate = target / activeAmount
        return "1 \(activeCode) = \(Self.formatUnitRate(rate)) \(code)"
    }

    static func formatUnitRate(_ rate: Double) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        if rate >= 100 {
            formatter.minimumFractionDigits = 2
            formatter.maximumFractionDigits = 2
        } else if rate >= 0.01 {
            formatter.minimumFractionDigits = 4
            formatter.maximumFractionDigits = 4
        } else {
            formatter.minimumFractionDigits = 6
            formatter.maximumFractionDigits = 6
        }
        return formatter.string(from: NSNumber(value: rate)) ?? String(rate)
    }

    static func sanitizedCodes(_ codes: [String]) -> [String] {
        var unique: [String] = []
        for code in codes where !unique.contains(code) && currency(for: code) != nil {
            unique.append(code)
            if unique.count == maxCurrencies { break }
        }
        return unique
    }

    private func insertPairIfNeeded(baseCode: String, targetCode: String) {
        if !currencies.contains(where: { $0.code == baseCode }), let base = Self.currency(for: baseCode) {
            currencies.insert(base, at: 0)
        }
        if !currencies.contains(where: { $0.code == targetCode }), let target = Self.currency(for: targetCode) {
            let index = min(1, currencies.count)
            currencies.insert(target, at: index)
        }
        if currencies.count > Self.maxCurrencies {
            currencies = Array(currencies.prefix(Self.maxCurrencies))
        }
    }

    private func persistIfNeeded(isPro: Bool) {
        guard isPro else { return }
        persist()
    }

    func persist() {
        let codes = Self.sanitizedCodes(currencies.map(\.code))
        guard codes.count >= Self.minCurrencies else { return }
        if let data = try? JSONEncoder().encode(codes) {
            defaults.set(data, forKey: Self.storageKey)
        }
    }

    private func currency(for code: String) -> Currency? {
        currencies.first(where: { $0.code == code }) ?? Self.currency(for: code)
    }

    static func currency(for code: String) -> Currency? {
        Currency.mockData.first { $0.code == code }
    }

    static func loadPersistedCurrencies(from defaults: UserDefaults) -> [Currency]? {
        guard let data = defaults.data(forKey: storageKey),
              let codes = try? JSONDecoder().decode([String].self, from: data) else {
            return nil
        }
        let resolved = sanitizedCodes(codes).compactMap { currency(for: $0) }
        guard resolved.count >= minCurrencies else { return nil }
        return resolved
    }

    static func seedProBasket(baseCode: String, targetCode: String) -> [Currency] {
        var seeded: [Currency] = []
        for code in [baseCode, targetCode, "USD", "EUR", "GBP", "JPY"] {
            guard let currency = currency(for: code) else { continue }
            if !seeded.contains(where: { $0.code == currency.code }) {
                seeded.append(currency)
            }
            if seeded.count == 4 { break }
        }
        return seeded
    }

    static func parseAmount(_ text: String) -> Double {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.numberStyle = .decimal
        if let number = formatter.number(from: text) {
            return number.doubleValue
        }
        let normalised = text.replacingOccurrences(of: ",", with: "")
        return Double(normalised) ?? 0
    }

    static func formatAmount(_ amount: Double, code: String) -> String {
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
