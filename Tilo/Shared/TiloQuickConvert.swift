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

    /// `"¥1,850 is £9.62"`, or ISO codes when both sides share a symbol.
    static func dialog(
        amount: Double,
        fromCode: String,
        converted: Double,
        toCode: String
    ) -> String {
        let from = fromCode.uppercased()
        let to = toCode.uppercased()
        let source: String
        let destination: String
        if currencySymbol(for: from) == currencySymbol(for: to) {
            source = "\(formatNumber(amount, currencyCode: from)) \(from)"
            destination = "\(formatNumber(converted, currencyCode: to)) \(to)"
        } else {
            source = formatMoney(amount, currencyCode: from)
            destination = formatMoney(converted, currencyCode: to)
        }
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

    /// Magnitude-aware StandBy / Lock Screen rate: `<0.01` 4–6 dp, `<1` 4 dp, `<10` 3–4 dp, `>=10` 2 dp.
    static func formatRate(_ rate: Double) -> String {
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
                .locale(locale)
                .precision(.fractionLength(fraction))
                .grouping(.automatic)
        )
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

    static func currencySymbol(for code: String) -> String {
        BanknoteCatalog.currencySymbol(for: code)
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
            return amount.rounded().formatted(
                .number
                    .locale(locale)
                    .precision(.fractionLength(0))
                    .grouping(.automatic)
            )
        }
        return amount.formatted(
            .number
                .locale(locale)
                .precision(.fractionLength(2))
                .grouping(.automatic)
        )
    }
}
