//
//  CurrencyPassportTests.swift
//  TiloTests
//
//  FNV-1a determinism, stamp ledger rules, year filters, regions, persistence.
//

import XCTest
@testable import Tilo

final class CurrencyPassportTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "tilo.passport.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    func testFNV1a64MatchesKnownVectors() {
        XCTAssertEqual(CurrencyStampHash.fnv1a64(""), 0xcbf29ce484222325)
        XCTAssertEqual(CurrencyStampHash.fnv1a64("a"), 0xaf63dc4c8601ec8c)
        XCTAssertEqual(CurrencyStampHash.fnv1a64("JPY"), fnv1a64Reference("JPY"))
        XCTAssertEqual(CurrencyStampHash.fnv1a64("GBP"), fnv1a64Reference("GBP"))
    }

    func testAppearanceIsDeterministicAcrossRuns() {
        let codes = ["JPY", "GBP", "EUR", "USD", "THB", "CHF", "KRW"]
        for code in codes {
            let first = CurrencyStampHash.appearance(for: code)
            for _ in 0..<25 {
                XCTAssertEqual(CurrencyStampHash.appearance(for: code), first, "\(code) appearance drifted")
            }
            XCTAssertTrue(CurrencyStampSilhouette.allCases.contains(first.silhouette))
            XCTAssertTrue(CurrencyStampInk.allCases.contains(first.ink))
            XCTAssertTrue(CurrencyStampHash.tiltOptions.contains(first.tiltDegrees))
        }
    }

    func testDifferentCurrenciesAreHashedIndependentlyOfStringHashValue() {
        let jpy = CurrencyStampHash.fnv1a64("JPY")
        let gbp = CurrencyStampHash.fnv1a64("GBP")
        XCTAssertNotEqual(jpy, gbp)
        XCTAssertNotEqual(jpy, UInt64(bitPattern: Int64("JPY".hashValue)))
    }

    @MainActor
    func testFirstConversionStampsDestinationAndRepeatIncrementsCount() {
        let store = makeStore()
        let first = Date(timeIntervalSince1970: 1_767_000_000)

        let unlock = store.recordCompletedConversion(
            fromCode: "GBP",
            toCode: "JPY",
            toName: "Japanese Yen",
            rate: 194.2,
            at: first
        )

        XCTAssertEqual(unlock?.currencyCode, "JPY")
        XCTAssertEqual(store.currencyCount, 1)
        XCTAssertEqual(store.stamp(for: "JPY")?.conversionCount, 1)
        XCTAssertEqual(store.stamp(for: "JPY")?.rateWhenStamped, 194.2)
        XCTAssertEqual(store.stamp(for: "JPY")?.quoteCurrencyCode, "GBP")

        let repeatUnlock = store.recordCompletedConversion(
            fromCode: "GBP",
            toCode: "JPY",
            toName: "Japanese Yen",
            rate: 195.0,
            at: first.addingTimeInterval(60)
        )

        XCTAssertNil(repeatUnlock)
        XCTAssertEqual(store.currencyCount, 1)
        XCTAssertEqual(store.stamp(for: "JPY")?.conversionCount, 2)
        XCTAssertEqual(store.stamp(for: "JPY")?.rateWhenStamped, 194.2, "First-stamp rate must stay frozen")
        XCTAssertEqual(store.conversionCount, 2)
    }

    @MainActor
    func testStampDeduplicationKeepsOneSealPerCurrency() {
        let store = makeStore()
        store.recordCompletedConversion(fromCode: "USD", toCode: "EUR", toName: "Euro", rate: 0.92, at: Date())
        store.recordCompletedConversion(fromCode: "GBP", toCode: "EUR", toName: "Euro", rate: 1.17, at: Date())
        store.recordCompletedConversion(fromCode: "EUR", toCode: "USD", toName: "US Dollar", rate: 1.08, at: Date())

        XCTAssertEqual(store.stamps.map(\.currencyCode).sorted(), ["EUR", "USD"])
        XCTAssertEqual(store.stamp(for: "EUR")?.conversionCount, 2)
        XCTAssertEqual(store.stamp(for: "USD")?.conversionCount, 1)
    }

    @MainActor
    func testMultiYearFilteringAndYearSpan() {
        let store = makeStore()
        let calendar = Calendar(identifier: .gregorian)
        let y2025 = calendar.date(from: DateComponents(year: 2025, month: 6, day: 12))!
        let y2026 = calendar.date(from: DateComponents(year: 2026, month: 12, day: 24))!

        store.recordCompletedConversion(fromCode: "GBP", toCode: "EUR", toName: "Euro", rate: 1.17, at: y2025)
        store.recordCompletedConversion(fromCode: "GBP", toCode: "JPY", toName: "Japanese Yen", rate: 194.2, at: y2026)
        store.recordCompletedConversion(fromCode: "GBP", toCode: "USD", toName: "US Dollar", rate: 1.27, at: y2026)

        XCTAssertTrue(store.spansMultipleYears)
        XCTAssertEqual(store.calendarYears, [2025, 2026])
        XCTAssertEqual(store.stamps(inYear: nil).map(\.currencyCode).sorted(), ["EUR", "JPY", "USD"])
        XCTAssertEqual(store.stamps(inYear: 2025).map(\.currencyCode), ["EUR"])
        XCTAssertEqual(Set(store.stamps(inYear: 2026).map(\.currencyCode)), ["JPY", "USD"])
        XCTAssertEqual(store.stamps(inYear: 2024).count, 0)
    }

    @MainActor
    func testRegionCountingUsesUniqueRegionCodes() {
        let store = makeStore()
        store.recordCompletedConversion(fromCode: "GBP", toCode: "JPY", toName: "Japanese Yen", rate: 194.2, at: Date())
        store.recordCompletedConversion(fromCode: "GBP", toCode: "EUR", toName: "Euro", rate: 1.17, at: Date())
        store.recordCompletedConversion(fromCode: "USD", toCode: "EUR", toName: "Euro", rate: 0.92, at: Date())
        store.recordCompletedConversion(fromCode: "GBP", toCode: "KRW", toName: "South Korean Won", rate: 1700, at: Date())

        XCTAssertEqual(CurrencyPassportRegion.code(for: "JPY"), "JP")
        XCTAssertEqual(CurrencyPassportRegion.code(for: "EUR"), "EU")
        XCTAssertEqual(CurrencyPassportRegion.code(for: "GBP"), "GB")
        XCTAssertEqual(store.regionCount, 3)
        XCTAssertEqual(Set(store.stamps.map(\.regionCode)), ["JP", "EU", "KR"])
    }

    @MainActor
    func testPersistenceRoundTrip() {
        let stampedAt = Date(timeIntervalSince1970: 1_798_000_000)
        let writer = makeStore()
        writer.recordCompletedConversion(
            fromCode: "GBP",
            toCode: "JPY",
            toName: "Japanese Yen",
            rate: 194.2,
            at: stampedAt
        )
        writer.recordCompletedConversion(
            fromCode: "GBP",
            toCode: "THB",
            toName: "Thai Baht",
            rate: 43.5,
            at: stampedAt.addingTimeInterval(120)
        )
        writer.recordCompletedConversion(
            fromCode: "GBP",
            toCode: "JPY",
            toName: "Japanese Yen",
            rate: 190.0,
            at: stampedAt.addingTimeInterval(180)
        )

        let reader = makeStore()
        XCTAssertEqual(reader.stamps.count, 2)
        XCTAssertEqual(reader.stamp(for: "JPY")?.conversionCount, 2)
        XCTAssertEqual(reader.stamp(for: "JPY")?.rateWhenStamped, 194.2)
        XCTAssertEqual(reader.stamp(for: "JPY")?.currencyName, "Japanese Yen")
        XCTAssertEqual(reader.stamp(for: "THB")?.quoteCurrencyCode, "GBP")
        XCTAssertEqual(reader.stamp(for: "JPY")?.firstStampedAt, stampedAt)
        XCTAssertEqual(reader.currencyCount, writer.currencyCount)
        XCTAssertEqual(reader.regionCount, writer.regionCount)
        XCTAssertEqual(reader.conversionCount, writer.conversionCount)
    }

    func testBritishEnglishStampSubtitles() {
        XCTAssertEqual(CurrencyPassportFormat.stampedCountSubtitle(0), "Collect stamps as you convert")
        XCTAssertEqual(CurrencyPassportFormat.stampedCountSubtitle(1), "1 currency stamped")
        XCTAssertEqual(CurrencyPassportFormat.stampedCountSubtitle(4), "4 currencies stamped")
    }

    func testWiseRateUsesMagnitudeAwareFractionDigits() {
        XCTAssertEqual(CurrencyPassportFormat.wiseRate(194.2), "194.20")
        XCTAssertEqual(CurrencyPassportFormat.wiseRate(1.17), "1.1700")
        XCTAssertEqual(CurrencyPassportFormat.wiseRate(0.005123), "0.005123")
        XCTAssertEqual(CurrencyPassportFormat.wiseRate(0.0048), "0.004800")
    }

    func testCuratedPalettesAreDistinctForFlagshipCurrencies() {
        let gbp = CurrencyStampPalette.forCurrency("GBP")
        let jpy = CurrencyStampPalette.forCurrency("JPY")
        let eur = CurrencyStampPalette.forCurrency("EUR")
        let usd = CurrencyStampPalette.forCurrency("USD")

        XCTAssertEqual(gbp.name, "Royal Navy & Sovereign Gold")
        XCTAssertEqual(jpy.name, "Vermilion Torii & Warm Ivory")
        XCTAssertEqual(eur.name, "Deep Cobalt & Champagne Gold")
        XCTAssertEqual(usd.name, "Treasury Emerald & Parchment")

        XCTAssertEqual(gbp.inkHex, "E5C16C")
        XCTAssertEqual(jpy.inkHex, "F2746B")
        XCTAssertEqual(eur.inkHex, "7FB2FF")
        XCTAssertEqual(usd.inkHex, "5FD19B")

        XCTAssertNotEqual(gbp.inkHex, jpy.inkHex)
        XCTAssertNotEqual(gbp.inkHex, eur.inkHex)
        XCTAssertNotEqual(gbp.inkHex, usd.inkHex)
        XCTAssertNotEqual(jpy.inkHex, eur.inkHex)
        XCTAssertNotEqual(jpy.inkHex, usd.inkHex)
        XCTAssertNotEqual(eur.inkHex, usd.inkHex)

        XCTAssertEqual(CurrencyStampPalette.forCurrency("gbp"), gbp)
    }

    func testFallbackPalettesAreDeterministicForUncuratedCodes() {
        let codes = ["NZD", "INR", "BRL", "SEK", "PLN", "HKD"]
        for code in codes {
            let first = CurrencyStampPalette.forCurrency(code)
            for _ in 0..<25 {
                XCTAssertEqual(CurrencyStampPalette.forCurrency(code), first, "\(code) palette drifted")
            }

            let index = Int(CurrencyStampHash.fnv1a64(code) % 6)
            XCTAssertEqual(first, CurrencyStampPalette.fallbacks[index], "\(code) did not map to FNV fallback \(index)")
            XCTAssertEqual(CurrencyStampPalette.forCurrency(code.lowercased()), first)
        }

        XCTAssertEqual(CurrencyStampPalette.fallbacks.count, 6)
        XCTAssertEqual(Set(CurrencyStampPalette.fallbacks.map(\.inkHex)).count, 6)
    }

    func testCollectorTierThresholdsAndProgress() {
        XCTAssertEqual(PassportCollectorTier.tier(for: 0), .classicNavy)
        XCTAssertEqual(PassportCollectorTier.tier(for: 4), .classicNavy)
        XCTAssertEqual(PassportCollectorTier.tier(for: 5), .silverFoil)
        XCTAssertEqual(PassportCollectorTier.tier(for: 9), .silverFoil)
        XCTAssertEqual(PassportCollectorTier.tier(for: 10), .goldFoil)
        XCTAssertEqual(PassportCollectorTier.tier(for: 24), .goldFoil)
        XCTAssertEqual(PassportCollectorTier.tier(for: 25), .obsidianCollector)

        XCTAssertEqual(PassportCollectorTier.classicNavy.nextTier, .silverFoil)
        XCTAssertEqual(PassportCollectorTier.classicNavy.nextTierThreshold, 5)
        XCTAssertEqual(PassportCollectorTier.silverFoil.nextTierThreshold, 10)
        XCTAssertEqual(PassportCollectorTier.goldFoil.nextTierThreshold, 25)
        XCTAssertNil(PassportCollectorTier.obsidianCollector.nextTier)
        XCTAssertNil(PassportCollectorTier.obsidianCollector.nextTierThreshold)

        XCTAssertEqual(PassportCollectorTier.classicNavy.currenciesRemaining(from: 3), 2)
        XCTAssertEqual(PassportCollectorTier.silverFoil.currenciesRemaining(from: 5), 5)
        XCTAssertEqual(PassportCollectorTier.obsidianCollector.currenciesRemaining(from: 30), 0)

        XCTAssertEqual(PassportCollectorTier.classicNavy.progressToNextTier(from: 0), 0, accuracy: 0.0001)
        XCTAssertEqual(PassportCollectorTier.classicNavy.progressToNextTier(from: 4), 0.8, accuracy: 0.0001)
        XCTAssertEqual(PassportCollectorTier.obsidianCollector.progressToNextTier(from: 25), 1, accuracy: 0.0001)
    }

    func testTravelRegionMappingAndFallback() {
        XCTAssertEqual(PassportTravelRegion.region(for: "GBP"), .europe)
        XCTAssertEqual(PassportTravelRegion.region(for: "JPY"), .asiaPacific)
        XCTAssertEqual(PassportTravelRegion.region(for: "USD"), .americas)
        XCTAssertEqual(PassportTravelRegion.region(for: "AED"), .middleEastAfrica)
        XCTAssertEqual(PassportTravelRegion.region(for: "AUD"), .oceania)
        XCTAssertEqual(PassportTravelRegion.region(for: "ZZZ"), .europe)
        XCTAssertEqual(PassportTravelRegion.europe.flagshipCodes.count, 12)
        XCTAssertEqual(PassportTravelRegion.oceania.flagshipCodes, ["AUD", "NZD", "FJD", "XPF"])
    }

    @MainActor
    func testRegionProgressUsesFlagshipDenominator() {
        let store = makeStore()
        store.recordCompletedConversion(fromCode: "GBP", toCode: "JPY", toName: "Japanese Yen", rate: 194.2, at: Date())
        store.recordCompletedConversion(fromCode: "GBP", toCode: "THB", toName: "Thai Baht", rate: 43.5, at: Date())
        store.recordCompletedConversion(fromCode: "GBP", toCode: "EUR", toName: "Euro", rate: 1.17, at: Date())

        let asia = store.regionProgress(.asiaPacific, inYear: nil)
        XCTAssertEqual(asia.stamped, 2)
        XCTAssertEqual(asia.total, 12)

        let europe = store.regionProgress(.europe, inYear: nil)
        XCTAssertEqual(europe.stamped, 1)
        XCTAssertEqual(europe.total, 12)
        XCTAssertEqual(store.travelRegionsUnlocked(inYear: nil), [.asiaPacific, .europe])
    }

    func testLegacyStampJSONDecodesWithoutNewKeys() throws {
        let payload = """
        [{
            "currencyCode": "JPY",
            "currencyName": "Japanese Yen",
            "firstStampedAt": 0,
            "lastConvertedAt": 0,
            "conversionCount": 2,
            "rateWhenStamped": 194.2,
            "quoteCurrencyCode": "GBP"
        }]
        """.data(using: .utf8)!

        let stamps = try JSONDecoder().decode([CurrencyStamp].self, from: payload)
        XCTAssertEqual(stamps.count, 1)
        XCTAssertEqual(stamps[0].currencyCode, "JPY")
        XCTAssertNil(stamps[0].tripNote)
        XCTAssertFalse(stamps[0].isBackfilled)
        XCTAssertEqual(stamps[0].conversionCount, 2)
    }

    @MainActor
    func testAddPastCurrencyTrimsNoteBackdatesAndPreservesCount() {
        let store = makeStore()
        let later = Date(timeIntervalSince1970: 1_798_000_000)
        let earlier = later.addingTimeInterval(-86_400 * 40)
        store.recordCompletedConversion(
            fromCode: "GBP",
            toCode: "JPY",
            toName: "Japanese Yen",
            rate: 194.2,
            at: later
        )
        store.recordCompletedConversion(
            fromCode: "GBP",
            toCode: "JPY",
            toName: "Japanese Yen",
            rate: 195.0,
            at: later.addingTimeInterval(60)
        )

        let updated = store.addPastCurrency(
            code: "jpy",
            name: "Japanese Yen",
            quoteCurrencyCode: "GBP",
            stampedAt: earlier,
            tripNote: "  Tokyo autumn trip with extra words that overflow  "
        )
        XCTAssertEqual(updated.tripNote, "Tokyo autumn trip with extra words that")
        XCTAssertLessThanOrEqual(updated.tripNote?.count ?? 0, 40)
        XCTAssertEqual(updated.firstStampedAt, earlier)
        XCTAssertEqual(updated.conversionCount, 2)
        XCTAssertFalse(updated.isBackfilled)

        let created = store.addPastCurrency(
            code: "THB",
            name: "Thai Baht",
            quoteCurrencyCode: "GBP",
            rate: -4,
            stampedAt: earlier,
            tripNote: "   "
        )
        XCTAssertTrue(created.isBackfilled)
        XCTAssertNil(created.tripNote)
        XCTAssertEqual(created.rateWhenStamped, 0)
        XCTAssertEqual(created.conversionCount, 1)
        XCTAssertEqual(store.latestUnlock?.currencyCode, "THB")
    }

    @MainActor
    func testUpdateTripNoteAndDeleteStamp() {
        let store = makeStore()
        store.addPastCurrency(
            code: "EUR",
            name: "Euro",
            quoteCurrencyCode: "GBP",
            stampedAt: Date(timeIntervalSince1970: 1_767_000_000),
            tripNote: "Lisbon"
        )
        store.updateTripNote(for: "EUR", note: "Porto weekend that is definitely longer than forty")
        XCTAssertLessThanOrEqual(store.stamp(for: "EUR")?.tripNote?.count ?? 0, 40)
        XCTAssertEqual(store.stamp(for: "EUR")?.tripNote, "Porto weekend that is definitely longer")

        store.updateTripNote(for: "EUR", note: "   ")
        XCTAssertNil(store.stamp(for: "EUR")?.tripNote)

        store.deleteStamp(code: "eur")
        XCTAssertNil(store.stamp(for: "EUR"))
        XCTAssertEqual(store.currencyCount, 0)
    }

    @MainActor
    func testUnseenStampCountIgnoresBackfillAndResetsOnView() {
        let store = makeStore()
        let first = Date(timeIntervalSince1970: 1_767_000_000)
        store.recordCompletedConversion(fromCode: "GBP", toCode: "JPY", toName: "Japanese Yen", rate: 194.2, at: first)
        XCTAssertEqual(store.unseenStampCount, 1)

        store.addPastCurrency(
            code: "THB",
            name: "Thai Baht",
            quoteCurrencyCode: "GBP",
            stampedAt: first.addingTimeInterval(30)
        )
        XCTAssertEqual(store.unseenStampCount, 1, "Backfilled stamps must not increment unseen count")

        store.markAllViewed(at: first.addingTimeInterval(10))
        XCTAssertEqual(store.unseenStampCount, 0)

        store.recordCompletedConversion(
            fromCode: "GBP",
            toCode: "EUR",
            toName: "Euro",
            rate: 1.17,
            at: first.addingTimeInterval(20)
        )
        XCTAssertEqual(store.unseenStampCount, 1)
    }

    @MainActor
    func testTopAndRarestCurrencyTieBreaks() {
        let store = makeStore()
        let start = Date(timeIntervalSince1970: 1_767_000_000)
        store.recordCompletedConversion(fromCode: "GBP", toCode: "JPY", toName: "Japanese Yen", rate: 194.2, at: start)
        store.recordCompletedConversion(fromCode: "GBP", toCode: "JPY", toName: "Japanese Yen", rate: 194.2, at: start.addingTimeInterval(10))
        store.recordCompletedConversion(fromCode: "GBP", toCode: "EUR", toName: "Euro", rate: 1.17, at: start.addingTimeInterval(20))
        store.recordCompletedConversion(fromCode: "GBP", toCode: "THB", toName: "Thai Baht", rate: 43.5, at: start.addingTimeInterval(5))

        XCTAssertEqual(store.topCurrency(inYear: nil)?.currencyCode, "JPY")
        XCTAssertEqual(store.rarestCurrency(inYear: nil)?.currencyCode, "THB")
    }

    func testEntryBannerSubtitleCopy() {
        XCTAssertEqual(CurrencyPassportFormat.entryBannerSubtitle(count: 0), "Log past trips or convert to start stamping")
        XCTAssertEqual(CurrencyPassportFormat.entryBannerSubtitle(count: 1), "1 currency · 4 away from Silver Foil")
        XCTAssertEqual(CurrencyPassportFormat.entryBannerSubtitle(count: 3), "3 currencies · 2 away from Silver Foil")
        XCTAssertEqual(CurrencyPassportFormat.entryBannerSubtitle(count: 4), "4 currencies · 1 away from Silver Foil")
        XCTAssertEqual(CurrencyPassportFormat.entryBannerSubtitle(count: 25), "25 currencies · Obsidian Collector")
        XCTAssertEqual(CurrencyPassportFormat.stampedCountSubtitle(0), "Collect stamps as you convert")
    }

    @MainActor
    private func makeStore() -> CurrencyPassportStore {
        CurrencyPassportStore(defaults: defaults, storageKey: "currencyPassport.stamps")
    }

    private func fnv1a64Reference(_ string: String) -> UInt64 {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in string.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return hash
    }
}
