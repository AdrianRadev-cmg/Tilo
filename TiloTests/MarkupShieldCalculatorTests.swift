//
//  MarkupShieldCalculatorTests.swift
//  TiloTests
//
//  Card-fee presets, DCC verdicts, fair-rate threshold, clamping, and guards.
//

import XCTest
@testable import Tilo

final class MarkupShieldCalculatorTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "tilo.markup.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    // MARK: - Presets

    @MainActor
    func testDefaultPresetIsZeroPercentAndLeavesFeeOff() {
        let settings = CardFeeSettings(defaults: defaults)
        XCTAssertEqual(settings.preset, .zeroPercent)
        XCTAssertEqual(settings.feePercent, 0)
        XCTAssertFalse(settings.includeFeeInMainConverter)
        XCTAssertFalse(settings.appliesFeeToMainConverter)
        XCTAssertEqual(CardFeePreset.zeroPercent.shortLabel, "0%")
        XCTAssertEqual(CardFeePreset.zeroPercent.detailLabel, "Monzo / Revolut")
    }

    @MainActor
    func testBankStandardPresetIsThreePercent() {
        let settings = CardFeeSettings(defaults: defaults)
        settings.selectPreset(.bankStandard)
        XCTAssertEqual(settings.preset, .bankStandard)
        XCTAssertEqual(settings.feePercent, 3)
        XCTAssertEqual(CardFeePreset.bankStandard.shortLabel, "+3%")
        XCTAssertEqual(CardFeePreset.bankStandard.detailLabel, "Bank card")
    }

    @MainActor
    func testCustomPresetUsesClampedUserPercent() {
        let settings = CardFeeSettings(defaults: defaults)
        settings.setCustomPercent(4.5)
        XCTAssertEqual(settings.preset, .custom)
        XCTAssertEqual(settings.feePercent, 4.5, accuracy: 0.0001)
    }

    @MainActor
    func testPresetsPersistAcrossSettingsInstances() {
        let first = CardFeeSettings(defaults: defaults)
        first.selectPreset(.bankStandard)
        first.includeFeeInMainConverter = true
        first.setCustomPercent(2.25)
        first.selectPreset(.custom)

        let second = CardFeeSettings(defaults: defaults)
        XCTAssertEqual(second.preset, .custom)
        XCTAssertEqual(second.customPercent, 2.25, accuracy: 0.0001)
        XCTAssertTrue(second.includeFeeInMainConverter)
        XCTAssertEqual(second.feePercent, 2.25, accuracy: 0.0001)
    }

    func testZeroPercentPresetDoesNotChangeCardCost() {
        let result = MarkupShieldCalculator.evaluate(
            localAmount: 100,
            midMarketRate: 0.85,
            cardFeePercent: CardFeePreset.zeroPercent.builtInPercent ?? -1,
            terminalHomeQuote: 90
        )
        XCTAssertTrue(result.isValid)
        XCTAssertEqual(result.midMarketHomeCost, 85, accuracy: 0.0001)
        XCTAssertEqual(result.yourCardHomeCost, 85, accuracy: 0.0001)
    }

    func testBankStandardPresetMarksUpCardCostByThreePercent() {
        let result = MarkupShieldCalculator.evaluate(
            localAmount: 100,
            midMarketRate: 0.85,
            cardFeePercent: CardFeePreset.bankStandard.builtInPercent ?? -1,
            terminalHomeQuote: 90
        )
        XCTAssertTrue(result.isValid)
        XCTAssertEqual(result.yourCardHomeCost, 85 * 1.03, accuracy: 0.0001)
    }

    func testCustomFeePercentIsAppliedToCardCost() {
        let result = MarkupShieldCalculator.evaluate(
            localAmount: 200,
            midMarketRate: 0.5,
            cardFeePercent: 4.5,
            terminalHomeQuote: 110
        )
        XCTAssertTrue(result.isValid)
        XCTAssertEqual(result.midMarketHomeCost, 100, accuracy: 0.0001)
        XCTAssertEqual(result.yourCardHomeCost, 104.5, accuracy: 0.0001)
    }

    // MARK: - DCC verdicts

    func testPayInLocalWhenTerminalQuoteExceedsCardCost() {
        let result = MarkupShieldCalculator.evaluate(
            localAmount: 100,
            midMarketRate: 0.85,
            cardFeePercent: 0,
            terminalHomeQuote: 90.82
        )
        XCTAssertEqual(result.terminalMarkupAmount, 5.82, accuracy: 0.0001)
        guard case .payInLocal(let savings, let markup) = result.verdict else {
            return XCTFail("Expected pay-in-local verdict, got \(result.verdict)")
        }
        XCTAssertEqual(savings, 5.82, accuracy: 0.0001)
        XCTAssertGreaterThanOrEqual(markup, 0.5)
        XCTAssertEqual(result.markupPercentVsMidMarket, (5.82 / 85) * 100, accuracy: 0.0001)
        XCTAssertEqual(result.markupPercentVsCard, markup, accuracy: 0.0001)
    }

    func testFairRateWhenQuoteIsWithinHalfPercent() {
        let cardCost = 85.0
        let quote = cardCost * 1.004
        let result = MarkupShieldCalculator.evaluate(
            localAmount: 100,
            midMarketRate: 0.85,
            cardFeePercent: 0,
            terminalHomeQuote: quote
        )
        guard case .fairRate(let difference) = result.verdict else {
            return XCTFail("Expected fair-rate verdict, got \(result.verdict)")
        }
        XCTAssertEqual(difference, quote - cardCost, accuracy: 0.0001)
        XCTAssertLessThan(abs(result.markupPercentVsCard), 0.5)
    }

    func testFairRateIncludesExactHalfPercentBoundaryAsPayInLocal() {
        let cardCost = 100.0
        let quote = cardCost * 1.005
        let result = MarkupShieldCalculator.evaluate(
            localAmount: 100,
            midMarketRate: 1,
            cardFeePercent: 0,
            terminalHomeQuote: quote
        )
        guard case .payInLocal = result.verdict else {
            return XCTFail("0.5% dearer should recommend paying in local currency")
        }
    }

    func testTerminalCheaperWhenQuoteIsLowerByHalfPercentOrMore() {
        let result = MarkupShieldCalculator.evaluate(
            localAmount: 100,
            midMarketRate: 0.85,
            cardFeePercent: 0,
            terminalHomeQuote: 80
        )
        guard case .terminalCheaper(let savings) = result.verdict else {
            return XCTFail("Expected terminal-cheaper verdict, got \(result.verdict)")
        }
        XCTAssertEqual(savings, 5, accuracy: 0.0001)
    }

    func testBankFeeCanFlipAQuoteFromPayLocalToFair() {
        let withoutFee = MarkupShieldCalculator.evaluate(
            localAmount: 100,
            midMarketRate: 1,
            cardFeePercent: 0,
            terminalHomeQuote: 102
        )
        guard case .payInLocal = withoutFee.verdict else {
            return XCTFail("A 2% terminal markup should beat a 0% card")
        }

        let withBankFee = MarkupShieldCalculator.evaluate(
            localAmount: 100,
            midMarketRate: 1,
            cardFeePercent: 3,
            terminalHomeQuote: 102
        )
        guard case .terminalCheaper = withBankFee.verdict else {
            return XCTFail("A 3% card fee should make a 2% terminal quote cheaper")
        }
    }

    // MARK: - Clamping and guards

    func testCustomFeeClampsToZeroThroughTwentyFive() {
        XCTAssertEqual(MarkupShieldCalculator.clampFeePercent(-4), 0)
        XCTAssertEqual(MarkupShieldCalculator.clampFeePercent(0), 0)
        XCTAssertEqual(MarkupShieldCalculator.clampFeePercent(12.5), 12.5)
        XCTAssertEqual(MarkupShieldCalculator.clampFeePercent(25), 25)
        XCTAssertEqual(MarkupShieldCalculator.clampFeePercent(40), 25)
        XCTAssertEqual(MarkupShieldCalculator.clampFeePercent(.nan), 0)
        XCTAssertEqual(MarkupShieldCalculator.clampFeePercent(.infinity), 0)
    }

    @MainActor
    func testSettingsClampCustomPercentOnWrite() {
        let settings = CardFeeSettings(defaults: defaults)
        settings.setCustomPercent(99)
        XCTAssertEqual(settings.customPercent, 25)
        settings.setCustomPercent(-3)
        XCTAssertEqual(settings.customPercent, 0)
    }

    func testZeroAndNegativeInputsAreRejected() {
        XCTAssertEqual(
            MarkupShieldCalculator.evaluate(
                localAmount: 0,
                midMarketRate: 0.85,
                cardFeePercent: 0,
                terminalHomeQuote: 90
            ).verdict,
            .unavailable
        )
        XCTAssertEqual(
            MarkupShieldCalculator.evaluate(
                localAmount: 100,
                midMarketRate: 0,
                cardFeePercent: 0,
                terminalHomeQuote: 90
            ).verdict,
            .unavailable
        )
        XCTAssertEqual(
            MarkupShieldCalculator.evaluate(
                localAmount: 100,
                midMarketRate: 0.85,
                cardFeePercent: 0,
                terminalHomeQuote: 0
            ).verdict,
            .unavailable
        )
        XCTAssertEqual(
            MarkupShieldCalculator.evaluate(
                localAmount: -10,
                midMarketRate: 0.85,
                cardFeePercent: 0,
                terminalHomeQuote: 90
            ).verdict,
            .unavailable
        )
        XCTAssertEqual(
            MarkupShieldCalculator.evaluate(
                localAmount: 100,
                midMarketRate: -0.85,
                cardFeePercent: 0,
                terminalHomeQuote: 90
            ).verdict,
            .unavailable
        )
        XCTAssertEqual(
            MarkupShieldCalculator.evaluate(
                localAmount: 100,
                midMarketRate: 0.85,
                cardFeePercent: -1,
                terminalHomeQuote: 90
            ).verdict,
            .unavailable
        )
    }

    func testNonFiniteInputsAreRejected() {
        XCTAssertFalse(
            MarkupShieldCalculator.evaluate(
                localAmount: .nan,
                midMarketRate: 0.85,
                cardFeePercent: 0,
                terminalHomeQuote: 90
            ).isValid
        )
        XCTAssertFalse(
            MarkupShieldCalculator.evaluate(
                localAmount: 100,
                midMarketRate: .infinity,
                cardFeePercent: 0,
                terminalHomeQuote: 90
            ).isValid
        )
        XCTAssertFalse(
            MarkupShieldCalculator.evaluate(
                localAmount: 100,
                midMarketRate: 0.85,
                cardFeePercent: .nan,
                terminalHomeQuote: 90
            ).isValid
        )
        XCTAssertFalse(
            MarkupShieldCalculator.evaluate(
                localAmount: 100,
                midMarketRate: 0.85,
                cardFeePercent: 0,
                terminalHomeQuote: .infinity
            ).isValid
        )
    }

    func testFeeAdjustedConverterAmounts() {
        XCTAssertEqual(
            MarkupShieldCalculator.feeAdjustedDestinationAmount(midMarketAmount: 117, feePercent: 3),
            117 / 1.03,
            accuracy: 0.0001
        )
        XCTAssertEqual(
            MarkupShieldCalculator.feeAdjustedSourceAmount(midMarketAmount: 100, feePercent: 3),
            103,
            accuracy: 0.0001
        )
        XCTAssertEqual(
            MarkupShieldCalculator.feeAdjustedDestinationAmount(midMarketAmount: 117, feePercent: 0),
            117,
            accuracy: 0.0001
        )
    }

    func testHomeToLocalConverterFeeReducesLocalReceived() {
        let displayed = MarkupShieldCalculator.applyConverterFee(
            midMarketConverted: 117,
            feePercent: 3,
            destinationIsHome: false
        )
        XCTAssertEqual(displayed, 117 / 1.03, accuracy: 0.0001)
        XCTAssertEqual(
            MarkupShieldCalculator.midMarketAmountBeforeFee(
                displayed: displayed,
                feePercent: 3,
                displayedIsHomeCost: false
            ),
            117,
            accuracy: 0.0001
        )
    }

    func testLocalToHomeConverterFeeIncreasesHomeCost() {
        let displayed = MarkupShieldCalculator.applyConverterFee(
            midMarketConverted: 85,
            feePercent: 3,
            destinationIsHome: true
        )
        XCTAssertEqual(displayed, 87.55, accuracy: 0.0001)
        XCTAssertEqual(
            MarkupShieldCalculator.midMarketAmountBeforeFee(
                displayed: displayed,
                feePercent: 3,
                displayedIsHomeCost: true
            ),
            85,
            accuracy: 0.0001
        )
    }

    func testTripResolveUsesBottomCardAsLocalByDefault() {
        let trip = MarkupShieldTrip.resolve(
            fromCode: "GBP",
            toCode: "EUR",
            fromAmount: 100,
            toAmount: 117,
            fromToRate: 1.17,
            localeHomeCode: "GBP"
        )
        XCTAssertEqual(trip.homeCode, "GBP")
        XCTAssertEqual(trip.localCode, "EUR")
        XCTAssertEqual(trip.localAmount, 117)
        XCTAssertEqual(trip.midMarketRateLocalToHome, 1 / 1.17, accuracy: 0.0001)
    }

    func testTripResolveInvertsWhenHomeCurrencyIsOnTheBottomCard() {
        let trip = MarkupShieldTrip.resolve(
            fromCode: "EUR",
            toCode: "GBP",
            fromAmount: 117,
            toAmount: 100,
            fromToRate: 0.85,
            localeHomeCode: "GBP"
        )
        XCTAssertEqual(trip.homeCode, "GBP")
        XCTAssertEqual(trip.localCode, "EUR")
        XCTAssertEqual(trip.localAmount, 117)
        XCTAssertEqual(trip.midMarketRateLocalToHome, 0.85, accuracy: 0.0001)
    }
}
