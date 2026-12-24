//
//  LandingModeTests.swift
//  TiloTests
//
//  Smart denomination scaling, card-fee cheat-sheet maths, and country mapping.
//

import XCTest
@testable import Tilo

final class LandingModeTests: XCTestCase {
    func testSmartDenominationsForHighValueCurrencies() {
        XCTAssertEqual(TiloLiveActivityCheatSheet.smartDenominations(for: "GBP"), [10, 50, 100])
        XCTAssertEqual(TiloLiveActivityCheatSheet.smartDenominations(for: "EUR"), [10, 50, 100])
        XCTAssertEqual(TiloLiveActivityCheatSheet.smartDenominations(for: "USD"), [10, 50, 100])
        XCTAssertEqual(TiloLiveActivityCheatSheet.smartDenominations(for: "gbp"), [10, 50, 100])
    }

    func testSmartDenominationsForYenAndWon() {
        XCTAssertEqual(TiloLiveActivityCheatSheet.smartDenominations(for: "JPY"), [1_000, 5_000, 10_000])
        XCTAssertEqual(TiloLiveActivityCheatSheet.smartDenominations(for: "KRW"), [1_000, 5_000, 10_000])
    }

    func testSmartDenominationsForDongAndRupiah() {
        XCTAssertEqual(TiloLiveActivityCheatSheet.smartDenominations(for: "VND"), [50_000, 100_000, 500_000])
        XCTAssertEqual(TiloLiveActivityCheatSheet.smartDenominations(for: "IDR"), [50_000, 100_000, 500_000])
    }

    func testUnknownCurrencyFallsBackToHighValueScale() {
        XCTAssertEqual(TiloLiveActivityCheatSheet.smartDenominations(for: "XYZ"), [10, 50, 100])
    }

    func testHomeAmountWithoutFeeDividesByRate() {
        let home = TiloLiveActivityCheatSheet.homeAmount(
            localAmount: 1_000,
            rate: 200,
            cardFeePercent: 0
        )
        XCTAssertEqual(home, 5, accuracy: 0.0001)
    }

    func testCardFeeIncreasesHomeCostOfLocalSpend() {
        let midMarket = TiloLiveActivityCheatSheet.homeAmount(
            localAmount: 1_000,
            rate: 200,
            cardFeePercent: 0
        )
        let withFee = TiloLiveActivityCheatSheet.homeAmount(
            localAmount: 1_000,
            rate: 200,
            cardFeePercent: 3
        )
        XCTAssertEqual(midMarket, 5, accuracy: 0.0001)
        XCTAssertEqual(withFee, 5.15, accuracy: 0.0001)
        XCTAssertGreaterThan(withFee, midMarket)
    }

    func testCardFeeIsClampedAndInvalidInputsReturnZero() {
        XCTAssertEqual(
            TiloLiveActivityCheatSheet.homeAmount(localAmount: 1_000, rate: 200, cardFeePercent: 40),
            5 * 1.25,
            accuracy: 0.0001
        )
        XCTAssertEqual(
            TiloLiveActivityCheatSheet.homeAmount(localAmount: 1_000, rate: 0, cardFeePercent: 0),
            0
        )
        XCTAssertEqual(
            TiloLiveActivityCheatSheet.homeAmount(localAmount: -10, rate: 200, cardFeePercent: 0),
            0
        )
        XCTAssertEqual(
            TiloLiveActivityCheatSheet.homeAmount(localAmount: 1_000, rate: .nan, cardFeePercent: 0),
            0
        )
    }

    func testMakeDenominationsAppliesFeeAcrossJPYCheatSheet() {
        let denominations = TiloLiveActivityCheatSheet.makeDenominations(
            localCurrency: "JPY",
            rate: 200,
            cardFeePercent: 3
        )
        XCTAssertEqual(denominations.map(\.localAmount), [1_000, 5_000, 10_000])
        XCTAssertEqual(denominations[0].homeAmount, 5.15, accuracy: 0.0001)
        XCTAssertEqual(denominations[1].homeAmount, 25.75, accuracy: 0.0001)
        XCTAssertEqual(denominations[2].homeAmount, 51.50, accuracy: 0.0001)
    }

    func testCountryCurrencyMapperCoversTopTravelDestinations() {
        XCTAssertGreaterThanOrEqual(CountryCurrencyMapper.mappedCountryCount, 60)
        XCTAssertEqual(CountryCurrencyMapper.currencyCode(forCountry: "JP"), "JPY")
        XCTAssertEqual(CountryCurrencyMapper.currencyCode(forCountry: "TH"), "THB")
        XCTAssertEqual(CountryCurrencyMapper.currencyCode(forCountry: "VN"), "VND")
        XCTAssertEqual(CountryCurrencyMapper.currencyCode(forCountry: "GB"), "GBP")
        XCTAssertEqual(CountryCurrencyMapper.currencyCode(forCountry: "US"), "USD")
        XCTAssertEqual(CountryCurrencyMapper.currencyCode(forCountry: "AE"), "AED")
        XCTAssertEqual(CountryCurrencyMapper.currencyCode(forCountry: "SG"), "SGD")
        XCTAssertEqual(CountryCurrencyMapper.currencyCode(forCountry: "KR"), "KRW")
        XCTAssertEqual(CountryCurrencyMapper.currencyCode(forCountry: "ID"), "IDR")
        XCTAssertEqual(CountryCurrencyMapper.currencyCode(forCountry: "jp"), "JPY")
    }

    func testEurozoneCountriesShareEuro() {
        for country in ["FR", "DE", "IT", "ES", "PT", "NL", "GR", "IE", "AT", "BE", "FI"] {
            XCTAssertEqual(
                CountryCurrencyMapper.currencyCode(forCountry: country),
                "EUR",
                "\(country) should map to EUR"
            )
        }
    }

    func testUnknownCountryReturnsNil() {
        XCTAssertNil(CountryCurrencyMapper.currencyCode(forCountry: "ZZ"))
        XCTAssertNil(CountryCurrencyMapper.currencyCode(forCountry: ""))
    }

    func testAdaptiveRateFormattingForHighAndLowUnitPairs() {
        XCTAssertEqual(TiloLiveActivityCheatSheet.formatRate(194.2), "194.2")
        XCTAssertEqual(TiloLiveActivityCheatSheet.formatRate(32_450), "32,450")
        XCTAssertEqual(TiloLiveActivityCheatSheet.formatRate(0.0052), "0.0052")
        XCTAssertEqual(
            TiloLiveActivityCheatSheet.formatRateLine(sourceCode: "GBP", targetCode: "JPY", rate: 194.2),
            "1 GBP = 194.2 JPY"
        )
        XCTAssertEqual(
            TiloLiveActivityCheatSheet.formatRateLine(sourceCode: "JPY", targetCode: "GBP", rate: 0.0052),
            "1 JPY = 0.0052 GBP"
        )
        XCTAssertEqual(
            TiloLiveActivityCheatSheet.formatRateLine(sourceCode: "VND", targetCode: "GBP", rate: 0.000031),
            "1 VND = 0.000031 GBP"
        )
        XCTAssertEqual(TiloLiveActivityCheatSheet.formatRate(0.000031), "0.000031")
        XCTAssertNotEqual(TiloLiveActivityCheatSheet.formatRate(0.000031), "0.0000")
        XCTAssertEqual(
            TiloLiveActivityCheatSheet.formatHomeAmount(0.000031, currencyCode: "GBP", symbol: "£"),
            "£0.000031"
        )
        XCTAssertEqual(
            TiloLiveActivityCheatSheet.formatRateLine(sourceCode: "GBP", targetCode: "VND", rate: 32_450),
            "1 GBP = 32,450 VND"
        )
    }

    func testCompactRateFormattingForIsland() {
        XCTAssertEqual(TiloLiveActivityCheatSheet.formatCompactRate(194.2), "194.2")
        XCTAssertEqual(TiloLiveActivityCheatSheet.formatCompactRate(32_450), "32k")
        XCTAssertEqual(TiloLiveActivityCheatSheet.formatCompactRate(12.5), "12.50")
        XCTAssertEqual(TiloLiveActivityCheatSheet.formatCompactRate(0.0052), "0.0052")
        XCTAssertEqual(TiloLiveActivityCheatSheet.formatCompactRate(0.152), "0.152")
        XCTAssertEqual(TiloLiveActivityCheatSheet.formatCompactRate(0.000031), "0.000031")
        XCTAssertNotEqual(TiloLiveActivityCheatSheet.formatCompactRate(0.000031), "0.0000")
    }

    func testCompactLeadingUsesSymbolsOnlyWhenBothAreSingleCharacter() {
        XCTAssertEqual(
            TiloLiveActivityCheatSheet.compactLeadingLabel(
                sourceSymbol: "£",
                targetSymbol: "¥",
                targetCode: "JPY"
            ),
            "£→¥"
        )
        XCTAssertEqual(
            TiloLiveActivityCheatSheet.compactLeadingLabel(
                sourceSymbol: "£",
                targetSymbol: "Rp",
                targetCode: "IDR"
            ),
            "IDR"
        )
        XCTAssertEqual(
            TiloLiveActivityCheatSheet.compactLeadingLabel(
                sourceSymbol: "د.إ",
                targetSymbol: "£",
                targetCode: "GBP"
            ),
            "GBP"
        )
    }

    func testBannerOverlineUsesDestinationOrFallsBack() {
        XCTAssertEqual(
            TiloLiveActivityCheatSheet.bannerOverline(destinationLabel: "Japan"),
            "TILO · JAPAN"
        )
        XCTAssertEqual(
            TiloLiveActivityCheatSheet.bannerOverline(destinationLabel: "  "),
            "TILO · LANDING MODE"
        )
    }

    func testAEDUsesDirhamSymbol() {
        XCTAssertEqual(TiloLiveActivityCheatSheet.currencySymbol(for: "AED"), "د.إ")
    }

    func testDestinationLabelUsesCountryNameWhenKnown() {
        XCTAssertEqual(
            CountryCurrencyMapper.destinationLabel(forCountry: "JP", currencyCode: "JPY"),
            "Japan"
        )
        XCTAssertEqual(
            CountryCurrencyMapper.destinationLabel(forCountry: "ZZ", currencyCode: "GBP"),
            "GBP"
        )
    }
}
