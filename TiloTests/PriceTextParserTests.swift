//
//  PriceTextParserTests.swift
//  TiloTests
//
//  Unit tests for on-device price extraction from OCR strings.
//

import XCTest
@testable import Tilo

final class PriceTextParserTests: XCTestCase {
    func testDollarPrice() {
        XCTAssertEqual(primaryAmount("$14.50"), 14.50)
    }

    func testPoundPrice() {
        XCTAssertEqual(primaryAmount("£9.99"), 9.99)
    }

    func testEuroCommaDecimal() {
        XCTAssertEqual(primaryAmount("€12,50"), 12.50)
    }

    func testEuroAfterAmount() {
        XCTAssertEqual(primaryAmount("12.50 €"), 12.50)
    }

    func testYenWithThousandsSeparator() {
        XCTAssertEqual(primaryAmount("¥1,850"), 1850)
    }

    func testBahtSymbol() {
        XCTAssertEqual(primaryAmount("฿250"), 250)
    }

    func testThaiBahtCode() {
        XCTAssertEqual(primaryAmount("250 THB"), 250)
        XCTAssertEqual(PriceTextParser.primaryPrice(in: "250 THB")?.currencyHint, "THB")
    }

    func testVietnameseDongDotThousands() {
        XCTAssertEqual(primaryAmount("150.000₫"), 150_000)
    }

    func testVietnameseDongCode() {
        XCTAssertEqual(primaryAmount("150,000 VND"), 150_000)
        XCTAssertEqual(PriceTextParser.primaryPrice(in: "150,000 VND")?.currencyHint, "VND")
    }

    func testSwissFrancCode() {
        XCTAssertEqual(primaryAmount("CHF 18.50"), 18.50)
        XCTAssertEqual(PriceTextParser.primaryPrice(in: "CHF 18.50")?.currencyHint, "CHF")
    }

    func testPlainMenuDecimals() {
        XCTAssertEqual(primaryAmount("12.50"), 12.50)
        XCTAssertEqual(primaryAmount("1,850"), 1850)
    }

    func testEuropeanThousandsAndDecimal() {
        XCTAssertEqual(PriceTextParser.parseAmount("1.850,50"), 1850.50)
        XCTAssertEqual(primaryAmount("€1.850,50"), 1850.50)
    }

    func testUSThousandsAndDecimal() {
        XCTAssertEqual(PriceTextParser.parseAmount("1,850.50"), 1850.50)
        XCTAssertEqual(primaryAmount("$1,850.50"), 1850.50)
    }

    func testMultiLineMenuExtractsSeveralPrices() {
        let menu = """
        Pad Thai          12.50
        Green Curry       14.00
        Mango Sticky Rice  8.50
        """
        let amounts = PriceTextParser.parse(menu).map(\.amount).sorted()
        XCTAssertEqual(amounts, [8.50, 12.50, 14.00])
    }

    func testRejectsYears() {
        XCTAssertTrue(PriceTextParser.parse("2024").isEmpty)
        XCTAssertTrue(PriceTextParser.parse("2025").isEmpty)
        XCTAssertTrue(PriceTextParser.parse("2026").isEmpty)
        XCTAssertTrue(PriceTextParser.parse("Menu 2026").isEmpty)
    }

    func testYearWithCurrencyMarkerIsKept() {
        XCTAssertEqual(primaryAmount("¥2024"), 2024)
    }

    func testRejectsTimes() {
        XCTAssertTrue(PriceTextParser.parse("12:30").isEmpty)
        XCTAssertTrue(PriceTextParser.parse("Open 09:00").isEmpty)
    }

    func testRejectsDates() {
        XCTAssertTrue(PriceTextParser.parse("24/12").isEmpty)
        XCTAssertTrue(PriceTextParser.parse("24/12/2026").isEmpty)
    }

    func testRejectsPercentages() {
        XCTAssertTrue(PriceTextParser.parse("10%").isEmpty)
        XCTAssertTrue(PriceTextParser.parse("Service 10%").isEmpty)
    }

    func testRejectsPhoneNumbers() {
        XCTAssertTrue(PriceTextParser.parse("+44 7700 900123").isEmpty)
        XCTAssertTrue(PriceTextParser.parse("07700900123").isEmpty)
        XCTAssertTrue(PriceTextParser.parse("020 7946 0991").isEmpty)
    }

    func testRejectsTinyNoiseTokens() {
        XCTAssertTrue(PriceTextParser.parse("l").isEmpty)
        XCTAssertTrue(PriceTextParser.parse("·").isEmpty)
        XCTAssertTrue(PriceTextParser.parse("5").isEmpty)
        XCTAssertTrue(PriceTextParser.parse("O").isEmpty)
    }

    func testDeduplicatesRepeatedAmounts() {
        let prices = PriceTextParser.parse(texts: ["£9.99", "£9.99", "Special £9.99"])
        XCTAssertEqual(prices.count, 1)
        XCTAssertEqual(prices.first?.amount, 9.99)
    }

    func testRanksCloserToViewfinderCentreHigher() {
        let centre = PriceOCRObservation(
            text: "£8.00",
            confidence: 0.8,
            boundingBox: PriceNormalisedRect(x: 0.45, y: 0.45, width: 0.1, height: 0.08)
        )
        let corner = PriceOCRObservation(
            text: "£12.00",
            confidence: 0.8,
            boundingBox: PriceNormalisedRect(x: 0.02, y: 0.02, width: 0.1, height: 0.08)
        )

        let ranked = PriceTextParser.parse(observations: [corner, centre])
        XCTAssertEqual(ranked.first?.amount, 8.00)
        XCTAssertEqual(ranked.last?.amount, 12.00)
    }

    func testCandidateIDIsStableAcrossBoundingBoxJitter() {
        let first = PriceTextParser.parse(observations: [
            PriceOCRObservation(
                text: "£9.99",
                confidence: 0.9,
                boundingBox: PriceNormalisedRect(x: 0.40, y: 0.40, width: 0.12, height: 0.08)
            )
        ]).first
        let jittered = PriceTextParser.parse(observations: [
            PriceOCRObservation(
                text: "£9.99",
                confidence: 0.88,
                boundingBox: PriceNormalisedRect(x: 0.43, y: 0.38, width: 0.13, height: 0.09)
            )
        ]).first

        XCTAssertEqual(first?.id, "9.99GBP")
        XCTAssertEqual(first?.id, jittered?.id)
    }

    func testRanksHigherConfidenceWhenPositionMatches() {
        let high = PriceOCRObservation(
            text: "10.00",
            confidence: 0.95,
            boundingBox: PriceNormalisedRect(x: 0.4, y: 0.4, width: 0.2, height: 0.1)
        )
        let low = PriceOCRObservation(
            text: "11.00",
            confidence: 0.40,
            boundingBox: PriceNormalisedRect(x: 0.4, y: 0.4, width: 0.2, height: 0.1)
        )

        let ranked = PriceTextParser.parse(observations: [low, high])
        XCTAssertEqual(ranked.first?.amount, 10.00)
    }

    private func primaryAmount(_ text: String) -> Double? {
        PriceTextParser.primaryPrice(in: text)?.amount
    }
}
