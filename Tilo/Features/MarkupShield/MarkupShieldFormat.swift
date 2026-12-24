//
//  MarkupShieldFormat.swift
//  Tilo
//
//  Cached en-GB formatters for Terminal Check amounts and percents.
//

import Foundation

enum MarkupShieldFormat {
    static let locale = Locale(identifier: "en_GB")

    private static let zeroDecimalCurrencies: Set<String> = [
        "JPY", "KRW", "VND", "IDR", "CLP"
    ]

    private static let amountFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return formatter
    }()

    private static let zeroDecimalFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 0
        return formatter
    }()

    private static let percentFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 1
        formatter.maximumFractionDigits = 1
        return formatter
    }()

    private static let compactPercentFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 1
        return formatter
    }()

    private static let inputFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.maximumFractionDigits = 4
        return formatter
    }()

    static func amount(_ value: Double, currencyCode: String) -> String {
        let formatter = zeroDecimalCurrencies.contains(currencyCode)
            ? zeroDecimalFormatter
            : amountFormatter
        let number = formatter.string(from: NSNumber(value: value))
            ?? String(format: zeroDecimalCurrencies.contains(currencyCode) ? "%.0f" : "%.2f", value)
        let symbol = currencySymbol(for: currencyCode)
        if symbol == currencyCode {
            return "\(number) \(currencyCode)"
        }
        return "\(symbol)\(number)"
    }

    static func plainAmount(_ value: Double, currencyCode: String) -> String {
        let formatter = zeroDecimalCurrencies.contains(currencyCode)
            ? zeroDecimalFormatter
            : amountFormatter
        return formatter.string(from: NSNumber(value: value))
            ?? String(format: zeroDecimalCurrencies.contains(currencyCode) ? "%.0f" : "%.2f", value)
    }

    static func percent(_ value: Double) -> String {
        let number = percentFormatter.string(from: NSNumber(value: value))
            ?? String(format: "%.1f", value)
        return "\(number)%"
    }

    static func compactPercent(_ value: Double) -> String {
        let number = compactPercentFormatter.string(from: NSNumber(value: abs(value)))
            ?? String(format: "%g", abs(value))
        return "\(number)%"
    }

    static func signedPercent(_ value: Double) -> String {
        let formatted = percent(abs(value))
        if value > 0.05 {
            return "+\(formatted)"
        }
        if value < -0.05 {
            return "−\(formatted)"
        }
        return percent(0)
    }

    static func parseAmount(_ text: String) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        if let number = inputFormatter.number(from: trimmed) {
            return number.doubleValue
        }
        let normalised = trimmed
            .replacingOccurrences(of: ",", with: "")
            .replacingOccurrences(of: "£", with: "")
            .replacingOccurrences(of: "€", with: "")
            .replacingOccurrences(of: "$", with: "")
        return Double(normalised)
    }

    static func currencySymbol(for code: String) -> String {
        switch code {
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
        case "PHP": return "₱"
        case "MYR": return "RM"
        case "IDR": return "Rp"
        case "VND": return "₫"
        default: return code
        }
    }
}
