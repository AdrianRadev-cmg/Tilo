//
//  TiloLiveActivityAttributes.swift
//  Tilo
//
//  Shared ActivityKit attributes and cheat-sheet builder for Landing Mode.
//  Keep Tilo/Shared and TiloWidget copies byte-identical.
//

import ActivityKit
import Foundation

// MARK: - Denomination

struct LiveActivityDenomination: Codable, Hashable, Sendable {
    var localAmount: Double
    var homeAmount: Double
}

// MARK: - Attributes

struct TiloLiveActivityAttributes: ActivityAttributes {
    var sourceCode: String
    var targetCode: String
    var sourceSymbol: String
    var targetSymbol: String
    var destinationLabel: String

    struct ContentState: Codable, Hashable {
        var rate: Double
        var denominations: [LiveActivityDenomination]
        var updatedAt: Date
        var isOffline: Bool
        var cardFeePercent: Double
    }
}

// MARK: - Cheat-sheet builder

enum TiloLiveActivityCheatSheet {
    static let locale = Locale(identifier: "en_GB")

    private static let zeroDecimalCurrencies: Set<String> = [
        "JPY", "KRW", "VND", "IDR", "CLP", "ISK", "HUF"
    ]

    /// Smart Lock Screen amounts scaled to the local (target) currency.
    static func smartDenominations(for currencyCode: String) -> [Double] {
        let code = currencyCode.uppercased()

        let highValue: Set<String> = [
            "GBP", "EUR", "USD", "CHF", "CAD", "AUD", "NZD", "SGD", "AED",
            "SAR", "QAR", "ILS", "KWD", "BHD", "OMR", "JOD", "BND"
        ]
        if highValue.contains(code) {
            return [10, 50, 100]
        }

        let mediumValue: Set<String> = [
            "CNY", "HKD", "TWD", "SEK", "NOK", "DKK", "PLN", "CZK", "MXN",
            "ZAR", "BRL", "MYR", "TRY", "EGP", "RON", "BGN", "GEL", "PEN",
            "MAD", "TND", "GHS"
        ]
        if mediumValue.contains(code) {
            return [50, 100, 500]
        }

        let lowerMedium: Set<String> = [
            "THB", "INR", "PHP", "KES", "UGX", "TZS", "NPR"
        ]
        if lowerMedium.contains(code) {
            return [100, 500, 1_000]
        }

        let lowValue: Set<String> = [
            "JPY", "KRW", "HUF", "ISK", "CLP", "ARS", "COP", "PKR", "LKR",
            "BDT", "NGN", "KZT"
        ]
        if lowValue.contains(code) {
            return [1_000, 5_000, 10_000]
        }

        let veryLowValue: Set<String> = [
            "VND", "IDR", "IRR", "LAK", "UZS", "LBP", "KHR"
        ]
        if veryLowValue.contains(code) {
            return [50_000, 100_000, 500_000]
        }

        return [10, 50, 100]
    }

    /// Home-currency cost of a local amount. `rate` is 1 source (home) = rate target (local).
    /// A card fee increases the home cost of paying that local total.
    static func homeAmount(
        localAmount: Double,
        rate: Double,
        cardFeePercent: Double
    ) -> Double {
        guard localAmount.isFinite, localAmount >= 0,
              rate.isFinite, rate > 0,
              cardFeePercent.isFinite
        else {
            return 0
        }
        let fee = min(max(cardFeePercent, 0), 25)
        return (localAmount / rate) * (1 + fee / 100)
    }

    static func makeDenominations(
        localCurrency: String,
        rate: Double,
        cardFeePercent: Double
    ) -> [LiveActivityDenomination] {
        smartDenominations(for: localCurrency).map { amount in
            LiveActivityDenomination(
                localAmount: amount,
                homeAmount: homeAmount(
                    localAmount: amount,
                    rate: rate,
                    cardFeePercent: cardFeePercent
                )
            )
        }
    }

    static func makeContentState(
        rate: Double,
        localCurrency: String,
        isOffline: Bool,
        cardFeePercent: Double,
        updatedAt: Date = Date()
    ) -> TiloLiveActivityAttributes.ContentState {
        TiloLiveActivityAttributes.ContentState(
            rate: rate,
            denominations: makeDenominations(
                localCurrency: localCurrency,
                rate: rate,
                cardFeePercent: cardFeePercent
            ),
            updatedAt: updatedAt,
            isOffline: isOffline,
            cardFeePercent: cardFeePercent
        )
    }

    static func currencySymbol(for code: String) -> String {
        switch code.uppercased() {
        case "USD", "CAD", "AUD", "NZD", "SGD", "HKD", "MXN", "ARS", "CLP", "COP":
            return "$"
        case "EUR":
            return "€"
        case "GBP":
            return "£"
        case "JPY", "CNY":
            return "¥"
        case "KRW":
            return "₩"
        case "INR":
            return "₹"
        case "RUB":
            return "₽"
        case "THB":
            return "฿"
        case "CHF":
            return "Fr"
        case "SEK", "NOK", "DKK", "ISK":
            return "kr"
        case "PLN":
            return "zł"
        case "CZK":
            return "Kč"
        case "HUF":
            return "Ft"
        case "TRY":
            return "₺"
        case "ZAR":
            return "R"
        case "BRL":
            return "R$"
        case "ILS":
            return "₪"
        case "PHP":
            return "₱"
        case "MYR":
            return "RM"
        case "IDR":
            return "Rp"
        case "VND":
            return "₫"
        case "AED":
            return "د.إ"
        case "SAR", "QAR":
            return "﷼"
        default:
            return code.uppercased()
        }
    }

    static func formatLocalAmount(_ amount: Double, currencyCode: String, symbol: String) -> String {
        let number = formatAmountNumber(amount, currencyCode: currencyCode)
        return prefixed(symbol: symbol, number: number, currencyCode: currencyCode)
    }

    static func formatHomeAmount(_ amount: Double, currencyCode: String, symbol: String) -> String {
        let number = formatAmountNumber(amount, currencyCode: currencyCode)
        return prefixed(symbol: symbol, number: number, currencyCode: currencyCode)
    }

    /// Adaptive Lock Screen / expanded Island rate: `>=100` 0–2 dp, `>=1` 2 dp, `<1` 4 dp,
    /// and magnitude-scaled decimals below `0.01` so tiny FX rates never collapse to zero.
    static func formatRate(_ rate: Double) -> String {
        guard rate.isFinite else { return "—" }
        let magnitude = abs(rate)
        if magnitude >= 100 {
            return formatDecimal(rate, fractionLength: 0...2)
        }
        if magnitude >= 1 {
            return formatDecimal(rate, fractionLength: 2...2)
        }
        if magnitude > 0 && magnitude < 0.01 {
            return formatSmallMagnitude(rate)
        }
        return formatDecimal(rate, fractionLength: 4...4)
    }

    static func formatRateLine(sourceCode: String, targetCode: String, rate: Double) -> String {
        "1 \(sourceCode) = \(formatRate(rate)) \(targetCode)"
    }

    /// Compact Island rate: `>=10_000` → `32k`, `>=100` 0–1 dp, `>=1` 2 dp, `<1` 3–4 dp.
    static func formatCompactRate(_ rate: Double) -> String {
        guard rate.isFinite else { return "—" }
        let magnitude = abs(rate)
        if magnitude >= 10_000 {
            let thousands = magnitude / 1_000
            let formatted = formatDecimal(thousands, fractionLength: 0...0)
            return rate < 0 ? "-\(formatted)k" : "\(formatted)k"
        }
        if magnitude >= 100 {
            return formatDecimal(rate, fractionLength: 0...1)
        }
        if magnitude >= 1 {
            return formatDecimal(rate, fractionLength: 2...2)
        }
        if magnitude >= 0.01 {
            return formatDecimal(rate, fractionLength: 3...3)
        }
        if magnitude > 0 {
            return formatSmallMagnitude(rate)
        }
        return formatDecimal(rate, fractionLength: 4...4)
    }

    static func compactLeadingLabel(
        sourceSymbol: String,
        targetSymbol: String,
        targetCode: String
    ) -> String {
        if sourceSymbol.count == 1 && targetSymbol.count == 1 {
            return "\(sourceSymbol)→\(targetSymbol)"
        }
        return targetCode
    }

    static func bannerOverline(destinationLabel: String) -> String {
        let trimmed = destinationLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return "TILO · LANDING MODE"
        }
        return "TILO · \(trimmed.uppercased())"
    }

    static func formatFeePill(_ percent: Double) -> String {
        let formatted = formatDecimal(percent, fractionLength: 0...1)
        return "+\(formatted)% fee"
    }

    static func cheatSheetPair(
        denomination: LiveActivityDenomination,
        localCode: String,
        localSymbol: String,
        homeCode: String,
        homeSymbol: String
    ) -> String {
        let local = formatLocalAmount(denomination.localAmount, currencyCode: localCode, symbol: localSymbol)
        let home = formatHomeAmount(denomination.homeAmount, currencyCode: homeCode, symbol: homeSymbol)
        return "\(local) → \(home)"
    }

    private static func formatAmountNumber(_ amount: Double, currencyCode: String) -> String {
        if zeroDecimalCurrencies.contains(currencyCode.uppercased()) || amount.rounded() == amount {
            return formatDecimal(amount, fractionLength: 0...0)
        }
        let magnitude = abs(amount)
        if magnitude >= 100 {
            return formatDecimal(amount, fractionLength: 0...2)
        }
        if magnitude >= 1 {
            return formatDecimal(amount, fractionLength: 2...2)
        }
        if magnitude > 0 && magnitude < 0.01 {
            return formatSmallMagnitude(amount)
        }
        return formatDecimal(amount, fractionLength: 4...4)
    }

    /// Enough decimals for values such as `0.000031` to stay non-zero, capped at 8 places.
    static func smallMagnitudeFractionDigits(for magnitude: Double) -> Int {
        let safeMagnitude = abs(magnitude)
        guard safeMagnitude > 0, safeMagnitude.isFinite else { return 4 }
        let decimals = Int(ceil(-log10(safeMagnitude))) + 2
        return max(4, min(8, decimals))
    }

    private static func formatSmallMagnitude(_ value: Double) -> String {
        let digits = smallMagnitudeFractionDigits(for: value)
        return formatDecimal(value, fractionLength: 0...digits)
    }

    private static func formatDecimal(_ value: Double, fractionLength: ClosedRange<Int>) -> String {
        value.formatted(
            .number
                .locale(locale)
                .grouping(.automatic)
                .precision(.fractionLength(fractionLength))
        )
    }

    private static func prefixed(symbol: String, number: String, currencyCode: String) -> String {
        if symbol == currencyCode.uppercased() || symbol.count > 2 {
            return "\(symbol) \(number)"
        }
        let noSpace: Set<String> = ["$", "€", "£", "¥", "₩", "₹", "₽", "฿", "₺", "₪", "₱", "₫"]
        if noSpace.contains(symbol) {
            return "\(symbol)\(number)"
        }
        return "\(symbol) \(number)"
    }
}
