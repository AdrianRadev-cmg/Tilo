//
//  CurrencyPassportStore.swift
//  Tilo
//
//  Persists collectible currency stamps from explicit user conversions.
//

import Foundation
import Observation

struct CurrencyPassportUnlock: Equatable, Sendable {
    let currencyCode: String
    let stampedAt: Date
}

@MainActor
@Observable
final class CurrencyPassportStore {
    static let shared = CurrencyPassportStore()

    private(set) var stamps: [CurrencyStamp] = []
    /// Most recent first-time stamp, consumed by the Convert toast.
    private(set) var latestUnlock: CurrencyPassportUnlock?
    /// Set by passport CTAs so Convert can adopt a currency.
    var requestedConvertCode: String?
    private(set) var lastViewedPassportAt: Date?

    private let defaults: UserDefaults
    private let storageKey: String
    private let now: () -> Date

    private enum Keys {
        static let stamps = "currencyPassport.stamps"
    }

    private var lastViewedKey: String { "\(storageKey).lastViewedAt" }

    init(
        defaults: UserDefaults = .standard,
        storageKey: String = Keys.stamps,
        now: @escaping () -> Date = Date.init
    ) {
        self.defaults = defaults
        self.storageKey = storageKey
        self.now = now
        load()
    }

    var currencyCount: Int { stamps.count }

    var regionCount: Int {
        Set(stamps.map(\.regionCode)).count
    }

    var conversionCount: Int {
        stamps.reduce(0) { $0 + $1.conversionCount }
    }

    var latestStamp: CurrencyStamp? {
        stamps.max(by: { $0.lastConvertedAt < $1.lastConvertedAt })
    }

    var calendarYears: [Int] {
        Array(Set(stamps.map(\.calendarYear))).sorted()
    }

    var collectorTier: PassportCollectorTier {
        PassportCollectorTier.tier(for: currencyCount)
    }

    var unseenStampCount: Int {
        stamps.filter { stamp in
            guard !stamp.isBackfilled else { return false }
            guard let lastViewedPassportAt else { return true }
            return stamp.firstStampedAt > lastViewedPassportAt
        }.count
    }

    var homeCurrencyCode: String {
        let quotes = stamps.map(\.quoteCurrencyCode)
        let counts = Dictionary(grouping: quotes, by: { $0 }).mapValues(\.count)
        return counts.max(by: { lhs, rhs in
            if lhs.value != rhs.value { return lhs.value < rhs.value }
            return lhs.key > rhs.key
        })?.key ?? "GBP"
    }

    var spansMultipleYears: Bool {
        calendarYears.count > 1
    }

    func stamps(inYear year: Int?) -> [CurrencyStamp] {
        let filtered: [CurrencyStamp]
        if let year {
            filtered = stamps.filter { $0.calendarYear == year }
        } else {
            filtered = stamps
        }
        return filtered.sorted { lhs, rhs in
            if lhs.firstStampedAt != rhs.firstStampedAt {
                return lhs.firstStampedAt > rhs.firstStampedAt
            }
            return lhs.currencyCode < rhs.currencyCode
        }
    }

    func regionCount(inYear year: Int?) -> Int {
        Set(stamps(inYear: year).map(\.regionCode)).count
    }

    func conversionCount(inYear year: Int?) -> Int {
        stamps(inYear: year).reduce(0) { $0 + $1.conversionCount }
    }

    func stamp(for code: String) -> CurrencyStamp? {
        stamps.first { $0.currencyCode == code }
    }

    /// Records an explicit user conversion. Auto-refresh must never call this.
    /// Stamps the destination currency the first time it is converted into,
    /// and increments the conversion count on later visits.
    @discardableResult
    func recordCompletedConversion(
        fromCode: String,
        toCode: String,
        toName: String,
        rate: Double,
        at date: Date? = nil
    ) -> CurrencyPassportUnlock? {
        let stampedAt = date ?? now()
        guard rate > 0, rate.isFinite else { return nil }
        guard fromCode != toCode else { return nil }

        if let index = stamps.firstIndex(where: { $0.currencyCode == toCode }) {
            stamps[index].conversionCount += 1
            stamps[index].lastConvertedAt = stampedAt
            persist()
            return nil
        }

        let stamp = CurrencyStamp(
            currencyCode: toCode,
            currencyName: toName,
            firstStampedAt: stampedAt,
            lastConvertedAt: stampedAt,
            conversionCount: 1,
            rateWhenStamped: rate,
            quoteCurrencyCode: fromCode
        )
        stamps.append(stamp)
        persist()

        let unlock = CurrencyPassportUnlock(currencyCode: toCode, stampedAt: stampedAt)
        latestUnlock = unlock
        return unlock
    }

    func consumeLatestUnlock() {
        latestUnlock = nil
    }

    /// Logs a currency from a past trip. Rate `0` is allowed when unknown.
    @discardableResult
    func addPastCurrency(
        code: String,
        name: String,
        quoteCurrencyCode: String,
        rate: Double = 0,
        stampedAt: Date,
        tripNote: String? = nil
    ) -> CurrencyStamp {
        let normalised = code.uppercased()
        let cleanedNote = CurrencyPassportFormat.cleanedTripNote(tripNote)
        let clampedDate = min(stampedAt, now())

        if let index = stamps.firstIndex(where: { $0.currencyCode == normalised }) {
            if let cleanedNote {
                stamps[index].tripNote = cleanedNote
            }
            if clampedDate < stamps[index].firstStampedAt {
                stamps[index].firstStampedAt = clampedDate
            }
            persist()
            return stamps[index]
        }

        let stamp = CurrencyStamp(
            currencyCode: normalised,
            currencyName: name,
            firstStampedAt: clampedDate,
            lastConvertedAt: clampedDate,
            conversionCount: 1,
            rateWhenStamped: max(0, rate),
            quoteCurrencyCode: quoteCurrencyCode,
            tripNote: cleanedNote,
            isBackfilled: true
        )
        stamps.append(stamp)
        persist()
        latestUnlock = CurrencyPassportUnlock(currencyCode: normalised, stampedAt: clampedDate)
        return stamp
    }

    func updateTripNote(for code: String, note: String?) {
        guard let index = stamps.firstIndex(where: { $0.currencyCode == code.uppercased() }) else { return }
        stamps[index].tripNote = CurrencyPassportFormat.cleanedTripNote(note)
        persist()
    }

    func deleteStamp(code: String) {
        let normalised = code.uppercased()
        stamps.removeAll { $0.currencyCode == normalised }
        persist()
    }

    func markAllViewed(at date: Date? = nil) {
        lastViewedPassportAt = date ?? now()
        persistLastViewed()
    }

    func travelRegionsUnlocked(inYear year: Int?) -> Set<PassportTravelRegion> {
        Set(stamps(inYear: year).map(\.travelRegion))
    }

    func regionProgress(_ region: PassportTravelRegion, inYear year: Int?) -> (stamped: Int, total: Int) {
        let stamped = stamps(inYear: year).filter { $0.travelRegion == region }.count
        return (stamped, max(region.flagshipCodes.count, stamped))
    }

    func topCurrency(inYear year: Int?) -> CurrencyStamp? {
        stamps(inYear: year).max { lhs, rhs in
            if lhs.conversionCount != rhs.conversionCount {
                return lhs.conversionCount < rhs.conversionCount
            }
            return lhs.lastConvertedAt < rhs.lastConvertedAt
        }
    }

    func rarestCurrency(inYear year: Int?) -> CurrencyStamp? {
        let pool = stamps(inYear: year)
        guard !pool.isEmpty else { return nil }
        let topCode = pool.count > 1 ? topCurrency(inYear: year)?.currencyCode : nil
        let candidates = pool.filter { $0.currencyCode != topCode }
        let source = candidates.isEmpty ? pool : candidates
        return source.min { lhs, rhs in
            if lhs.conversionCount != rhs.conversionCount {
                return lhs.conversionCount < rhs.conversionCount
            }
            return lhs.firstStampedAt < rhs.firstStampedAt
        }
    }

    func ghostedDestinations(for region: PassportTravelRegion?, limit: Int = 6) -> [String] {
        let collected = Set(stamps.map(\.currencyCode))
        if let region {
            return Array(region.flagshipCodes.filter { !collected.contains($0) }.prefix(limit))
        }

        var buckets = PassportTravelRegion.allCases.map { travelRegion in
            travelRegion.flagshipCodes.filter { !collected.contains($0) }
        }
        var result: [String] = []
        var index = 0
        while result.count < limit {
            var added = false
            for bucketIndex in buckets.indices {
                guard index < buckets[bucketIndex].count else { continue }
                result.append(buckets[bucketIndex][index])
                added = true
                if result.count == limit { break }
            }
            if !added { break }
            index += 1
        }
        return result
    }

    func nextIncompleteRegion(inYear year: Int?) -> PassportTravelRegion? {
        PassportTravelRegion.allCases.first { region in
            let progress = regionProgress(region, inYear: year)
            return progress.stamped < region.flagshipCodes.count
        }
    }

    func requestConvert(to code: String) {
        requestedConvertCode = code
    }

    func consumeConvertRequest() -> String? {
        let code = requestedConvertCode
        requestedConvertCode = nil
        return code
    }

    // MARK: - Persistence

    private func load() {
        if let data = defaults.data(forKey: storageKey) {
            do {
                stamps = try JSONDecoder().decode([CurrencyStamp].self, from: data)
            } catch {
                stamps = []
            }
        } else {
            stamps = []
        }
        lastViewedPassportAt = defaults.object(forKey: lastViewedKey) as? Date
    }

    private func persist() {
        do {
            let data = try JSONEncoder().encode(stamps)
            defaults.set(data, forKey: storageKey)
        } catch {
            // Keep the in-memory collection if encoding fails.
        }
    }

    private func persistLastViewed() {
        defaults.set(lastViewedPassportAt, forKey: lastViewedKey)
    }
}
