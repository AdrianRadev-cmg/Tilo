//
//  PriceTextParser.swift
//  Tilo
//
//  Pure, on-device extraction of monetary amounts from OCR strings.
//  No camera frames or recognised text leave this type.
//

import Foundation

/// A normalised rectangle in Vision coordinates (0...1), origin at the bottom-left.
struct PriceNormalisedRect: Equatable, Sendable {
    var x: Double
    var y: Double
    var width: Double
    var height: Double

    var midX: Double { x + width / 2 }
    var midY: Double { y + height / 2 }
}

/// One OCR line, or a plain test string, fed into the parser.
struct PriceOCRObservation: Equatable, Sendable {
    var text: String
    var confidence: Double
    var boundingBox: PriceNormalisedRect?

    init(text: String, confidence: Double = 1, boundingBox: PriceNormalisedRect? = nil) {
        self.text = text
        self.confidence = confidence
        self.boundingBox = boundingBox
    }
}

/// A ranked monetary candidate extracted from OCR.
struct ParsedPriceCandidate: Equatable, Identifiable, Sendable {
    var id: String {
        let box = boundingBox.map { "\($0.x),\($0.y),\($0.width),\($0.height)" } ?? "none"
        return "\(amount)-\(rawText)-\(box)"
    }

    let amount: Double
    let rawText: String
    let currencyHint: String?
    let confidence: Double
    let boundingBox: PriceNormalisedRect?
    let rankScore: Double
}

/// Extracts, filters, deduplicates, and ranks prices from OCR text.
enum PriceTextParser {
    /// Parses plain OCR strings with equal confidence and no spatial ranking.
    static func parse(texts: [String]) -> [ParsedPriceCandidate] {
        parse(observations: texts.map { PriceOCRObservation(text: $0) })
    }

    /// Parses a single OCR string.
    static func parse(_ text: String) -> [ParsedPriceCandidate] {
        parse(texts: [text])
    }

    /// Parses OCR observations, then deduplicates and ranks the surviving prices.
    static func parse(observations: [PriceOCRObservation]) -> [ParsedPriceCandidate] {
        var extracted: [ParsedPriceCandidate] = []

        for observation in observations {
            extracted.append(contentsOf: extractCandidates(from: observation))
        }

        return rank(deduplicate(extracted))
    }

    /// Highest-ranked price in a block of text.
    static func primaryPrice(in text: String) -> ParsedPriceCandidate? {
        parse(text).first
    }

    /// Parses international thousand and decimal separators into a `Double`.
    static func parseAmount(_ raw: String) -> Double? {
        var token = raw
            .replacingOccurrences(of: "\u{00A0}", with: "")
            .replacingOccurrences(of: "\u{202F}", with: "")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "'", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !token.isEmpty else { return nil }

        let allowed = CharacterSet.decimalDigits.union(CharacterSet(charactersIn: ".,"))
        guard token.unicodeScalars.allSatisfy({ allowed.contains($0) }) else {
            return nil
        }

        let lastDot = token.lastIndex(of: ".")
        let lastComma = token.lastIndex(of: ",")

        if let lastDot, let lastComma {
            if lastDot > lastComma {
                // 1,850.50 — comma thousands, dot decimal
                token = token.replacingOccurrences(of: ",", with: "")
            } else {
                // 1.850,50 — dot thousands, comma decimal
                token = token.replacingOccurrences(of: ".", with: "")
                token = token.replacingOccurrences(of: ",", with: ".")
            }
            return Double(token)
        }

        if let separatorIndex = lastDot ?? lastComma {
            let separator = lastDot != nil ? "." : ","
            let fraction = String(token[token.index(after: separatorIndex)...])
            let integer = String(token[..<separatorIndex])
            let separatorCount = token.filter { String($0) == separator }.count

            guard !integer.isEmpty,
                  integer.allSatisfy(\.isNumber),
                  !fraction.isEmpty,
                  fraction.allSatisfy(\.isNumber) else {
                return nil
            }

            if separatorCount > 1 {
                // 1.850.000 or 150,000,000 — repeated separators are thousands groups
                let groups = token.split(separator: Character(separator), omittingEmptySubsequences: false)
                guard groups.dropFirst().allSatisfy({ $0.count == 3 }) else { return nil }
                return Double(token.replacingOccurrences(of: separator, with: ""))
            }

            if fraction.count == 3 {
                // 1,850 / 150.000 — three digits after a lone separator are thousands
                return Double(integer + fraction)
            }

            if (1...2).contains(fraction.count) {
                let normalised = token.replacingOccurrences(of: ",", with: ".")
                return Double(normalised)
            }

            return nil
        }

        return Double(token)
    }

    // MARK: - Extraction

    private static func extractCandidates(from observation: PriceOCRObservation) -> [ParsedPriceCandidate] {
        let normalised = normalise(observation.text)
        guard !normalised.isEmpty else { return [] }
        guard !looksLikePhoneNumber(normalised) else { return [] }

        let nsText = normalised as NSString
        let fullRange = NSRange(location: 0, length: nsText.length)
        let matches = priceRegex.matches(in: normalised, range: fullRange)
        var candidates: [ParsedPriceCandidate] = []

        for match in matches {
            guard let rawRange = Range(match.range, in: normalised) else { continue }
            let raw = String(normalised[rawRange]).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !raw.isEmpty else { continue }
            guard !isLocalNoise(raw: raw, line: normalised, matchRange: match.range) else { continue }

            guard let numberToken = capture(match, index: 3, in: nsText),
                  let amount = parseAmount(numberToken),
                  amount > 0 else { continue }

            let leadingSymbol = capture(match, index: 1, in: nsText)
            let leadingCode = validatedCode(capture(match, index: 2, in: nsText))
            let trailingSymbol = capture(match, index: 4, in: nsText)
            let trailingCode = validatedCode(capture(match, index: 5, in: nsText))
            let hasCurrencyMarker = leadingSymbol != nil
                || leadingCode != nil
                || trailingSymbol != nil
                || trailingCode != nil

            guard !shouldReject(
                amount: amount,
                raw: raw,
                numberToken: numberToken,
                hasCurrencyMarker: hasCurrencyMarker
            ) else { continue }

            let hint = currencyHint(
                leadingSymbol: leadingSymbol,
                leadingCode: leadingCode,
                trailingSymbol: trailingSymbol,
                trailingCode: trailingCode
            )

            let confidence = min(max(observation.confidence, 0), 1)
            candidates.append(
                ParsedPriceCandidate(
                    amount: amount,
                    rawText: raw,
                    currencyHint: hint,
                    confidence: confidence,
                    boundingBox: observation.boundingBox,
                    rankScore: rankScore(
                        confidence: confidence,
                        boundingBox: observation.boundingBox,
                        hasCurrencyMarker: hasCurrencyMarker
                    )
                )
            )
        }

        return candidates
    }

    // MARK: - Noise rejection

    private static func looksLikePhoneNumber(_ text: String) -> Bool {
        let range = NSRange(location: 0, length: (text as NSString).length)
        if phoneRegex.firstMatch(in: text, range: range) != nil {
            return true
        }

        // Spaced national numbers such as 020 7946 0991.
        let digits = text.filter(\.isNumber)
        let hasCurrencyMarker = text.contains(where: { symbolToCode.keys.contains(String($0)) || $0 == "$" })
            || isoCurrencyCodes.contains(where: { text.uppercased().contains($0) })
        if !hasCurrencyMarker, digits.count >= 10, text.contains(where: { $0 == " " || $0 == "-" }) {
            return true
        }

        return false
    }

    private static func isLocalNoise(raw: String, line: String, matchRange: NSRange) -> Bool {
        let nsLine = line as NSString
        let start = matchRange.location
        let end = matchRange.location + matchRange.length

        if start > 0 {
            let previous = nsLine.substring(with: NSRange(location: start - 1, length: 1))
            if previous == ":" || previous == "/" || previous == "%" || previous == "-" {
                return true
            }
        }

        if end < nsLine.length {
            let next = nsLine.substring(with: NSRange(location: end, length: 1))
            if next == ":" || next == "/" || next == "%" {
                return true
            }
        }

        if raw.contains("%") { return true }

        let rawRange = NSRange(raw.startIndex..., in: raw)
        if timeRegex.firstMatch(in: raw, range: rawRange) != nil { return true }

        // Slash or hyphen dates such as 24/12 or 24-12-2026. Do not treat 12.50 as a date.
        if raw.contains("/") || raw.contains("-") {
            if slashDateRegex.firstMatch(in: raw, range: rawRange) != nil { return true }
        }

        if dottedDateRegex.firstMatch(in: raw, range: rawRange) != nil { return true }

        let windowStart = max(0, start - 1)
        let windowEnd = min(nsLine.length, end + 1)
        let window = nsLine.substring(with: NSRange(location: windowStart, length: windowEnd - windowStart))
        if window.contains("%") || window.contains("/") { return true }

        return false
    }

    private static func shouldReject(
        amount: Double,
        raw: String,
        numberToken: String,
        hasCurrencyMarker: Bool
    ) -> Bool {
        let digitsOnly = numberToken.filter(\.isNumber)
        let hasSeparator = numberToken.contains(where: { $0 == "." || $0 == "," })

        if !hasCurrencyMarker {
            // Calendar years printed on menus and receipts.
            if digitsOnly.count == 4,
               let year = Int(digitsOnly),
               (1900...2099).contains(year),
               !hasSeparator {
                return true
            }

            // Standalone tiny noise: a lone digit without a currency marker.
            if digitsOnly.count <= 1 {
                return true
            }

            // Long unformatted runs are almost always telephone numbers.
            if digitsOnly.count >= 10, !hasSeparator {
                return true
            }
        }

        if amount > 100_000_000 {
            return true
        }

        if raw.filter(\.isNumber).isEmpty {
            return true
        }

        return false
    }

    // MARK: - Ranking

    private static func rankScore(
        confidence: Double,
        boundingBox: PriceNormalisedRect?,
        hasCurrencyMarker: Bool
    ) -> Double {
        let proximity: Double
        if let boundingBox {
            let dx = boundingBox.midX - 0.5
            let dy = boundingBox.midY - 0.5
            let distance = (dx * dx + dy * dy).squareRoot() / (0.5 * 2.0.squareRoot())
            proximity = 1 - min(max(distance, 0), 1)
        } else {
            proximity = 0.5
        }

        let markerBonus = hasCurrencyMarker ? 0.15 : 0
        return (confidence * 0.55) + (proximity * 0.30) + markerBonus
    }

    private static func deduplicate(_ candidates: [ParsedPriceCandidate]) -> [ParsedPriceCandidate] {
        var bestByKey: [String: ParsedPriceCandidate] = [:]

        for candidate in candidates {
            let key = String(format: "%.4f", candidate.amount)
            if let existing = bestByKey[key] {
                if candidate.rankScore > existing.rankScore {
                    bestByKey[key] = candidate
                }
            } else {
                bestByKey[key] = candidate
            }
        }

        return Array(bestByKey.values)
    }

    private static func rank(_ candidates: [ParsedPriceCandidate]) -> [ParsedPriceCandidate] {
        candidates.sorted { lhs, rhs in
            if lhs.rankScore != rhs.rankScore {
                return lhs.rankScore > rhs.rankScore
            }
            return lhs.amount > rhs.amount
        }
    }

    // MARK: - Currency markers

    private static func validatedCode(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let code = raw.uppercased()
        return isoCurrencyCodes.contains(code) ? code : nil
    }

    private static func currencyHint(
        leadingSymbol: String?,
        leadingCode: String?,
        trailingSymbol: String?,
        trailingCode: String?
    ) -> String? {
        if let leadingCode { return leadingCode }
        if let trailingCode { return trailingCode }
        if let leadingSymbol, let mapped = symbolToCode[leadingSymbol] { return mapped }
        if let trailingSymbol, let mapped = symbolToCode[trailingSymbol] { return mapped }
        return nil
    }

    // MARK: - Regex

    /// Groups: 1 leading symbol, 2 leading ISO code, 3 number, 4 trailing symbol, 5 trailing ISO code.
    private static let priceRegex: NSRegularExpression = {
        let symbol = #"(?:R\$|Fr|[$£€¥฿₫₩₹₽₺₱₪₦])"#
        let code = #"[A-Za-z]{3}"#
        let number = #"(?:\d{1,3}(?:[.,\u00A0\u202F' ]\d{3})+(?:[.,]\d{1,2})?|\d+[.,]\d{1,2}|\d+)"#
        let built = "(?:(?:(\(symbol))\\s*)?(?:(\(code))\\s+)?)(?<![\\d.,])(\(number))(?![\\d])(?:\\s*(\(symbol)))?(?:\\s+(\(code))\\b)?"
        return try! NSRegularExpression(pattern: built, options: [])
    }()

    private static let timeRegex = try! NSRegularExpression(pattern: #"\b\d{1,2}:\d{2}\b"#)
    private static let slashDateRegex = try! NSRegularExpression(pattern: #"\b\d{1,2}[/-]\d{1,2}(?:[/-]\d{2,4})?\b"#)
    private static let dottedDateRegex = try! NSRegularExpression(pattern: #"\b\d{1,2}\.\d{1,2}\.\d{2,4}\b"#)
    private static let phoneRegex = try! NSRegularExpression(
        pattern: #"(?:\+|00)\d[\d\s().-]{7,}\d|\b\d{3}[-.\s]\d{3}[-.\s]\d{4}\b|\b0\d{9,10}\b"#
    )

    private static func capture(_ match: NSTextCheckingResult, index: Int, in text: NSString) -> String? {
        guard index < match.numberOfRanges else { return nil }
        let range = match.range(at: index)
        guard range.location != NSNotFound, range.length > 0 else { return nil }
        return text.substring(with: range)
    }

    private static func normalise(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\u{00A0}", with: " ")
            .replacingOccurrences(of: "\u{202F}", with: " ")
            .replacingOccurrences(of: "\t", with: " ")
            .replacingOccurrences(of: #" {2,}"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static let symbolToCode: [String: String] = [
        "£": "GBP",
        "€": "EUR",
        "¥": "JPY",
        "฿": "THB",
        "₫": "VND",
        "₩": "KRW",
        "₹": "INR",
        "₽": "RUB",
        "₺": "TRY",
        "₱": "PHP",
        "₪": "ILS",
        "₦": "NGN",
        "Fr": "CHF"
        // "$" is intentionally unmapped because several dollar currencies share it.
    ]

    static let isoCurrencyCodes: Set<String> = [
        "AED", "AFN", "ALL", "AMD", "ANG", "AOA", "ARS", "AUD", "AWG", "AZN",
        "BAM", "BBD", "BDT", "BGN", "BHD", "BIF", "BMD", "BND", "BOB", "BRL",
        "BSD", "BTN", "BWP", "BYN", "BZD", "CAD", "CDF", "CHF", "CLP", "CNY",
        "COP", "CRC", "CUP", "CVE", "CZK", "DJF", "DKK", "DOP", "DZD", "EGP",
        "ERN", "ETB", "EUR", "FJD", "FKP", "GBP", "GEL", "GHS", "GIP", "GMD",
        "GNF", "GTQ", "GYD", "HKD", "HNL", "HTG", "HUF", "IDR", "ILS", "INR",
        "IQD", "IRR", "ISK", "JMD", "JOD", "JPY", "KES", "KGS", "KHR", "KMF",
        "KRW", "KWD", "KYD", "KZT", "LAK", "LBP", "LKR", "LRD", "LSL", "LYD",
        "MAD", "MDL", "MGA", "MKD", "MMK", "MNT", "MOP", "MRU", "MUR", "MVR",
        "MWK", "MXN", "MYR", "MZN", "NAD", "NGN", "NIO", "NOK", "NPR", "NZD",
        "OMR", "PAB", "PEN", "PGK", "PHP", "PKR", "PLN", "PYG", "QAR", "RON",
        "RSD", "RUB", "RWF", "SAR", "SBD", "SCR", "SDG", "SEK", "SGD", "SHP",
        "SLE", "SOS", "SRD", "SSP", "STN", "SYP", "SZL", "THB", "TJS", "TMT",
        "TND", "TOP", "TRY", "TTD", "TWD", "TZS", "UAH", "UGX", "USD", "UYU",
        "UZS", "VES", "VND", "VUV", "WST", "XAF", "XCD", "XOF", "XPF", "YER",
        "ZAR", "ZMW", "ZWG"
    ]
}
