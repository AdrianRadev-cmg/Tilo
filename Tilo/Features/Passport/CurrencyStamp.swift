//
//  CurrencyStamp.swift
//  Tilo
//
//  Deterministic collectible currency stamps: FNV-1a appearance, curated
//  banknote palettes, region codes, and British English formatting.
//

import SwiftUI

// MARK: - Appearance

enum CurrencyStampSilhouette: String, CaseIterable, Codable, Sendable {
    case stadiumOval
    case roundedRect
    case circleSeal
    case roundedHexagon
    case perforatedPostage

    /// Width ÷ height for the stamp body.
    var aspectRatio: CGFloat {
        switch self {
        case .stadiumOval: return 1.44
        case .roundedRect: return 1.36
        case .circleSeal: return 1.0
        case .roundedHexagon: return 1.12
        case .perforatedPostage: return 1.18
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

// MARK: - Palette

struct CurrencyStampPalette: Equatable, Sendable {
    let name: String
    let inkHex: String
    let secondaryHex: String
    let washHex: String
    let foilHex: String

    var ink: Color { Color(passportHex: inkHex) }
    var secondary: Color { Color(passportHex: secondaryHex) }
    var wash: Color { Color(passportHex: washHex) }
    var foil: Color { Color(passportHex: foilHex) }

    static func forCurrency(_ code: String) -> CurrencyStampPalette {
        let normalised = code.uppercased()
        if let curated = curated[normalised] {
            return curated
        }
        let index = Int(CurrencyStampHash.fnv1a64(normalised) % 6)
        return fallbacks[index]
    }

    private static let curated: [String: CurrencyStampPalette] = [
        "GBP": .init(name: "Royal Navy & Sovereign Gold", inkHex: "E5C16C", secondaryHex: "79A8F2", washHex: "1E3A6E", foilHex: "F2D78E"),
        "JPY": .init(name: "Vermilion Torii & Warm Ivory", inkHex: "F2746B", secondaryHex: "F4E5CE", washHex: "7A1F24", foilHex: "F8A59E"),
        "EUR": .init(name: "Deep Cobalt & Champagne Gold", inkHex: "7FB2FF", secondaryHex: "E8C97A", washHex: "1A3775", foilHex: "B3D1FF"),
        "USD": .init(name: "Treasury Emerald & Parchment", inkHex: "5FD19B", secondaryHex: "E9DFC4", washHex: "154A36", foilHex: "9BE5C0"),
        "THB": .init(name: "Siam Gold & Deep Teal", inkHex: "F0BE5C", secondaryHex: "5AC4C2", washHex: "13474C", foilHex: "F7D894"),
        "CHF": .init(name: "Alpine Crimson & Slate", inkHex: "F4707A", secondaryHex: "C4CFDE", washHex: "6E1D28", foilHex: "F9A3AA"),
        "VND": .init(name: "Jade Green & Burnished Copper", inkHex: "5CD4A8", secondaryHex: "E89C6B", washHex: "144938", foilHex: "99E7C9"),
        "AUD": .init(name: "Southern Ochre & Ocean Navy", inkHex: "F0A85B", secondaryHex: "73B4E8", washHex: "5A3214", foilHex: "F7C894"),
        "CAD": .init(name: "Maple Crimson & Boreal Pine", inkHex: "F26E63", secondaryHex: "6CC99A", washHex: "691E1C", foilHex: "F8A39B"),
        "SGD": .init(name: "Orchid Rose & Sovereign Gold", inkHex: "E882B4", secondaryHex: "E8C46D", washHex: "591D42", foilHex: "F4B3D3"),
        "AED": .init(name: "Desert Gold & Deep Emerald", inkHex: "EBC367", secondaryHex: "58C996", washHex: "154533", foilHex: "F6DC9D"),
        "KRW": .init(name: "Hanbok Indigo & Coral", inkHex: "8CA8FF", secondaryHex: "F28479", washHex: "1E2D6B", foilHex: "BDCBFF"),
        "MXN": .init(name: "Terracotta & Riviera Turquoise", inkHex: "F08A65", secondaryHex: "54C9C2", washHex: "612A19", foilHex: "F7B59C")
    ]

    static let fallbacks: [CurrencyStampPalette] = [
        .init(name: "Aegean Cerulean", inkHex: "6EB8F5", secondaryHex: "E5C87B", washHex: "183B66", foilHex: "A8D5FA"),
        .init(name: "Saffron Amber", inkHex: "F0B454", secondaryHex: "84BFE8", washHex: "593A12", foilHex: "F7D091"),
        .init(name: "Botanical Verdigris", inkHex: "56CFAF", secondaryHex: "E8C178", washHex: "14473D", foilHex: "94E3CE"),
        .init(name: "Venetian Coral", inkHex: "F27B72", secondaryHex: "EED6B5", washHex: "662220", foilHex: "F8AEA8"),
        .init(name: "Atlas Periwinkle", inkHex: "95A4FA", secondaryHex: "E3C57E", washHex: "242B66", foilHex: "C2CBFD"),
        .init(name: "Sahara Copper", inkHex: "E89968", secondaryHex: "72C4B8", washHex: "592F17", foilHex: "F3BF9E")
    ]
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

    var palette: CurrencyStampPalette {
        CurrencyStampPalette.forCurrency(currencyCode)
    }

    var regionCode: String {
        CurrencyPassportRegion.code(for: currencyCode)
    }

    var countryName: String {
        CurrencyPassportRegion.countryName(for: regionCode)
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

    static func countryName(for regionCode: String) -> String {
        if regionCode == "EU" { return "Europe" }
        if regionCode == "XA" { return "Central Africa" }
        if regionCode == "XO" { return "West Africa" }
        if regionCode == "XC" { return "East Caribbean" }
        if regionCode == "XP" { return "French Pacific" }
        return Locale(identifier: "en_GB").localizedString(forRegionCode: regionCode) ?? regionCode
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

    static func travellerSummary(currencies: Int, regions: Int, sinceYear: Int?) -> String {
        let currencyWord = currencies == 1 ? "currency" : "currencies"
        let regionWord = regions == 1 ? "region" : "regions"
        if let sinceYear {
            return "\(currencies) \(currencyWord) stamped across \(regions) \(regionWord) since \(sinceYear)"
        }
        return "Convert any currency to collect your first stamp"
    }

    static func latestLine(code: String, date: Date) -> String {
        "Latest · \(code) on \(dayMonth(date))"
    }

    static func metadataDateRate(date: Date, rate: Double) -> String {
        "\(compactRate(rate)) · \(dayMonth(date))"
    }

    static func longDate(_ date: Date) -> String {
        date.formatted(
            Date.FormatStyle()
                .day()
                .month(.abbreviated)
                .year()
                .locale(locale)
        )
    }

    static func longMonthDate(_ date: Date) -> String {
        date.formatted(
            Date.FormatStyle()
                .day()
                .month(.wide)
                .year()
                .locale(locale)
        )
    }

    static func dayMonth(_ date: Date) -> String {
        date.formatted(
            Date.FormatStyle()
                .day()
                .month(.abbreviated)
                .locale(locale)
        )
    }

    static func monthYear(_ date: Date) -> String {
        date.formatted(
            Date.FormatStyle()
                .month(.abbreviated)
                .year()
                .locale(locale)
        )
    }

    static func microStampDate(_ date: Date) -> String {
        let month = date.formatted(
            Date.FormatStyle()
                .month(.abbreviated)
                .locale(locale)
        )
        .uppercased()
        let year = date.formatted(
            Date.FormatStyle()
                .year(.twoDigits)
                .locale(locale)
        )
        return "\(month) \(year)"
    }

    static func relativeDay(_ date: Date, now: Date = Date()) -> String {
        let calendar = Calendar(identifier: .gregorian)
        if calendar.isDate(date, inSameDayAs: now) {
            return "Today"
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(date, inSameDayAs: yesterday) {
            return "Yesterday"
        }
        return longDate(date)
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

    static func wiseRate(_ rate: Double) -> String {
        let magnitude = abs(rate)
        let digits: Int
        if magnitude >= 100 {
            digits = 2
        } else if magnitude >= 0.01 {
            digits = 4
        } else {
            digits = 6
        }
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
}

// MARK: - Colour tokens

enum PassportTheme {
    static let canvas = Color(red: 0.043, green: 0.047, blue: 0.063) // #0B0C10
    static let cover = Color(red: 0.059, green: 0.082, blue: 0.141) // #0F1524
    static let card = Color(red: 0.086, green: 0.094, blue: 0.122) // #16181F
    static let shareCanvas = Color(red: 0.047, green: 0.055, blue: 0.078) // #0C0E14
    static let detailCanvas = Color(passportHex: "101218")
    static let gold = Color(red: 0.910, green: 0.784, blue: 0.447) // #E8C872
    static let emerald = Color(red: 0.373, green: 0.820, blue: 0.608) // #5FD19B
    static let cobalt = Color(red: 0.498, green: 0.698, blue: 1.000) // #7FB2FF
    static let coral = Color(red: 0.949, green: 0.482, blue: 0.447) // #F27B72
    static let primaryText = Color(red: 0.961, green: 0.969, blue: 0.980) // #F5F7FA
    static let secondaryText = Color(red: 0.639, green: 0.667, blue: 0.722) // #A3AAB8
    static let tertiaryText = Color(red: 0.510, green: 0.541, blue: 0.600) // #828A99
    static let coverTop = Color(passportHex: "121A2E")
    static let coverMid = Color(passportHex: "0D1322")
    static let coverBottom = Color(passportHex: "0A0E18")
    static let sharePlaque = Color(passportHex: "141720")
    static let shareVignette = Color(passportHex: "131D36")
    static let entrySurface = Color(passportHex: "0D0D14")
}

enum CurrencyPassportCanvas {
    static let gradient = LinearGradient(
        colors: [PassportTheme.canvas, PassportTheme.canvas],
        startPoint: .top,
        endPoint: .bottom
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
