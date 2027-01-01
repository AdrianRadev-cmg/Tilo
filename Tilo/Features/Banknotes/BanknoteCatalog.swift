//
//  BanknoteCatalog.swift
//  Tilo
//
//  Curated circulating banknotes for the top travel currencies, with a
//  fallback generator so every Tilo currency can render a pocket stack.
//

import Foundation

enum BanknoteInkPolarity: String, Equatable, Sendable {
    /// Light text on a dark note surface.
    case light
    /// Dark text on a light note surface.
    case dark
}

struct BanknoteRGB: Equatable, Sendable {
    let red: Double
    let green: Double
    let blue: Double

    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        red = Double((value >> 16) & 0xFF) / 255
        green = Double((value >> 8) & 0xFF) / 255
        blue = Double(value & 0xFF) / 255
    }

    var relativeLuminance: Double {
        func linearised(_ channel: Double) -> Double {
            channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linearised(red) + 0.7152 * linearised(green) + 0.0722 * linearised(blue)
    }
}

struct Banknote: Identifiable, Equatable, Hashable, Sendable {
    let currencyCode: String
    let denomination: Double
    let primaryHex: String
    let secondaryHex: String
    let inkPolarity: BanknoteInkPolarity

    var id: String { "\(currencyCode)-\(Self.denominationKey(denomination))" }

    var inkHex: String {
        inkPolarity == .light ? BanknoteCatalog.lightInkHex : BanknoteCatalog.darkInkHex
    }

    var primaryContrastRatio: Double {
        BanknoteCatalog.contrastRatio(surfaceHex: primaryHex, inkPolarity: inkPolarity)
    }

    var secondaryContrastRatio: Double {
        BanknoteCatalog.contrastRatio(surfaceHex: secondaryHex, inkPolarity: inkPolarity)
    }

    private static func denominationKey(_ value: Double) -> String {
        if value.rounded() == value {
            return String(Int(value))
        }
        return String(value)
    }
}

struct BanknoteSeries: Equatable, Sendable {
    let currencyCode: String
    let notes: [Banknote]
    let isCurated: Bool
}

/// Running pocket tally of physical notes.
struct BanknoteCashCounter: Equatable, Sendable {
    private(set) var noteCount: Int = 0
    private(set) var total: Double = 0

    mutating func add(denomination: Double) {
        guard denomination > 0, denomination.isFinite else { return }
        noteCount += 1
        total += denomination
    }

    mutating func clear() {
        noteCount = 0
        total = 0
    }
}

enum BanknoteCatalog {
    static let lightInkHex = "F7F4EE"
    static let darkInkHex = "141414"
    static let minimumContrastRatio = 4.5

    static let curatedCurrencyCodes: [String] = [
        "USD", "EUR", "GBP", "JPY", "THB", "VND", "SGD", "HKD", "AUD", "CAD",
        "CHF", "NZD", "KRW", "TWD", "MYR", "IDR", "PHP", "INR", "AED", "SAR",
        "TRY", "MXN", "BRL", "PLN", "CZK", "HUF", "SEK", "NOK", "DKK", "ISK",
        "ZAR", "MAD", "EGP", "COP", "PEN", "CLP", "ARS", "CNY", "ILS", "QAR"
    ]

    static func series(for currencyCode: String) -> BanknoteSeries {
        let code = currencyCode.uppercased()
        if let notes = curated[code] {
            return BanknoteSeries(currencyCode: code, notes: notes, isCurated: true)
        }
        return fallbackSeries(for: code)
    }

    static func fallbackSeries(for currencyCode: String) -> BanknoteSeries {
        let code = currencyCode.uppercased()
        let values = fallbackDenominations(for: code)
        let palette = fallbackPalette(for: code)
        let notes = values.enumerated().map { index, value in
            let swatch = palette[index % palette.count]
            return Banknote(
                currencyCode: code,
                denomination: value,
                primaryHex: swatch.primary,
                secondaryHex: swatch.secondary,
                inkPolarity: swatch.ink
            )
        }
        return BanknoteSeries(currencyCode: code, notes: notes, isCurated: false)
    }

    static func contrastRatio(surfaceHex: String, inkPolarity: BanknoteInkPolarity) -> Double {
        let inkHex = inkPolarity == .light ? lightInkHex : darkInkHex
        return contrastRatio(surfaceHex: surfaceHex, inkHex: inkHex)
    }

    static func contrastRatio(surfaceHex: String, inkHex: String) -> Double {
        let surface = BanknoteRGB(hex: surfaceHex).relativeLuminance
        let ink = BanknoteRGB(hex: inkHex).relativeLuminance
        let lighter = max(surface, ink)
        let darker = min(surface, ink)
        return (lighter + 0.05) / (darker + 0.05)
    }

    static func formatDenomination(_ value: Double, currencyCode: String) -> String {
        let formatter = value.rounded() == value ? integerAmountFormatter : decimalAmountFormatter
        let amount = formatter.string(from: NSNumber(value: value)) ?? String(Int(value))
        return prefixedAmount(amount, currencyCode: currencyCode)
    }

    static func formatConverted(_ value: Double, currencyCode: String) -> String {
        let formatter = zeroDecimalCurrencies.contains(currencyCode) ? integerAmountFormatter : decimalAmountFormatter
        let amount = formatter.string(from: NSNumber(value: value)) ?? String(format: "%.2f", value)
        return prefixedAmount(amount, currencyCode: currencyCode)
    }

    static func formatRate(_ rate: Double) -> String {
        rateFormatter.string(from: NSNumber(value: rate)) ?? String(format: "%.4f", rate)
    }

    static func formatTimestamp(_ date: Date) -> String {
        timestampFormatter.string(from: date)
    }

    static func iso8601String(from date: Date) -> String {
        iso8601Formatter.string(from: date)
    }

    private static func prefixedAmount(_ amount: String, currencyCode: String) -> String {
        let symbol = currencySymbol(for: currencyCode)
        if symbol == currencyCode {
            return "\(amount) \(currencyCode)"
        }
        return "\(symbol)\(amount)"
    }

    static func currencySymbol(for code: String) -> String {
        switch code {
        case "USD", "CAD", "AUD", "NZD", "SGD", "HKD", "MXN", "ARS", "CLP", "COP": return "$"
        case "EUR": return "€"
        case "GBP": return "£"
        case "JPY", "CNY": return "¥"
        case "KRW": return "₩"
        case "INR": return "₹"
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
        case "AED": return "د.إ"
        case "SAR", "QAR": return "﷼"
        case "PHP": return "₱"
        case "MYR": return "RM"
        case "IDR": return "Rp"
        case "VND": return "₫"
        case "EGP": return "E£"
        case "MAD": return "DH"
        case "PEN": return "S/"
        case "TWD": return "NT$"
        default: return code
        }
    }

    static func currency(for code: String) -> Currency {
        Currency.mockData.first { $0.code == code } ?? Currency(code: code, name: code, flag: "🏳️")
    }

    // MARK: - Fallback

    static func fallbackDenominations(for currencyCode: String) -> [Double] {
        if veryHighValue.contains(currencyCode) || highValue.contains(currencyCode) {
            return [5, 10, 20, 50, 100]
        }
        if mediumValue.contains(currencyCode) {
            return [10, 20, 50, 100, 200]
        }
        if lowValue.contains(currencyCode) {
            return [1_000, 2_000, 5_000, 10_000, 20_000]
        }
        if veryLowValue.contains(currencyCode) {
            return [10_000, 20_000, 50_000, 100_000, 200_000]
        }
        return [5, 10, 20, 50, 100]
    }

    private static func fallbackPalette(for currencyCode: String) -> [(primary: String, secondary: String, ink: BanknoteInkPolarity)] {
        let palettes: [[(String, String, BanknoteInkPolarity)]] = [
            [("1F4D38", "2F6B4C", .light), ("1A365D", "2C4A7C", .light), ("6B3A6E", "4A2F6B", .light), ("7A4A1E", "5C4A32", .light), ("8B1E3F", "5A2A3A", .light)],
            [("E8D5A3", "D4C4A8", .dark), ("B8C9A8", "A8C4B0", .dark), ("9BB7C9", "C9D6E0", .dark), ("E6D2B5", "D4B896", .dark), ("C9A0A8", "E0C4C8", .dark)],
            [("0F3D2E", "1B4332", .light), ("1E3A5F", "1E4F6B", .light), ("4C1D95", "4A2F6B", .light), ("7C2D12", "8A3B2A", .light), ("234E52", "2A5A4A", .light)],
            [("F0E6C8", "E8D5A3", .dark), ("C5D5B8", "B8C9A8", .dark), ("D4C4DC", "C9A0A8", .dark), ("E8C9A8", "D4B896", .dark), ("B5D0CC", "A8C4B0", .dark)]
        ]
        let index = abs(stableHash(currencyCode)) % palettes.count
        return palettes[index]
    }

    private static func stableHash(_ string: String) -> Int {
        string.unicodeScalars.reduce(5381) { ($0 << 5) &+ $0 &+ Int($1.value) }
    }

    // MARK: - Curated circulating notes

    private static let curated: [String: [Banknote]] = [
        "USD": notes("USD", [
            (1, "1F4D38", "2F6B4C", .light),
            (5, "5B3A6E", "6B3A6E", .light),
            (10, "8A4B22", "7A4A1E", .light),
            (20, "1B4332", "2A5A4A", .light),
            (50, "8B1E3F", "6B2D4A", .light),
            (100, "1E4F6B", "234E52", .light)
        ]),
        "EUR": notes("EUR", [
            (5, "4B5563", "3F3F46", .light),
            (10, "9B2C2C", "7F1D1D", .light),
            (20, "1E4F8A", "1A365D", .light),
            (50, "B45309", "9A3412", .light),
            (100, "157A4B", "14532D", .light),
            (200, "854D0E", "7C2D12", .light)
        ]),
        "GBP": notes("GBP", [
            (5, "1E6B8A", "1E4F6B", .light),
            (10, "B45309", "9A3412", .light),
            (20, "5B3A8C", "4C1D95", .light),
            (50, "9B2C3A", "7F1D1D", .light)
        ]),
        "JPY": notes("JPY", [
            (1_000, "1E4F8A", "1A365D", .light),
            (5_000, "5B3A8C", "4C1D95", .light),
            (10_000, "8A4B22", "7C2D12", .light)
        ]),
        "THB": notes("THB", [
            (20, "157A4B", "14532D", .light),
            (50, "1E4F8A", "1A365D", .light),
            (100, "9B2C2C", "7F1D1D", .light),
            (500, "5B3A8C", "4C1D95", .light),
            (1_000, "6B5A32", "5C4A32", .light)
        ]),
        "VND": notes("VND", [
            (10_000, "8A4B22", "7A4A1E", .light),
            (20_000, "1E4F8A", "1A365D", .light),
            (50_000, "9B2C3A", "7F1D1D", .light),
            (100_000, "157A4B", "14532D", .light),
            (200_000, "9A3412", "7C2D12", .light),
            (500_000, "1E4F6B", "234E52", .light)
        ]),
        "SGD": notes("SGD", [
            (2, "5B3A8C", "4C1D95", .light),
            (5, "157A4B", "14532D", .light),
            (10, "9B2C2C", "7F1D1D", .light),
            (50, "1E4F8A", "1A365D", .light),
            (100, "B45309", "9A3412", .light)
        ]),
        "HKD": notes("HKD", [
            (10, "1E4F8A", "1A365D", .light),
            (20, "1E4F6B", "234E52", .light),
            (50, "157A4B", "14532D", .light),
            (100, "9B2C2C", "7F1D1D", .light),
            (500, "8A4B22", "7C2D12", .light),
            (1_000, "B45309", "854D0E", .light)
        ]),
        "AUD": notes("AUD", [
            (5, "5B3A8C", "6B3A6E", .light),
            (10, "1E4F8A", "1A365D", .light),
            (20, "9B2C2C", "7F1D1D", .light),
            (50, "B45309", "9A3412", .light),
            (100, "157A4B", "14532D", .light)
        ]),
        "CAD": notes("CAD", [
            (5, "1E4F8A", "1A365D", .light),
            (10, "5B3A8C", "4C1D95", .light),
            (20, "157A4B", "14532D", .light),
            (50, "9B2C2C", "7F1D1D", .light),
            (100, "8A4B22", "7A4A1E", .light)
        ]),
        "CHF": notes("CHF", [
            (10, "B45309", "9A3412", .light),
            (20, "9B2C2C", "7F1D1D", .light),
            (50, "157A4B", "14532D", .light),
            (100, "1E4F8A", "1A365D", .light),
            (200, "8A4B22", "7C2D12", .light),
            (1_000, "5B3A8C", "4C1D95", .light)
        ]),
        "NZD": notes("NZD", [
            (5, "B45309", "9A3412", .light),
            (10, "1E4F8A", "1A365D", .light),
            (20, "157A4B", "14532D", .light),
            (50, "5B3A8C", "4C1D95", .light),
            (100, "9B2C2C", "7F1D1D", .light)
        ]),
        "KRW": notes("KRW", [
            (1_000, "1E4F8A", "1A365D", .light),
            (5_000, "9B2C2C", "7F1D1D", .light),
            (10_000, "157A4B", "14532D", .light),
            (50_000, "B45309", "9A3412", .light)
        ]),
        "TWD": notes("TWD", [
            (100, "9B2C2C", "7F1D1D", .light),
            (200, "157A4B", "14532D", .light),
            (500, "8A4B22", "7A4A1E", .light),
            (1_000, "1E4F8A", "1A365D", .light),
            (2_000, "5B3A8C", "4C1D95", .light)
        ]),
        "MYR": notes("MYR", [
            (1, "1E4F8A", "1A365D", .light),
            (5, "157A4B", "14532D", .light),
            (10, "9B2C2C", "7F1D1D", .light),
            (20, "B45309", "9A3412", .light),
            (50, "1E4F6B", "234E52", .light),
            (100, "5B3A8C", "4C1D95", .light)
        ]),
        "IDR": notes("IDR", [
            (2_000, "4B5563", "3F3F46", .light),
            (5_000, "8A4B22", "7A4A1E", .light),
            (10_000, "5B3A8C", "4C1D95", .light),
            (20_000, "157A4B", "14532D", .light),
            (50_000, "1E4F8A", "1A365D", .light),
            (100_000, "9B2C2C", "7F1D1D", .light)
        ]),
        "PHP": notes("PHP", [
            (20, "B45309", "9A3412", .light),
            (50, "9B2C2C", "7F1D1D", .light),
            (100, "5B3A8C", "4C1D95", .light),
            (200, "157A4B", "14532D", .light),
            (500, "B45309", "854D0E", .light),
            (1_000, "1E4F8A", "1A365D", .light)
        ]),
        "INR": notes("INR", [
            (10, "8A4B22", "7A4A1E", .light),
            (20, "B45309", "854D0E", .light),
            (50, "1E4F6B", "234E52", .light),
            (100, "5B3A8C", "6B3A6E", .light),
            (200, "B45309", "9A3412", .light),
            (500, "6B5A32", "5C4A32", .light)
        ]),
        "AED": notes("AED", [
            (5, "8A4B22", "7A4A1E", .light),
            (10, "157A4B", "14532D", .light),
            (20, "1E4F8A", "1A365D", .light),
            (50, "5B3A8C", "4C1D95", .light),
            (100, "9B2C2C", "7F1D1D", .light),
            (200, "B45309", "9A3412", .light)
        ]),
        "SAR": notes("SAR", [
            (5, "6B3A6E", "5B3A8C", .light),
            (10, "8A4B22", "7A4A1E", .light),
            (50, "157A4B", "14532D", .light),
            (100, "9B2C2C", "7F1D1D", .light),
            (500, "1E4F8A", "1A365D", .light)
        ]),
        "TRY": notes("TRY", [
            (5, "8A4B22", "7A4A1E", .light),
            (10, "9B2C2C", "7F1D1D", .light),
            (20, "157A4B", "14532D", .light),
            (50, "B45309", "9A3412", .light),
            (100, "1E4F8A", "1A365D", .light),
            (200, "5B3A8C", "4C1D95", .light)
        ]),
        "MXN": notes("MXN", [
            (20, "1E4F8A", "1A365D", .light),
            (50, "9B2C3A", "8B1E3F", .light),
            (100, "9B2C2C", "7F1D1D", .light),
            (200, "157A4B", "14532D", .light),
            (500, "8A4B22", "7A4A1E", .light),
            (1_000, "5B3A8C", "4C1D95", .light)
        ]),
        "BRL": notes("BRL", [
            (2, "1E4F8A", "1A365D", .light),
            (5, "5B3A8C", "6B3A6E", .light),
            (10, "9B2C2C", "7F1D1D", .light),
            (20, "B45309", "9A3412", .light),
            (50, "8A4B22", "7A4A1E", .light),
            (100, "1E4F6B", "234E52", .light)
        ]),
        "PLN": notes("PLN", [
            (10, "8A4B22", "7A4A1E", .light),
            (20, "5B3A8C", "4C1D95", .light),
            (50, "1E4F8A", "1A365D", .light),
            (100, "157A4B", "14532D", .light),
            (200, "B45309", "9A3412", .light),
            (500, "6B5A32", "5C4A32", .light)
        ]),
        "CZK": notes("CZK", [
            (100, "1E4F6B", "234E52", .light),
            (200, "B45309", "9A3412", .light),
            (500, "8A4B22", "7A4A1E", .light),
            (1_000, "5B3A8C", "4C1D95", .light),
            (2_000, "157A4B", "14532D", .light),
            (5_000, "6B5A32", "5C4A32", .light)
        ]),
        "HUF": notes("HUF", [
            (500, "8A4B22", "7A4A1E", .light),
            (1_000, "1E4F8A", "1A365D", .light),
            (2_000, "8A4B22", "7C2D12", .light),
            (5_000, "6B5A32", "5C4A32", .light),
            (10_000, "5B3A8C", "4C1D95", .light),
            (20_000, "9B2C2C", "7F1D1D", .light)
        ]),
        "SEK": notes("SEK", [
            (20, "5B3A8C", "6B3A6E", .light),
            (50, "B45309", "9A3412", .light),
            (100, "1E4F8A", "1A365D", .light),
            (200, "157A4B", "14532D", .light),
            (500, "9B2C2C", "7F1D1D", .light),
            (1_000, "8A4B22", "7A4A1E", .light)
        ]),
        "NOK": notes("NOK", [
            (50, "157A4B", "14532D", .light),
            (100, "9B2C2C", "7F1D1D", .light),
            (200, "1E4F8A", "1A365D", .light),
            (500, "B45309", "9A3412", .light),
            (1_000, "5B3A8C", "4C1D95", .light)
        ]),
        "DKK": notes("DKK", [
            (50, "5B3A8C", "6B3A6E", .light),
            (100, "B45309", "9A3412", .light),
            (200, "157A4B", "14532D", .light),
            (500, "1E4F8A", "1A365D", .light),
            (1_000, "9B2C2C", "7F1D1D", .light)
        ]),
        "ISK": notes("ISK", [
            (500, "8A4B22", "7A4A1E", .light),
            (1_000, "9B2C2C", "7F1D1D", .light),
            (2_000, "1E4F8A", "1A365D", .light),
            (5_000, "157A4B", "14532D", .light),
            (10_000, "5B3A8C", "4C1D95", .light)
        ]),
        "ZAR": notes("ZAR", [
            (10, "157A4B", "14532D", .light),
            (20, "8A4B22", "7A4A1E", .light),
            (50, "9B2C2C", "7F1D1D", .light),
            (100, "1E4F8A", "1A365D", .light),
            (200, "B45309", "9A3412", .light)
        ]),
        "MAD": notes("MAD", [
            (20, "5B3A8C", "4C1D95", .light),
            (50, "157A4B", "14532D", .light),
            (100, "8A4B22", "7A4A1E", .light),
            (200, "1E4F8A", "1A365D", .light)
        ]),
        "EGP": notes("EGP", [
            (5, "1E4F8A", "1A365D", .light),
            (10, "B45309", "9A3412", .light),
            (20, "157A4B", "14532D", .light),
            (50, "9B2C2C", "7F1D1D", .light),
            (100, "5B3A8C", "4C1D95", .light),
            (200, "8A4B22", "7A4A1E", .light)
        ]),
        "COP": notes("COP", [
            (2_000, "1E4F8A", "1A365D", .light),
            (5_000, "8A4B22", "7A4A1E", .light),
            (10_000, "9B2C2C", "7F1D1D", .light),
            (20_000, "B45309", "9A3412", .light),
            (50_000, "5B3A8C", "4C1D95", .light),
            (100_000, "157A4B", "14532D", .light)
        ]),
        "PEN": notes("PEN", [
            (10, "157A4B", "14532D", .light),
            (20, "8A4B22", "7A4A1E", .light),
            (50, "9B2C2C", "7F1D1D", .light),
            (100, "1E4F8A", "1A365D", .light),
            (200, "5B3A8C", "4C1D95", .light)
        ]),
        "CLP": notes("CLP", [
            (1_000, "157A4B", "14532D", .light),
            (2_000, "5B3A8C", "4C1D95", .light),
            (5_000, "9B2C3A", "8B1E3F", .light),
            (10_000, "1E4F8A", "1A365D", .light),
            (20_000, "B45309", "9A3412", .light)
        ]),
        "ARS": notes("ARS", [
            (200, "1E4F8A", "1A365D", .light),
            (500, "157A4B", "14532D", .light),
            (1_000, "B45309", "9A3412", .light),
            (2_000, "6B5A32", "5C4A32", .light),
            (10_000, "5B3A8C", "4C1D95", .light),
            (20_000, "9B2C2C", "7F1D1D", .light)
        ]),
        "CNY": notes("CNY", [
            (1, "4B5563", "3F3F46", .light),
            (5, "5B3A8C", "4C1D95", .light),
            (10, "1E4F8A", "1A365D", .light),
            (20, "8A4B22", "7A4A1E", .light),
            (50, "157A4B", "14532D", .light),
            (100, "9B2C2C", "7F1D1D", .light)
        ]),
        "ILS": notes("ILS", [
            (20, "9B2C2C", "7F1D1D", .light),
            (50, "157A4B", "14532D", .light),
            (100, "B45309", "9A3412", .light),
            (200, "1E4F8A", "1A365D", .light)
        ]),
        "QAR": notes("QAR", [
            (1, "8A4B22", "7A4A1E", .light),
            (5, "1E4F6B", "234E52", .light),
            (10, "157A4B", "14532D", .light),
            (50, "9B2C3A", "8B1E3F", .light),
            (100, "B45309", "854D0E", .light),
            (500, "1E4F8A", "1A365D", .light)
        ])
    ]

    private static func notes(
        _ code: String,
        _ rows: [(Double, String, String, BanknoteInkPolarity)]
    ) -> [Banknote] {
        rows.map { value, primary, secondary, ink in
            Banknote(
                currencyCode: code,
                denomination: value,
                primaryHex: primary,
                secondaryHex: secondary,
                inkPolarity: ink
            )
        }
    }

    private static let zeroDecimalCurrencies: Set<String> = [
        "JPY", "KRW", "VND", "IDR", "CLP", "ISK", "HUF", "TWD", "UGX", "RWF",
        "XAF", "XOF", "XPF", "KMF", "DJF", "GNF", "PYG", "VUV", "BIF"
    ]

    private static let integerAmountFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = 0
        return formatter
    }()

    private static let decimalAmountFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        return formatter
    }()

    private static let rateFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 4
        formatter.maximumFractionDigits = 4
        return formatter
    }()

    private static let timestampFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()

    private static let iso8601Formatter = ISO8601DateFormatter()

    private static let veryHighValue: Set<String> = ["KWD", "BHD", "OMR", "JOD", "GBP"]
    private static let highValue: Set<String> = [
        "EUR", "USD", "CHF", "CAD", "AUD", "NZD", "SGD", "AED", "SAR", "QAR",
        "ILS", "BND", "BSD", "PAB", "FJD", "BWP", "AZN", "RON", "GEL",
        "PEN", "BOB", "GTQ", "UAH", "RSD", "JMD", "BBD", "TTD", "MUR", "MVR"
    ]
    private static let mediumValue: Set<String> = [
        "CNY", "HKD", "TWD", "SEK", "NOK", "DKK", "PLN", "CZK", "MXN", "ZAR",
        "BRL", "INR", "THB", "MYR", "PHP", "TRY", "EGP", "RUB", "MDL", "MKD",
        "DOP", "HNL", "NIO", "MAD", "TND", "KES", "UGX", "TZS", "GHS", "NAD"
    ]
    private static let lowValue: Set<String> = [
        "JPY", "KRW", "HUF", "ISK", "CLP", "ARS", "COP", "PKR", "LKR", "BDT",
        "MMK", "NGN", "AMD", "KZT", "KGS", "ALL", "RWF", "BIF", "DJF", "GNF",
        "KMF", "MGA", "PYG", "KHR", "MNT"
    ]
    private static let veryLowValue: Set<String> = [
        "VND", "IDR", "IRR", "LAK", "UZS", "SLL", "LBP", "SYP", "STN", "VES"
    ]
}
