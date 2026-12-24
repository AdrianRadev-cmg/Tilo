//
//  TiloQuickConvert.swift
//  Tilo
//
//  Offline conversion and en-GB dialog formatting for Shortcuts and tests.
//

import Foundation

/// Result of a cached, offline quick conversion.
struct TiloQuickConvertResult: Equatable, Sendable {
    let amount: Double
    let converted: Double
    let fromCode: String
    let toCode: String
    let dialog: String
}

/// Cached-rate conversion used by `QuickConvertAmountIntent` and unit tests.
enum TiloQuickConvert {
    static let locale = Locale(identifier: "en_GB")

    private static let zeroDecimalCurrencies: Set<String> = [
        "JPY", "KRW", "VND", "IDR", "CLP", "ISK", "HUF"
    ]

    private static let groupingFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 0
        return formatter
    }()

    private static let twoDecimalFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return formatter
    }()

    private struct CachedRatesPayload: Codable {
        let rates: [String: Double]
        let timestamp: Date
        let baseCurrency: String
    }

    /// Converts using injected USD-based rates. Used by unit tests.
    static func convert(
        amount: Double,
        fromCode: String,
        toCode: String,
        usdRates: [String: Double]
    ) -> Double? {
        guard amount.isFinite, amount > 0 else { return nil }
        let from = fromCode.uppercased()
        let to = toCode.uppercased()
        if from == to { return amount }
        guard let fromRate = usdRates[from], fromRate > 0,
              let toRate = usdRates[to], toRate > 0
        else {
            return nil
        }
        return amount / fromRate * toRate
    }

    /// Resolves the active pair, reads cached offline rates, and formats a British English dialog.
    static func perform(
        amount: Double,
        fromCode: String?,
        toCode: String?,
        pair: CurrencyPair? = SharedCurrencyDataManager.shared.currentCurrencyPair,
        usdRates: [String: Double]? = loadCachedUSDRates()
    ) -> TiloQuickConvertResult? {
        guard amount.isFinite, amount > 0 else { return nil }

        let resolvedFrom = normalisedCode(fromCode) ?? pair?.fromCode ?? "GBP"
        let resolvedTo = normalisedCode(toCode) ?? pair?.toCode ?? "EUR"

        let converted: Double?
        if let usdRates, let value = convert(
            amount: amount,
            fromCode: resolvedFrom,
            toCode: resolvedTo,
            usdRates: usdRates
        ) {
            converted = value
        } else {
            converted = convertUsingPairRate(
                amount: amount,
                fromCode: resolvedFrom,
                toCode: resolvedTo,
                pair: pair
            )
        }

        guard let converted else { return nil }

        return TiloQuickConvertResult(
            amount: amount,
            converted: converted,
            fromCode: resolvedFrom,
            toCode: resolvedTo,
            dialog: dialog(
                amount: amount,
                fromCode: resolvedFrom,
                converted: converted,
                toCode: resolvedTo
            )
        )
    }

    /// `"¥1,850 is £9.62"`
    static func dialog(
        amount: Double,
        fromCode: String,
        converted: Double,
        toCode: String
    ) -> String {
        let source = formatMoney(amount, currencyCode: fromCode)
        let destination = formatMoney(converted, currencyCode: toCode)
        return "\(source) is \(destination)"
    }

    static func formatMoney(_ amount: Double, currencyCode: String) -> String {
        let code = currencyCode.uppercased()
        let number = formatNumber(amount, currencyCode: code)
        let symbol = currencySymbol(for: code)
        if symbol == code || symbol.count > 2 {
            return "\(symbol) \(number)"
        }
        let noSpace: Set<String> = ["$", "€", "£", "¥", "₩", "₹", "₽", "฿", "₺", "₪", "₱", "₫", "₦"]
        if noSpace.contains(symbol) {
            return "\(symbol)\(number)"
        }
        return "\(symbol) \(number)"
    }

    static func loadCachedUSDRates() -> [String: Double]? {
        guard let data = UserDefaults.shared.data(forKey: "cachedExchangeRates"),
              let payload = try? JSONDecoder().decode(CachedRatesPayload.self, from: data),
              !payload.rates.isEmpty
        else {
            return nil
        }
        return payload.rates
    }

    private static func convertUsingPairRate(
        amount: Double,
        fromCode: String,
        toCode: String,
        pair: CurrencyPair?
    ) -> Double? {
        guard let pair, let rate = pair.exchangeRate, rate > 0 else { return nil }
        let from = fromCode.uppercased()
        let to = toCode.uppercased()
        if from == pair.fromCode.uppercased(), to == pair.toCode.uppercased() {
            return amount * rate
        }
        if from == pair.toCode.uppercased(), to == pair.fromCode.uppercased() {
            return amount / rate
        }
        return nil
    }

    private static func normalisedCode(_ code: String?) -> String? {
        guard let code else { return nil }
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func formatNumber(_ amount: Double, currencyCode: String) -> String {
        if zeroDecimalCurrencies.contains(currencyCode) {
            return groupingFormatter.string(from: NSNumber(value: amount.rounded()))
                ?? String(format: "%.0f", amount)
        }
        return twoDecimalFormatter.string(from: NSNumber(value: amount))
            ?? String(format: "%.2f", amount)
    }

    static func currencySymbol(for code: String) -> String {
        switch code.uppercased() {
        case "USD", "CAD", "AUD", "NZD", "SGD", "HKD", "MXN", "ARS", "CLP", "COP": return "$"
        case "EUR": return "€"
        case "GBP": return "£"
        case "JPY", "CNY": return "¥"
        case "KRW": return "₩"
        case "INR": return "₹"
        case "RUB": return "₽"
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
        case "AED", "SAR", "QAR": return "﷼"
        case "PHP": return "₱"
        case "MYR": return "RM"
        case "IDR": return "Rp"
        case "VND": return "₫"
        case "EGP": return "E£"
        case "NGN": return "₦"
        case "KES", "UGX", "TZS": return "Sh"
        case "PKR", "LKR", "NPR": return "Rs"
        default: return code.uppercased()
        }
    }
}
