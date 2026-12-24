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

    private let defaults: UserDefaults
    private let storageKey: String
    private let now: () -> Date

    private enum Keys {
        static let stamps = "currencyPassport.stamps"
    }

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
        guard let data = defaults.data(forKey: storageKey) else {
            stamps = []
            return
        }
        do {
            stamps = try JSONDecoder().decode([CurrencyStamp].self, from: data)
        } catch {
            stamps = []
        }
    }

    private func persist() {
        do {
            let data = try JSONEncoder().encode(stamps)
            defaults.set(data, forKey: storageKey)
        } catch {
            // Keep the in-memory collection if encoding fails.
        }
    }
}
