//
//  RatePulseAnalyzerTests.swift
//  TiloTests
//
//  Buying-power pulse states, pegged pairs, sparse series, and timeframe labels.
//

import XCTest
@testable import Tilo

final class RatePulseAnalyzerTests: XCTestCase {
    func testNearHighWhenLatestRateSitsAtThePeriodPeak() {
        let snapshot = analyse(
            from: "GBP",
            to: "JPY",
            range: .oneMonth,
            rates: [100, 102, 104, 106, 108, 110]
        )

        XCTAssertEqual(snapshot?.state, .nearHigh)
        XCTAssertEqual(snapshot?.periodHigh ?? 0, 110, accuracy: 0.0001)
        XCTAssertEqual(snapshot?.periodLow ?? 0, 100, accuracy: 0.0001)
        XCTAssertEqual(snapshot?.periodMean ?? 0, 105, accuracy: 0.0001)
        XCTAssertEqual(snapshot?.percentileRank ?? 0, 1, accuracy: 0.0001)
        XCTAssertGreaterThanOrEqual(snapshot?.rangeSpreadPercent ?? 0, 0.5)
        XCTAssertEqual(
            snapshot?.headline,
            "Strong buying power · Near 30-day high (+4.8% vs average)"
        )
    }

    func testAboveAverageWhenDeltaIsAtLeastHalfAPercentButNotNearTheHigh() {
        let snapshot = analyse(
            from: "GBP",
            to: "JPY",
            range: .oneMonth,
            rates: [100, 101, 102, 108, 103, 104]
        )

        XCTAssertEqual(snapshot?.state, .aboveAverage)
        XCTAssertEqual(snapshot?.percentileRank ?? 0, 0.8, accuracy: 0.0001)
        XCTAssertGreaterThanOrEqual(snapshot?.deltaPercentVsAverage ?? 0, 0.5)
        XCTAssertEqual(
            snapshot?.headline,
            "Above 30-day average · +1.0% more JPY per GBP"
        )
    }

    func testSteadyWhenTheLatestRateSitsWithinHalfAPercentOfTheAverage() {
        let snapshot = analyse(
            from: "GBP",
            to: "EUR",
            range: .oneMonth,
            rates: [1.170, 1.172, 1.168, 1.171, 1.169, 1.1705]
        )

        XCTAssertEqual(snapshot?.state, .steady)
        XCTAssertLessThan(abs(snapshot?.deltaPercentVsAverage ?? 99), 0.5)
        XCTAssertEqual(
            snapshot?.headline,
            "Steady rate · Right around the 30-day average"
        )
    }

    func testPeggedPairStaysSteadyEvenIfTheLatestPrintIsThePeriodHigh() {
        let snapshot = analyse(
            from: "USD",
            to: "AED",
            range: .oneMonth,
            rates: [3.6725, 3.6725, 3.6730, 3.6725, 3.6728]
        )

        XCTAssertEqual(snapshot?.state, .steady)
        XCTAssertLessThan(snapshot?.rangeSpreadPercent ?? 99, 0.5)
        XCTAssertEqual(snapshot?.fromCode, "USD")
        XCTAssertEqual(snapshot?.toCode, "AED")
        XCTAssertEqual(
            snapshot?.headline,
            "Steady rate · Right around the 30-day average"
        )
    }

    func testBelowAverageWhenDeltaIsAtMostMinusHalfAPercent() {
        let snapshot = analyse(
            from: "GBP",
            to: "JPY",
            range: .oneMonth,
            rates: [110, 108, 106, 104, 107, 105]
        )

        XCTAssertEqual(snapshot?.state, .belowAverage)
        XCTAssertEqual(snapshot?.percentileRank ?? 0, 0.2, accuracy: 0.0001)
        XCTAssertLessThanOrEqual(snapshot?.deltaPercentVsAverage ?? 0, -0.5)
        XCTAssertEqual(
            snapshot?.headline,
            "Softer than usual · Below the 30-day average (-1.6% vs average)"
        )
    }

    func testNearLowWhenLatestRateSitsAtThePeriodTrough() {
        let snapshot = analyse(
            from: "GBP",
            to: "EUR",
            range: .oneMonth,
            rates: [1.20, 1.19, 1.18, 1.17, 1.16, 1.15]
        )

        XCTAssertEqual(snapshot?.state, .nearLow)
        XCTAssertEqual(snapshot?.percentileRank ?? 1, 0, accuracy: 0.0001)
        XCTAssertEqual(snapshot?.periodLow ?? 0, 1.15, accuracy: 0.0001)
        XCTAssertEqual(
            snapshot?.headline,
            "Softer than usual · Near 30-day low (-2.1% vs average)"
        )
    }

    func testFewerThanThreeValidPointsReturnsNil() {
        XCTAssertNil(
            analyse(from: "GBP", to: "EUR", range: .oneWeek, rates: [1.17, 1.18])
        )
        XCTAssertNil(
            analyse(from: "GBP", to: "EUR", range: .oneWeek, rates: [])
        )
        XCTAssertNil(
            analyse(from: "GBP", to: "EUR", range: .oneMonth, rates: [1.17, 0, -1.2, .nan, 1.18])
        )
    }

    func testNonPositiveRatesAreIgnoredAndCanStillReturnNil() {
        XCTAssertNil(
            analyse(from: "USD", to: "AED", range: .oneYear, rates: [0, -3.67, 3.67])
        )
    }

    func testTimeframeLabelsMatchEveryChartRange() {
        XCTAssertEqual(RatePulseAnalyzer.timeframeLabel(for: .oneWeek), "7-day")
        XCTAssertEqual(RatePulseAnalyzer.timeframeLabel(for: .oneMonth), "30-day")
        XCTAssertEqual(RatePulseAnalyzer.timeframeLabel(for: .threeMonths), "3-month")
        XCTAssertEqual(RatePulseAnalyzer.timeframeLabel(for: .oneYear), "1-year")

        let rates = [100.0, 102.0, 104.0, 106.0, 108.0, 110.0]
        let expected: [(HistoricalTimeframe, String)] = [
            (.oneWeek, "7-day"),
            (.oneMonth, "30-day"),
            (.threeMonths, "3-month"),
            (.oneYear, "1-year")
        ]

        for (range, label) in expected {
            let snapshot = analyse(from: "GBP", to: "JPY", range: range, rates: rates)
            XCTAssertEqual(snapshot?.range, range)
            XCTAssertTrue(
                snapshot?.headline.contains(label) == true,
                "Expected \(label) in \(snapshot?.headline ?? "nil")"
            )
        }
    }

    func testHeadlinesStayFactualBritishEnglishWithoutAdvice() {
        let samples: [[Double]] = [
            [100, 102, 104, 106, 108, 110],
            [100, 101, 102, 108, 103, 104],
            [1.170, 1.172, 1.168, 1.171, 1.169, 1.1705],
            [110, 108, 106, 104, 107, 105],
            [1.20, 1.19, 1.18, 1.17, 1.16, 1.15]
        ]

        let banned = ["buy now", "sell", "should", "advice", "crash", "soar", "plunge"]

        for rates in samples {
            let headline = analyse(from: "GBP", to: "JPY", range: .oneMonth, rates: rates)?.headline.lowercased() ?? ""
            XCTAssertFalse(headline.isEmpty)
            for word in banned {
                XCTAssertFalse(headline.contains(word), "Headline should stay factual: \(headline)")
            }
        }
    }

    private func analyse(
        from: String,
        to: String,
        range: HistoricalTimeframe,
        rates: [Double]
    ) -> RatePulseSnapshot? {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let points = rates.enumerated().map { index, rate in
            HistoricalRate(
                date: start.addingTimeInterval(TimeInterval(index) * 86_400),
                rate: rate
            )
        }
        return RatePulseAnalyzer.analyse(
            fromCode: from,
            toCode: to,
            range: range,
            points: points
        )
    }
}
