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
