//
//  RatePulseAnalyzer.swift
//  Tilo
//
//  Pure buying-power pulse from PR 2 historical ECB points. No UIKit, no networking.
//

import Foundation

enum RatePulseState: String, Equatable, Sendable {
    case nearHigh
    case aboveAverage
    case steady
    case belowAverage
    case nearLow
}

struct RatePulseSnapshot: Equatable, Sendable {
    let fromCode: String
    let toCode: String
    let range: HistoricalTimeframe
    let currentRate: Double
    let periodHigh: Double
    let periodLow: Double
    let periodMean: Double
    /// Rank of the latest valid point in the period, from 0 (low) to 1 (high).
    let percentileRank: Double
    /// Percentage difference between the latest rate and the period mean.
    let deltaPercentVsAverage: Double
    /// Period high-to-low spread as a percentage of the mean.
    let rangeSpreadPercent: Double
    let state: RatePulseState
    let headline: String

    /// VoiceOver copy with a comma pause and the word "versus" spelled out.
    var accessibilityLabel: String {
        headline
            .replacingOccurrences(of: " · ", with: ", ")
            .replacingOccurrences(of: " vs ", with: " versus ")
    }
}

enum RatePulseAnalyzer {
    static let locale = Locale(identifier: "en_GB")
    static let minimumPointCount = 3
    static let nearExtremePercentileHigh = 0.85
    static let nearExtremePercentileLow = 0.15
    static let meaningfulMovePercent = 0.5
    static let flatSpreadPercent = 0.5

    /// Builds a calm pulse reading for the selected chart range.
    /// Returns `nil` when fewer than 3 valid, strictly positive rates remain.
    static func analyse(
        fromCode: String,
        toCode: String,
        range: HistoricalTimeframe,
        points: [HistoricalRate]
    ) -> RatePulseSnapshot? {
        let validPoints = points.filter { point in
            point.rate.isFinite && point.rate > 0
        }

        guard validPoints.count >= minimumPointCount else { return nil }

        guard let currentRate = validPoints.max(by: { $0.date < $1.date })?.rate else {
            return nil
        }

        let validRates = validPoints.map(\.rate)
        guard let periodHigh = validRates.max(),
              let periodLow = validRates.min(),
              periodHigh > 0,
              periodLow > 0 else {
            return nil
        }

        let periodMean = validRates.reduce(0, +) / Double(validRates.count)
        guard periodMean.isFinite, periodMean > 0 else { return nil }

        let percentileRank = percentileRank(of: currentRate, in: validRates)
        let deltaPercentVsAverage = ((currentRate - periodMean) / periodMean) * 100
        let rangeSpreadPercent = ((periodHigh - periodLow) / periodMean) * 100

        guard percentileRank.isFinite,
              deltaPercentVsAverage.isFinite,
              rangeSpreadPercent.isFinite else {
            return nil
        }

        let state = classify(
            percentileRank: percentileRank,
            deltaPercentVsAverage: deltaPercentVsAverage,
            rangeSpreadPercent: rangeSpreadPercent
        )

        return RatePulseSnapshot(
            fromCode: fromCode,
            toCode: toCode,
            range: range,
            currentRate: currentRate,
            periodHigh: periodHigh,
            periodLow: periodLow,
            periodMean: periodMean,
            percentileRank: percentileRank,
            deltaPercentVsAverage: deltaPercentVsAverage,
            rangeSpreadPercent: rangeSpreadPercent,
            state: state,
            headline: headline(
                state: state,
                toCode: toCode,
                range: range,
                deltaPercentVsAverage: deltaPercentVsAverage
            )
        )
    }

    static func timeframeLabel(for range: HistoricalTimeframe) -> String {
        switch range {
        case .oneWeek:
            return "7-day"
        case .oneMonth:
            return "30-day"
        case .threeMonths:
            return "3-month"
        case .oneYear:
            return "1-year"
        }
    }

    static func classify(
        percentileRank: Double,
        deltaPercentVsAverage: Double,
        rangeSpreadPercent: Double
    ) -> RatePulseState {
        if rangeSpreadPercent < flatSpreadPercent {
            return .steady
        }
        if percentileRank >= nearExtremePercentileHigh,
           deltaPercentVsAverage >= meaningfulMovePercent {
            return .nearHigh
        }
        if percentileRank <= nearExtremePercentileLow,
           deltaPercentVsAverage <= -meaningfulMovePercent {
            return .nearLow
        }
        if deltaPercentVsAverage >= meaningfulMovePercent {
            return .aboveAverage
        }
        if deltaPercentVsAverage <= -meaningfulMovePercent {
            return .belowAverage
        }
        return .steady
    }

    static func headline(
        state: RatePulseState,
        toCode: String,
        range: HistoricalTimeframe,
        deltaPercentVsAverage: Double
    ) -> String {
        let label = timeframeLabel(for: range)
        let signedDelta = signedPercent(deltaPercentVsAverage)

        switch state {
        case .nearHigh:
            return "Near \(label) high · \(signedDelta) vs average"
        case .aboveAverage:
            return "Above \(label) average · \(signedDelta) more \(toCode)"
        case .steady:
            return "Steady · Near the \(label) average"
        case .belowAverage:
            return "Below \(label) average · \(signedDelta)"
        case .nearLow:
            return "Near \(label) low · \(signedDelta) vs average"
        }
    }

    static func signedPercent(_ value: Double) -> String {
        let rounded = (value * 10).rounded() / 10
        let magnitude = abs(rounded).formatted(
            .number
                .precision(.fractionLength(1))
                .locale(locale)
        )
        // Round first so values such as ±0.02 never render as "+0.0%" or "-0.0%".
        if magnitude == "0.0" || rounded == 0 {
            return "0.0%"
        }
        if rounded > 0 {
            return "+\(magnitude)%"
        }
        return "-\(magnitude)%"
    }

    private static func percentileRank(of current: Double, in rates: [Double]) -> Double {
        let count = rates.count
        guard count > 1 else { return 0.5 }

        let below = rates.filter { $0 < current }.count
        let equal = rates.filter { $0 == current }.count
        let midRank = Double(below) + Double(max(equal - 1, 0)) / 2
        let rank = midRank / Double(count - 1)
        return min(max(rank, 0), 1)
    }
}
