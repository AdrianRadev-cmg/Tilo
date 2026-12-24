//
//  MarkupShieldFormat.swift
//  Tilo
//
//  Cached en-GB formatters for Terminal Check amounts and percents.
//

import Foundation

enum MarkupShieldFormat {
    static let locale = Locale(identifier: "en_GB")

    static let zeroDecimalCurrencies: Set<String> = [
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

    private static let rateFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        formatter.minimumFractionDigits = 4
        formatter.maximumFractionDigits = 4
        return formatter
    }()

    private static let smallRateFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = locale
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        formatter.minimumFractionDigits = 4
        formatter.maximumFractionDigits = 6
        return formatter
    }()

    private static let currentLocaleInputFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale.current
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        return formatter
    }()

    static func amount(_ value: Double, currencyCode: String) -> String {
        let formatter = isZeroDecimal(currencyCode) ? zeroDecimalFormatter : amountFormatter
        let number = formatter.string(from: NSNumber(value: value))
            ?? String(format: isZeroDecimal(currencyCode) ? "%.0f" : "%.2f", value)
        let symbol = currencySymbol(for: currencyCode)
        if symbol == currencyCode {
            return "\(number) \(currencyCode)"
        }
        return "\(symbol)\(number)"
    }

    static func plainAmount(_ value: Double, currencyCode: String) -> String {
        let formatter = isZeroDecimal(currencyCode) ? zeroDecimalFormatter : amountFormatter
        return formatter.string(from: NSNumber(value: value))
            ?? String(format: isZeroDecimal(currencyCode) ? "%.0f" : "%.2f", value)
    }

    static func exchangeRate(_ rate: Double) -> String {
        let formatter = abs(rate) < 0.01 ? smallRateFormatter : rateFormatter
        let fallback = abs(rate) < 0.01
            ? String(format: "%.6f", rate)
            : String(format: "%.4f", rate)
        return formatter.string(from: NSNumber(value: rate)) ?? fallback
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

    static func placeholder(for currencyCode: String) -> String {
        isZeroDecimal(currencyCode) ? "0" : "0.00"
    }

    static func isZeroDecimal(_ currencyCode: String) -> Bool {
        zeroDecimalCurrencies.contains(currencyCode)
    }

    /// Parses typed amounts from `.decimalPad`, including comma-decimal locales.
    static func parseAmount(_ text: String) -> Double? {
        var token = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\u{00A0}", with: "")
            .replacingOccurrences(of: "\u{202F}", with: "")
            .replacingOccurrences(of: " ", with: "")

        guard !token.isEmpty else { return nil }

        for symbol in ["£", "€", "$", "¥", "₩"] {
            token = token.replacingOccurrences(of: symbol, with: "")
        }
        token = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else { return nil }

        if let current = currentLocaleInputFormatter.number(from: token) {
            return current.doubleValue
        }

        if let parsed = PriceTextParser.parseAmount(token) {
            return parsed
        }

        if let loneCommaDecimal = parseLoneCommaDecimal(token) {
            return loneCommaDecimal
        }

        return Double(token.replacingOccurrences(of: ",", with: ""))
    }

    static func currencySymbol(for code: String) -> String {
        BanknoteCatalog.currencySymbol(for: code)
    }

    /// `"95,40"` / `"2,5"` with no `.` is a decimal comma, never a thousands group.
    private static func parseLoneCommaDecimal(_ token: String) -> Double? {
        guard !token.contains("."), token.contains(",") else { return nil }
        let parts = token.split(separator: ",", omittingEmptySubsequences: false)
        guard parts.count == 2,
              parts[0].allSatisfy(\.isNumber),
              (1...2).contains(parts[1].count),
              parts[1].allSatisfy(\.isNumber)
        else {
            return nil
        }
        return Double("\(parts[0]).\(parts[1])")
    }
}
