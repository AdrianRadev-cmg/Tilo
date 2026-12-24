//
//  TiloLiveActivityAttributes.swift
//  TiloWidget
//
//  Shared ActivityKit attributes and cheat-sheet builder for Landing Mode.
//  Keep this file identical to Tilo/Shared/TiloLiveActivityAttributes.swift.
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

    private static let rateFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return formatter
    }()

    private static let compactRateFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        formatter.minimumFractionDigits = 1
        formatter.maximumFractionDigits = 1
        return formatter
    }()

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
        case "AED", "SAR", "QAR":
            return "﷼"
        default:
            return code.uppercased()
        }
    }

    static func formatLocalAmount(_ amount: Double, currencyCode: String, symbol: String) -> String {
        let number = formatNumber(amount, currencyCode: currencyCode)
        return prefixed(symbol: symbol, number: number, currencyCode: currencyCode)
    }

    static func formatHomeAmount(_ amount: Double, currencyCode: String, symbol: String) -> String {
        let number: String
        if zeroDecimalCurrencies.contains(currencyCode.uppercased()), amount >= 100 {
            number = groupingFormatter.string(from: NSNumber(value: amount.rounded()))
                ?? String(format: "%.0f", amount)
        } else {
            number = twoDecimalFormatter.string(from: NSNumber(value: amount))
                ?? String(format: "%.2f", amount)
        }
        return prefixed(symbol: symbol, number: number, currencyCode: currencyCode)
    }

    static func formatRateLine(sourceCode: String, targetCode: String, rate: Double) -> String {
        let formatted = rateFormatter.string(from: NSNumber(value: rate))
            ?? String(format: "%.2f", rate)
        return "1 \(sourceCode) = \(formatted) \(targetCode)"
    }

    static func formatCompactRate(_ rate: Double) -> String {
        compactRateFormatter.string(from: NSNumber(value: rate))
            ?? String(format: "%.1f", rate)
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

    private static func formatNumber(_ amount: Double, currencyCode: String) -> String {
        if zeroDecimalCurrencies.contains(currencyCode.uppercased()) || amount.rounded() == amount {
            return groupingFormatter.string(from: NSNumber(value: amount))
                ?? String(format: "%.0f", amount)
        }
        return twoDecimalFormatter.string(from: NSNumber(value: amount))
            ?? String(format: "%.2f", amount)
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
