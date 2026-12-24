//
//  CurrencyStamp.swift
//  Tilo
//
//  Deterministic collectible currency stamps: FNV-1a appearance, region codes,
//  and British English formatting for the Currency Passport.
//

import SwiftUI

// MARK: - Appearance

enum CurrencyStampSilhouette: String, CaseIterable, Codable, Sendable {
    case stadiumOval
    case roundedRect
    case circleSeal
    case roundedHexagon

    /// Width ÷ height for the stamp body.
    var aspectRatio: CGFloat {
        switch self {
        case .stadiumOval: return 1.45
        case .roundedRect: return 1.35
        case .circleSeal: return 1.0
        case .roundedHexagon: return 1.12
        }
    }
}

enum CurrencyStampInk: String, CaseIterable, Codable, Sendable {
    case terracotta
    case sterlingBlue
    case sageMint
    case warmOchre
    case lavenderMist
    case roseQuartz

    var hex: String {
        switch self {
        case .terracotta: return "E88B73"
        case .sterlingBlue: return "7FB4E8"
        case .sageMint: return "7CC7A4"
        case .warmOchre: return "E3B86F"
        case .lavenderMist: return "BFA8F5"
        case .roseQuartz: return "E094B2"
        }
    }

    var color: Color { Color(passportHex: hex) }
}

struct CurrencyStampAppearance: Equatable, Sendable {
    let silhouette: CurrencyStampSilhouette
    let ink: CurrencyStampInk
    /// Hand-stamped tilt in degrees, applied to the silhouette only.
    let tiltDegrees: Double

    var inkColor: Color { ink.color }
}

// MARK: - FNV-1a 64-bit

enum CurrencyStampHash {
    static let offsetBasis: UInt64 = 0xcbf29ce484222325
    static let prime: UInt64 = 0x100000001b3

    static let tiltOptions: [Double] = [-3.2, -1.6, 0, 1.6, 3.2]

    /// FNV-1a 64-bit over UTF-8 bytes. Never uses `String.hashValue`.
    static func fnv1a64(_ string: String) -> UInt64 {
        var hash = offsetBasis
        for byte in string.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* prime
        }
        return hash
    }

    static func appearance(for currencyCode: String) -> CurrencyStampAppearance {
        let hash = fnv1a64(currencyCode)
        let silhouettes = CurrencyStampSilhouette.allCases
        let inks = CurrencyStampInk.allCases
        let silhouette = silhouettes[Int(hash % UInt64(silhouettes.count))]
        let ink = inks[Int((hash / UInt64(silhouettes.count)) % UInt64(inks.count))]
        let tilt = tiltOptions[Int((hash / 64) % UInt64(tiltOptions.count))]
        return CurrencyStampAppearance(silhouette: silhouette, ink: ink, tiltDegrees: tilt)
    }
}

// MARK: - Stamp record

struct CurrencyStamp: Identifiable, Codable, Equatable, Hashable, Sendable {
    var id: String { currencyCode }

    let currencyCode: String
    var currencyName: String
    var firstStampedAt: Date
    var lastConvertedAt: Date
    var conversionCount: Int
    /// Units of this currency per 1 unit of `quoteCurrencyCode` at first stamp.
    var rateWhenStamped: Double
    var quoteCurrencyCode: String

    var appearance: CurrencyStampAppearance {
        CurrencyStampHash.appearance(for: currencyCode)
    }

    var regionCode: String {
        CurrencyPassportRegion.code(for: currencyCode)
    }

    var symbol: String {
        BanknoteCatalog.currencySymbol(for: currencyCode)
    }

    var calendarYear: Int {
        Calendar(identifier: .gregorian).component(.year, from: firstStampedAt)
    }
}

// MARK: - Region

enum CurrencyPassportRegion {
    /// ISO 3166-1 alpha-2 (or a stable 2-letter stand-in) for a currency.
    static func code(for currencyCode: String) -> String {
        if let mapped = exceptions[currencyCode] {
            return mapped
        }
        let prefix = String(currencyCode.prefix(2)).uppercased()
        return prefix.count == 2 ? prefix : "XX"
    }

    private static let exceptions: [String: String] = [
        "EUR": "EU",
        "XAF": "XA",
        "XOF": "XO",
        "XCD": "XC",
        "XPF": "XP",
        "XCG": "CW",
        "ANG": "AN",
        "CUC": "CU"
    ]
}

// MARK: - Formatting (en-GB)

enum CurrencyPassportFormat {
    static let locale = Locale(identifier: "en_GB")

    static func stampedCountSubtitle(_ count: Int) -> String {
        switch count {
        case 0:
            return "Collect stamps as you convert"
        case 1:
            return "1 currency stamped"
        default:
            return "\(count) currencies stamped"
        }
    }

    static func latestLine(code: String, date: Date) -> String {
        "Latest · \(code) on \(dayMonthFormatter.string(from: date))"
    }

    static func metadataDateRate(date: Date, rate: Double) -> String {
        "\(monthYearFormatter.string(from: date)) · \(compactRate(rate))"
    }

    static func longDate(_ date: Date) -> String {
        longDateFormatter.string(from: date)
    }

    static func compactRate(_ rate: Double) -> String {
        let digits: Int
        if abs(rate) >= 100 {
            digits = 1
        } else if abs(rate) >= 10 {
            digits = 2
        } else {
            digits = 4
        }
        return rate.formatted(
            .number
                .precision(.fractionLength(digits))
                .locale(locale)
        )
    }

    static func detailRate(_ rate: Double) -> String {
        let digits = abs(rate) >= 100 ? 2 : 4
        return rate.formatted(
            .number
                .precision(.fractionLength(digits))
                .locale(locale)
        )
    }

    static func deltaPercent(_ stamped: Double, current: Double) -> Double? {
        guard stamped != 0, stamped.isFinite, current.isFinite else { return nil }
        return ((current - stamped) / stamped) * 100
    }

    static func deltaCopy(_ percent: Double) -> String {
        let formatted = abs(percent).formatted(
            .number
                .precision(.fractionLength(1))
                .locale(locale)
        )
        if percent > 0.05 {
            return "+\(formatted)%"
        }
        if percent < -0.05 {
            return "−\(formatted)%"
        }
        return "0.0%"
    }

    private static let dayMonthFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateFormat = "d MMM"
        return formatter
    }()

    private static let monthYearFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateFormat = "MMM yyyy"
        return formatter
    }()

    private static let longDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.dateFormat = "d MMM yyyy"
        return formatter
    }()
}

// MARK: - Canvas

enum CurrencyPassportCanvas {
    static let gradient = LinearGradient(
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
}

extension Color {
    init(passportHex hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        self.init(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }
}
