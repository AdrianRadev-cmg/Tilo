//
//  QuickLaunchIntentsTests.swift
//  TiloTests
//
//  Deep-link parsing and offline quick-convert formatting for PR 9.
//

import XCTest
@testable import Tilo

final class QuickLaunchIntentsTests: XCTestCase {
    func testParseScanDeepLink() {
        XCTAssertEqual(TiloDeepLink.parse(URL(string: "tilo://scan")!), .scan)
        XCTAssertEqual(TiloDeepLink.parse("tilo://scan"), .scan)
    }

    func testParseConvertDeepLink() {
        XCTAssertEqual(TiloDeepLink.parse(URL(string: "tilo://convert")!), .convert)
    }

    func testParseLandingDeepLink() {
        XCTAssertEqual(TiloDeepLink.parse(URL(string: "tilo://landing")!), .landing)
    }

    func testParseProDeepLinkPreservesPaywallRoute() {
        XCTAssertEqual(TiloDeepLink.parse(URL(string: "tilo://pro")!), .pro)
        XCTAssertEqual(TiloDeepLink.pro.url.absoluteString, "tilo://pro")
    }

    func testParseWidgetTapDeepLink() {
        XCTAssertEqual(TiloDeepLink.parse(URL(string: "tilo://widget-tap")!), .widgetTap)
    }

    func testInvalidURLsReturnNil() {
        XCTAssertNil(TiloDeepLink.parse(URL(string: "https://tilo.travel/scan")!))
        XCTAssertNil(TiloDeepLink.parse(URL(string: "tilo://unknown")!))
        XCTAssertNil(TiloDeepLink.parse(URL(string: "tilo://")!))
        XCTAssertNil(TiloDeepLink.parse("not a url"))
        XCTAssertNil(TiloDeepLink.parse(""))
        XCTAssertNil(TiloDeepLink.parse(URL(string: "tilo://scanner")!))
    }

    func testParseIsCaseInsensitiveForSchemeAndHost() {
        XCTAssertEqual(TiloDeepLink.parse(URL(string: "TILO://SCAN")!), .scan)
        XCTAssertEqual(TiloDeepLink.parse(URL(string: "tilo://Convert")!), .convert)
    }

    func testYenToPoundsDialogFormatting() {
        let dialog = TiloQuickConvert.dialog(
            amount: 1_850,
            fromCode: "JPY",
            converted: 9.62,
            toCode: "GBP"
        )
        XCTAssertEqual(dialog, "¥1,850 is £9.62")
    }

    func testOfflineQuickConvertUsesCachedUSDRates() {
        let converted = TiloQuickConvert.convert(
            amount: 1_850,
            fromCode: "JPY",
            toCode: "GBP",
            usdRates: [
                "USD": 1,
                "JPY": 192.3076923077,
                "GBP": 1
            ]
        )
        XCTAssertNotNil(converted)
        XCTAssertEqual(converted ?? 0, 9.62, accuracy: 0.001)
    }

    func testPerformDefaultsToSavedPairAndFormatsDialog() {
        let pair = CurrencyPair(
            fromCode: "GBP",
            fromName: "British Pound",
            fromFlag: "🇬🇧",
            toCode: "JPY",
            toName: "Japanese Yen",
            toFlag: "🇯🇵",
            exchangeRate: 192.3076923077
        )

        let result = TiloQuickConvert.perform(
            amount: 10,
            fromCode: nil,
            toCode: nil,
            pair: pair,
            usdRates: nil
        )

        XCTAssertEqual(result?.fromCode, "GBP")
        XCTAssertEqual(result?.toCode, "JPY")
        XCTAssertEqual(result?.converted ?? 0, 1_923.0769, accuracy: 0.01)
        XCTAssertEqual(result?.dialog, "£10.00 is ¥1,923")
    }

    func testReversePairUsesCachedRate() {
        let pair = CurrencyPair(
            fromCode: "GBP",
            fromName: "British Pound",
            fromFlag: "🇬🇧",
            toCode: "JPY",
            toName: "Japanese Yen",
            toFlag: "🇯🇵",
            exchangeRate: 192.3076923077
        )

        let result = TiloQuickConvert.perform(
            amount: 1_850,
            fromCode: "JPY",
            toCode: "GBP",
            pair: pair,
            usdRates: nil
        )

        XCTAssertEqual(result?.dialog, "¥1,850 is £9.62")
    }

    func testInvalidAmountDoesNotConvert() {
        XCTAssertNil(
            TiloQuickConvert.convert(
                amount: 0,
                fromCode: "GBP",
                toCode: "EUR",
                usdRates: ["GBP": 0.79, "EUR": 0.92]
            )
        )
        XCTAssertNil(
            TiloQuickConvert.perform(
                amount: -4,
                fromCode: "GBP",
                toCode: "EUR",
                pair: nil,
                usdRates: ["GBP": 0.79, "EUR": 0.92]
            )
        )
    }

    func testSubOneRateFormattingUsesFourDecimalPlaces() {
        XCTAssertEqual(TiloQuickConvert.formatRate(0.00642), "0.00642")
        XCTAssertEqual(TiloQuickConvert.formatRate(0.79), "0.7900")
        XCTAssertEqual(TiloQuickConvert.formatRate(1.173), "1.173")
        XCTAssertEqual(TiloQuickConvert.formatRate(192.31), "192.31")
    }

    func testCollidingDollarSymbolsFallBackToISOCodes() {
        let dialog = TiloQuickConvert.dialog(
            amount: 100,
            fromCode: "CAD",
            converted: 73.12,
            toCode: "USD"
        )
        XCTAssertEqual(dialog, "100.00 CAD is 73.12 USD")
    }

    func testAEDUsesDirhamSymbol() {
        XCTAssertEqual(TiloQuickConvert.currencySymbol(for: "AED"), "د.إ")
    }

    func testPendingRouteStoreAndConsume() {
        TiloPendingRoute.store(.scan)
        XCTAssertEqual(TiloPendingRoute.consume(), .scan)
        XCTAssertNil(TiloPendingRoute.consume())

        TiloPendingRoute.store(.landing)
        XCTAssertEqual(UserDefaults.shared.string(forKey: TiloDeepLink.pendingRouteKey), "landing")
        XCTAssertEqual(TiloPendingRoute.consume(), .landing)
        XCTAssertNil(UserDefaults.shared.string(forKey: TiloDeepLink.pendingRouteKey))
    }

    func testParseMarkupDeepLink() {
        XCTAssertEqual(TiloDeepLink.parse(URL(string: "tilo://markup")!), .markup)
    }

    func testMissingRatesReturnNil() {
        XCTAssertNil(
            TiloQuickConvert.perform(
                amount: 20,
                fromCode: "GBP",
                toCode: "THB",
                pair: CurrencyPair(
                    fromCode: "GBP",
                    fromName: "British Pound",
                    fromFlag: "🇬🇧",
                    toCode: "JPY",
                    toName: "Japanese Yen",
                    toFlag: "🇯🇵",
                    exchangeRate: 192.31
                ),
                usdRates: nil
            )
        )
    }
}
