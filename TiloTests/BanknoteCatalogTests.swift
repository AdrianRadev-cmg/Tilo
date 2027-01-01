//
//  BanknoteCatalogTests.swift
//  TiloTests
//
//  Catalogue coverage, WCAG contrast, fallbacks, and cash-counter totalling.
//

import XCTest
@testable import Tilo

final class BanknoteCatalogTests: XCTestCase {
    func testCuratedCatalogueContainsFortyTravelCurrencies() {
        XCTAssertEqual(BanknoteCatalog.curatedCurrencyCodes.count, 40)
        XCTAssertEqual(Set(BanknoteCatalog.curatedCurrencyCodes).count, 40)

        let expected: Set<String> = [
            "USD", "EUR", "GBP", "JPY", "THB", "VND", "SGD", "HKD", "AUD", "CAD",
            "CHF", "NZD", "KRW", "TWD", "MYR", "IDR", "PHP", "INR", "AED", "SAR",
            "TRY", "MXN", "BRL", "PLN", "CZK", "HUF", "SEK", "NOK", "DKK", "ISK",
            "ZAR", "MAD", "EGP", "COP", "PEN", "CLP", "ARS", "CNY", "ILS", "QAR"
        ]
        XCTAssertEqual(Set(BanknoteCatalog.curatedCurrencyCodes), expected)
    }

    func testEachCuratedCurrencyHasFourToSixValidDenominations() {
        for code in BanknoteCatalog.curatedCurrencyCodes {
            let series = BanknoteCatalog.series(for: code)
            XCTAssertTrue(series.isCurated, "\(code) should be curated")
            XCTAssertEqual(series.currencyCode, code)
            let minimumNotes = code == "JPY" ? 3 : 4
            XCTAssertGreaterThanOrEqual(series.notes.count, minimumNotes, "\(code) needs at least \(minimumNotes) notes")
            XCTAssertLessThanOrEqual(series.notes.count, 6, "\(code) should have at most 6 notes")

            let values = series.notes.map(\.denomination)
            XCTAssertEqual(Set(values).count, values.count, "\(code) denominations must be unique")
            XCTAssertEqual(values, values.sorted(), "\(code) denominations should ascend")

            for note in series.notes {
                XCTAssertEqual(note.currencyCode, code)
                XCTAssertGreaterThan(note.denomination, 0)
                XCTAssertTrue(note.denomination.isFinite)
                XCTAssertEqual(note.primaryHex.count, 6)
                XCTAssertEqual(note.secondaryHex.count, 6)
            }
        }
    }

    func testEveryCuratedBanknoteMeetsWCAGContrast() {
        for code in BanknoteCatalog.curatedCurrencyCodes {
            for note in BanknoteCatalog.series(for: code).notes {
                XCTAssertGreaterThanOrEqual(
                    note.primaryContrastRatio,
                    BanknoteCatalog.minimumContrastRatio,
                    "\(note.id) primary contrast \(note.primaryContrastRatio)"
                )
                XCTAssertGreaterThanOrEqual(
                    note.secondaryContrastRatio,
                    BanknoteCatalog.minimumContrastRatio,
                    "\(note.id) secondary contrast \(note.secondaryContrastRatio)"
                )
            }
        }
    }

    func testFallbackSeriesNeverBreaksForUnlistedCurrencies() {
        let unlisted = ["KWD", "RUB", "NGN", "PKR", "XXX"]
        for code in unlisted {
            let series = BanknoteCatalog.series(for: code)
            XCTAssertFalse(series.isCurated)
            XCTAssertEqual(series.currencyCode, code)
            XCTAssertGreaterThanOrEqual(series.notes.count, 4)
            XCTAssertLessThanOrEqual(series.notes.count, 6)
            XCTAssertFalse(series.notes.isEmpty)

            for note in series.notes {
                XCTAssertGreaterThan(note.denomination, 0)
                XCTAssertGreaterThanOrEqual(note.primaryContrastRatio, 4.5)
                XCTAssertGreaterThanOrEqual(note.secondaryContrastRatio, 4.5)
            }
        }
    }

    func testFallbackCoversEveryTiloCurrency() {
        for currency in Currency.mockData {
            let series = BanknoteCatalog.series(for: currency.code)
            XCTAssertFalse(series.notes.isEmpty, "\(currency.code) produced an empty stack")
            XCTAssertGreaterThanOrEqual(series.notes.count, 4)
            for note in series.notes {
                XCTAssertGreaterThanOrEqual(note.primaryContrastRatio, 4.5)
                XCTAssertGreaterThanOrEqual(note.secondaryContrastRatio, 4.5)
            }
        }
    }

    func testKnownCirculatingDenominations() {
        XCTAssertEqual(BanknoteCatalog.series(for: "USD").notes.map(\.denomination), [1, 5, 10, 20, 50, 100])
        XCTAssertEqual(BanknoteCatalog.series(for: "GBP").notes.map(\.denomination), [5, 10, 20, 50])
        XCTAssertEqual(BanknoteCatalog.series(for: "JPY").notes.map(\.denomination), [1_000, 5_000, 10_000])
        XCTAssertEqual(BanknoteCatalog.series(for: "EUR").notes.map(\.denomination), [5, 10, 20, 50, 100, 200])
    }

    func testDenominationFormattingUsesBritishGrouping() {
        XCTAssertEqual(BanknoteCatalog.formatDenomination(10_000, currencyCode: "JPY"), "¥10,000")
        XCTAssertEqual(BanknoteCatalog.formatConverted(52, currencyCode: "GBP"), "£52.00")
        XCTAssertEqual(BanknoteCatalog.formatDenomination(50, currencyCode: "AED"), "د.إ50")
        XCTAssertEqual(BanknoteCatalog.formatRate(0.0052), "0.0052")
    }

    func testCashCounterAddsAndClears() {
        var counter = BanknoteCashCounter()
        XCTAssertEqual(counter.noteCount, 0)
        XCTAssertEqual(counter.total, 0)

        counter.add(denomination: 10_000)
        counter.add(denomination: 5_000)
        counter.add(denomination: 1_000)
        XCTAssertEqual(counter.noteCount, 3)
        XCTAssertEqual(counter.total, 16_000)

        counter.add(denomination: 0)
        counter.add(denomination: -20)
        XCTAssertEqual(counter.noteCount, 3)
        XCTAssertEqual(counter.total, 16_000)

        counter.clear()
        XCTAssertEqual(counter.noteCount, 0)
        XCTAssertEqual(counter.total, 0)
    }

    func testCashCounterTalliesMixedUSDNotes() {
        var counter = BanknoteCashCounter()
        [20.0, 20.0, 10.0, 5.0, 1.0].forEach { counter.add(denomination: $0) }
        XCTAssertEqual(counter.noteCount, 5)
        XCTAssertEqual(counter.total, 56)
    }
}
