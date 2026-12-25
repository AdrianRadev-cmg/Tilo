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

    var enamelTopHex: String { enamelTokens.top }
    var enamelBottomHex: String { enamelTokens.bottom }
    var bezelLightHex: String { enamelTokens.bezelLight }
    var bezelDarkHex: String { enamelTokens.bezelDark }
    var glowHex: String { enamelTokens.glow }

    var enamelTop: Color { Color(passportHex: enamelTopHex) }
    var enamelBottom: Color { Color(passportHex: enamelBottomHex) }
    var bezelLight: Color { Color(passportHex: bezelLightHex) }
    var bezelDark: Color { Color(passportHex: bezelDarkHex) }
    var glow: Color { Color(passportHex: glowHex) }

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

    private var enamelTokens: (top: String, bottom: String, bezelLight: String, bezelDark: String, glow: String) {
        switch name {
        case "Vermilion Torii & Warm Ivory":
            return ("FF4D5E", "9F1239", "F2D78E", "8A6A2A", "FF4D5E")
        case "Royal Navy & Sovereign Gold":
            return ("3B82F6", "172554", "E5C16C", "7A5A22", "3B82F6")
        case "Siam Gold & Deep Teal":
            return ("10B981", "064E3B", "F0BE5C", "8A6420", "10B981")
        case "Deep Cobalt & Champagne Gold":
            return ("4F46E5", "1E1B4B", "E8C97A", "8A7030", "4F46E5")
        case "Treasury Emerald & Parchment":
            return ("14B8A6", "064E3B", "D8E0EA", "6B7280", "14B8A6")
        case "Alpine Crimson & Slate":
            return ("F43F5E", "881337", "D8E0EA", "6B7280", "F43F5E")
        case "Desert Gold & Deep Emerald":
            return ("F59E0B", "78350F", "F2CF7E", "8A6418", "F59E0B")
        case "Orchid Rose & Sovereign Gold":
            return ("EC4899", "701A75", "F4B3D3", "8A4A68", "EC4899")
        case "Southern Ochre & Ocean Navy":
            return ("06B6D4", "164E63", "D8E0EA", "64748B", "06B6D4")
        case "Hanbok Indigo & Coral":
            return ("6366F1", "1E1B4B", "D8E0EA", "64748B", "6366F1")
        case "Jade Green & Burnished Copper":
            return ("F97316", "7C2D12", "E89C6B", "8A4A28", "F97316")
        case "Maple Crimson & Boreal Pine":
            return ("EF4444", "7F1D1D", "D8E0EA", "64748B", "EF4444")
        case "Terracotta & Riviera Turquoise":
            return ("2DD4BF", "115E59", "E8C872", "8A6A2A", "2DD4BF")
        case "Aegean Cerulean":
            return ("3B82F6", "1E3A8A", "E8C872", "8A6A2A", "3B82F6")
        case "Saffron Amber":
            return ("F59E0B", "92400E", "E8C872", "8A6A2A", "F59E0B")
        case "Botanical Verdigris":
            return ("10B981", "065F46", "D8E0EA", "64748B", "10B981")
        case "Venetian Coral":
            return ("F43F5E", "9F1239", "F4B3D3", "8A4A68", "F43F5E")
        case "Atlas Periwinkle":
            return ("14B8A6", "115E59", "D8E0EA", "64748B", "14B8A6")
        default:
            return ("6366F1", "312E81", "E8C872", "8A6A2A", "6366F1")
        }
    }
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
    /// Optional short note, max 40 characters.
    var tripNote: String? = nil
    /// True when logged via the Add Past Currency sheet.
    var isBackfilled: Bool = false

    init(
        currencyCode: String,
        currencyName: String,
        firstStampedAt: Date,
        lastConvertedAt: Date,
        conversionCount: Int,
        rateWhenStamped: Double,
        quoteCurrencyCode: String,
        tripNote: String? = nil,
        isBackfilled: Bool = false
    ) {
        self.currencyCode = currencyCode
        self.currencyName = currencyName
        self.firstStampedAt = firstStampedAt
        self.lastConvertedAt = lastConvertedAt
        self.conversionCount = conversionCount
        self.rateWhenStamped = rateWhenStamped
        self.quoteCurrencyCode = quoteCurrencyCode
        self.tripNote = tripNote
        self.isBackfilled = isBackfilled
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        currencyCode = try container.decode(String.self, forKey: .currencyCode)
        currencyName = try container.decode(String.self, forKey: .currencyName)
        firstStampedAt = try container.decode(Date.self, forKey: .firstStampedAt)
        lastConvertedAt = try container.decode(Date.self, forKey: .lastConvertedAt)
        conversionCount = try container.decode(Int.self, forKey: .conversionCount)
        rateWhenStamped = try container.decode(Double.self, forKey: .rateWhenStamped)
        quoteCurrencyCode = try container.decode(String.self, forKey: .quoteCurrencyCode)
        tripNote = try container.decodeIfPresent(String.self, forKey: .tripNote)
        isBackfilled = try container.decodeIfPresent(Bool.self, forKey: .isBackfilled) ?? false
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(currencyCode, forKey: .currencyCode)
        try container.encode(currencyName, forKey: .currencyName)
        try container.encode(firstStampedAt, forKey: .firstStampedAt)
        try container.encode(lastConvertedAt, forKey: .lastConvertedAt)
        try container.encode(conversionCount, forKey: .conversionCount)
        try container.encode(rateWhenStamped, forKey: .rateWhenStamped)
        try container.encode(quoteCurrencyCode, forKey: .quoteCurrencyCode)
        try container.encodeIfPresent(tripNote, forKey: .tripNote)
        try container.encode(isBackfilled, forKey: .isBackfilled)
    }

    private enum CodingKeys: String, CodingKey {
        case currencyCode
        case currencyName
        case firstStampedAt
        case lastConvertedAt
        case conversionCount
        case rateWhenStamped
        case quoteCurrencyCode
        case tripNote
        case isBackfilled
    }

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

    var travelRegion: PassportTravelRegion {
        PassportTravelRegion.region(for: currencyCode)
    }

    var flag: String {
        BanknoteCatalog.currency(for: currencyCode).flag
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

// MARK: - Collector tiers

enum PassportCollectorTier: String, CaseIterable, Sendable {
    case classicNavy
    case silverFoil
    case goldFoil
    case obsidianCollector

    var displayName: String {
        switch self {
        case .classicNavy: return "Classic Navy"
        case .silverFoil: return "Silver Foil"
        case .goldFoil: return "Gold Foil"
        case .obsidianCollector: return "Obsidian Collector"
        }
    }

    var coverGradient: [Color] {
        switch self {
        case .classicNavy:
            return [Color(passportHex: "121A2E"), Color(passportHex: "0D1322"), Color(passportHex: "0A0E18")]
        case .silverFoil:
            return [Color(passportHex: "1A1F2B"), Color(passportHex: "141822"), Color(passportHex: "0D1017")]
        case .goldFoil:
            return [Color(passportHex: "0F211E"), Color(passportHex: "0E1A18"), Color(passportHex: "081110")]
        case .obsidianCollector:
            return [Color(passportHex: "0A0B10"), Color(passportHex: "06070A"), Color(passportHex: "040407")]
        }
    }

    var shareBackdrop: [Color] {
        switch self {
        case .classicNavy:
            return [Color(passportHex: "091124"), Color(passportHex: "0D1933"), Color(passportHex: "060912")]
        case .silverFoil:
            return [Color(passportHex: "10141E"), Color(passportHex: "171D2A"), Color(passportHex: "080A0F")]
        case .goldFoil:
            return [Color(passportHex: "0A1E1A"), Color(passportHex: "102B24"), Color(passportHex: "060B0A")]
        case .obsidianCollector:
            return [Color(passportHex: "0B0C12"), Color(passportHex: "12131C"), Color(passportHex: "050508")]
        }
    }

    var foil: Color {
        switch self {
        case .classicNavy: return Color(passportHex: "E8C872")
        case .silverFoil: return Color(passportHex: "D8E0EA")
        case .goldFoil: return Color(passportHex: "F2CF7E")
        case .obsidianCollector: return Color(passportHex: "F0D6A8")
        }
    }

    var foilSecondary: Color {
        switch self {
        case .obsidianCollector: return Color(passportHex: "CBD5E1")
        default: return foil
        }
    }

    static func tier(for currencyCount: Int) -> PassportCollectorTier {
        switch currencyCount {
        case ...4: return .classicNavy
        case 5...9: return .silverFoil
        case 10...24: return .goldFoil
        default: return .obsidianCollector
        }
    }

    var nextTier: PassportCollectorTier? {
        switch self {
        case .classicNavy: return .silverFoil
        case .silverFoil: return .goldFoil
        case .goldFoil: return .obsidianCollector
        case .obsidianCollector: return nil
        }
    }

    var nextTierThreshold: Int? {
        switch self {
        case .classicNavy: return 5
        case .silverFoil: return 10
        case .goldFoil: return 25
        case .obsidianCollector: return nil
        }
    }

    func currenciesRemaining(from count: Int) -> Int {
        guard let threshold = nextTierThreshold else { return 0 }
        return max(0, threshold - count)
    }

    func progressToNextTier(from count: Int) -> Double {
        guard let threshold = nextTierThreshold, threshold > 0 else { return 1 }
        return min(1, max(0, Double(count) / Double(threshold)))
    }
}

// MARK: - Travel regions

enum PassportTravelRegion: String, CaseIterable, Identifiable, Sendable {
    case europe = "Europe"
    case asiaPacific = "Asia-Pacific"
    case americas = "Americas"
    case middleEastAfrica = "Middle East & Africa"
    case oceania = "Oceania"

    var id: String { rawValue }

    var flagshipCodes: [String] {
        switch self {
        case .europe:
            return ["GBP", "EUR", "CHF", "SEK", "NOK", "DKK", "PLN", "CZK", "HUF", "ISK", "TRY", "RON"]
        case .asiaPacific:
            return ["JPY", "THB", "VND", "SGD", "KRW", "HKD", "CNY", "TWD", "MYR", "IDR", "PHP", "INR"]
        case .americas:
            return ["USD", "CAD", "MXN", "BRL", "ARS", "CLP", "COP", "PEN", "CRC", "JMD"]
        case .middleEastAfrica:
            return ["AED", "SAR", "QAR", "ZAR", "MAD", "EGP", "KES", "ILS", "JOD", "OMR"]
        case .oceania:
            return ["AUD", "NZD", "FJD", "XPF"]
        }
    }

    var centroid: (lat: Double, lon: Double) {
        switch self {
        case .europe: return (50.1, 8.7)
        case .asiaPacific: return (22.3, 114.2)
        case .americas: return (19.4, -99.1)
        case .middleEastAfrica: return (25.2, 55.3)
        case .oceania: return (-33.9, 151.2)
        }
    }

    static func region(for currencyCode: String) -> PassportTravelRegion {
        mapping[currencyCode.uppercased()] ?? .europe
    }

    private static let mapping: [String: PassportTravelRegion] = {
        var map: [String: PassportTravelRegion] = [:]
        let groups: [(PassportTravelRegion, [String])] = [
            (.europe, ["GBP", "EUR", "CHF", "SEK", "NOK", "DKK", "PLN", "CZK", "HUF", "RON", "BGN", "ISK", "TRY", "UAH", "RSD", "HRK", "ALL", "BAM", "MKD", "MDL", "GEL", "RUB", "BYN", "AMD", "AZN", "GGP", "GIP", "IMP", "JEP"]),
            (.asiaPacific, ["JPY", "THB", "VND", "SGD", "KRW", "HKD", "CNY", "TWD", "MYR", "IDR", "PHP", "INR", "LKR", "PKR", "BDT", "NPR", "KHR", "LAK", "MMK", "MOP", "MNT", "KZT", "BND", "MVR", "KGS", "IRR", "UZS", "AFN", "BTN", "KPW", "TJS", "TMT"]),
            (.americas, ["USD", "CAD", "MXN", "BRL", "ARS", "CLP", "COP", "PEN", "UYU", "CRC", "DOP", "JMD", "BBD", "XCD", "BSD", "GTQ", "HNL", "NIO", "PAB", "PYG", "TTD", "BOB", "VES", "ANG", "AWG", "BMD", "BZD", "CLF", "CUC", "CUP", "FKP", "GYD", "HTG", "KYD", "SRD", "SVC", "XCG"]),
            (.middleEastAfrica, ["AED", "SAR", "QAR", "KWD", "BHD", "OMR", "ILS", "JOD", "EGP", "ZAR", "MAD", "KES", "NGN", "GHS", "TZS", "MUR", "TND", "UGX", "RWF", "NAD", "BWP", "XAF", "XOF", "BIF", "DJF", "GNF", "KMF", "MGA", "SLL", "LBP", "SYP", "STN", "AOA", "CDF", "CVE", "DZD", "ERN", "ETB", "GMD", "IQD", "LRD", "LSL", "LYD", "MRU", "MWK", "MZN", "SCR", "SDG", "SHP", "SLE", "SOS", "SZL", "YER", "ZMW", "ZWG"]),
            (.oceania, ["AUD", "NZD", "FJD", "XPF", "PGK", "WST", "TOP", "VUV", "SBD"])
        ]
        for (region, codes) in groups {
            for code in codes {
                map[code] = region
            }
        }
        return map
    }()
}

enum CurrencyCapitalCoordinates {
    static func coordinate(for currencyCode: String) -> (lat: Double, lon: Double) {
        let code = currencyCode.uppercased()
        if let mapped = capitals[code] {
            return mapped
        }
        return PassportTravelRegion.region(for: code).centroid
    }

    private static let capitals: [String: (lat: Double, lon: Double)] = [
        "GBP": (51.5, -0.1),
        "EUR": (50.1, 8.7),
        "JPY": (35.7, 139.7),
        "THB": (13.8, 100.5),
        "VND": (21.0, 105.8),
        "SGD": (1.3, 103.8),
        "KRW": (37.6, 127.0),
        "USD": (40.7, -74.0),
        "CAD": (43.7, -79.4),
        "MXN": (19.4, -99.1),
        "BRL": (-23.5, -46.6),
        "AED": (25.2, 55.3),
        "ZAR": (-33.9, 18.4),
        "AUD": (-33.9, 151.2),
        "NZD": (-36.8, 174.8),
        "CHF": (47.4, 8.5),
        "HKD": (22.3, 114.2),
        "TWD": (25.0, 121.5),
        "INR": (19.1, 72.9),
        "SEK": (59.3, 18.1),
        "ISK": (64.1, -21.9),
        "TRY": (41.0, 29.0),
        "EGP": (30.0, 31.2),
        "CNY": (39.9, 116.4),
        "MYR": (3.1, 101.7),
        "IDR": (-6.2, 106.8),
        "PHP": (14.6, 121.0),
        "NOK": (59.9, 10.8),
        "DKK": (55.7, 12.6),
        "PLN": (52.2, 21.0),
        "CZK": (50.1, 14.4),
        "HUF": (47.5, 19.0),
        "RON": (44.4, 26.1),
        "ARS": (-34.6, -58.4),
        "CLP": (-33.4, -70.7),
        "COP": (4.7, -74.1),
        "PEN": (-12.0, -77.0),
        "SAR": (24.7, 46.7),
        "QAR": (25.3, 51.5),
        "MAD": (34.0, -6.8),
        "KES": (-1.3, 36.8),
        "ILS": (31.8, 35.2),
        "JOD": (31.9, 35.9),
        "OMR": (23.6, 58.4),
        "FJD": (-18.1, 178.4),
        "XPF": (-22.3, 166.5),
        "CRC": (9.9, -84.1),
        "JMD": (18.0, -76.8),
        "KWD": (29.4, 48.0),
        "BHD": (26.2, 50.6),
        "NGN": (9.1, 7.5),
        "GHS": (5.6, -0.2),
        "PKR": (33.7, 73.1),
        "BDT": (23.8, 90.4),
        "LKR": (6.9, 79.9)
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

    static func entryBannerSubtitle(count: Int) -> String {
        switch count {
        case 0:
            return "Log past trips or convert to start stamping"
        case 25...:
            return "\(count) currencies · Obsidian Collector"
        default:
            let currencyWord = count == 1 ? "currency" : "currencies"
            let tier = PassportCollectorTier.tier(for: count)
            let remaining = tier.currenciesRemaining(from: count)
            let nextName = tier.nextTier?.displayName ?? tier.displayName
            let awayWord = remaining == 1 ? "away" : "away"
            return "\(count) \(currencyWord) · \(remaining) \(awayWord) from \(nextName)"
        }
    }

    static func cleanedTripNote(_ note: String?) -> String? {
        guard let note else { return nil }
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let clipped = String(trimmed.prefix(40)).trimmingCharacters(in: .whitespacesAndNewlines)
        return clipped.isEmpty ? nil : clipped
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
    static let promoSurface = Color(passportHex: "181A20")
    static let socket = Color(passportHex: "0B0D14")
    static let provenance = Color(passportHex: "1A1D26")
    static let luminousInk = Color(passportHex: "050508")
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
