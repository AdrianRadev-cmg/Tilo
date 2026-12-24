//
//  MarkupShieldFormatTests.swift
//  TiloTests
//
//  Comma-decimal parsing and mid-market rate formatting for Terminal Check.
//

import XCTest
@testable import Tilo

final class MarkupShieldFormatTests: XCTestCase {
    func testCommaDecimalAmountIsNotMultipliedByOneHundred() {
        XCTAssertEqual(MarkupShieldFormat.parseAmount("95,40") ?? -1, 95.40, accuracy: 0.0001)
    }

    func testCommaThousandsWithDotDecimal() {
        XCTAssertEqual(MarkupShieldFormat.parseAmount("1,234.56") ?? -1, 1234.56, accuracy: 0.0001)
    }

    func testDotThousandsWithCommaDecimal() {
        XCTAssertEqual(MarkupShieldFormat.parseAmount("1.234,56") ?? -1, 1234.56, accuracy: 0.0001)
    }

    func testLoneCommaWithOneFractionDigitIsDecimal() {
        XCTAssertEqual(MarkupShieldFormat.parseAmount("2,5") ?? -1, 2.5, accuracy: 0.0001)
    }

    func testExchangeRateKeepsFourDecimals() {
        XCTAssertEqual(MarkupShieldFormat.exchangeRate(0.0052), "0.0052")
    }

    func testSmallExchangeRateKeepsUpToSixDecimals() {
        let formatted = MarkupShieldFormat.exchangeRate(0.000052)
        XCTAssertTrue(formatted.contains("0.000052") || formatted.contains("0.0000520") || formatted == "0.000052")
        XCTAssertFalse(formatted == "0.00" || formatted == "0.0001")
    }

    func testSharedCurrencySymbolsIncludeTravelCodes() {
        XCTAssertEqual(MarkupShieldFormat.currencySymbol(for: "AED"), "د.إ")
        XCTAssertEqual(MarkupShieldFormat.currencySymbol(for: "TWD"), "NT$")
        XCTAssertEqual(MarkupShieldFormat.currencySymbol(for: "SAR"), "﷼")
        XCTAssertEqual(MarkupShieldFormat.currencySymbol(for: "QAR"), "﷼")
    }

    func testZeroDecimalPlaceholder() {
        XCTAssertEqual(MarkupShieldFormat.placeholder(for: "JPY"), "0")
        XCTAssertEqual(MarkupShieldFormat.placeholder(for: "VND"), "0")
        XCTAssertEqual(MarkupShieldFormat.placeholder(for: "GBP"), "0.00")
    }
}
