//
//  MarkupShieldCalculator.swift
//  Tilo
//
//  Pure DCC / ATM markup maths. No UIKit, no networking.
//

import Foundation

enum MarkupShieldVerdict: Equatable, Sendable {
    case payInLocal(savingsHome: Double, markupPercent: Double)
    case fairRate(differenceHome: Double)
    case terminalCheaper(savingsHome: Double)
    case unavailable
}

struct MarkupShieldEvaluation: Equatable, Sendable {
    let isValid: Bool
    let localAmount: Double
    let midMarketRate: Double
    let cardFeePercent: Double
    let terminalHomeQuote: Double
    let midMarketHomeCost: Double
    let yourCardHomeCost: Double
    let terminalMarkupAmount: Double
    let markupPercentVsMidMarket: Double
    let markupPercentVsCard: Double
    let verdict: MarkupShieldVerdict

    static let unavailable = MarkupShieldEvaluation(
        isValid: false,
        localAmount: 0,
        midMarketRate: 0,
        cardFeePercent: 0,
        terminalHomeQuote: 0,
        midMarketHomeCost: 0,
        yourCardHomeCost: 0,
        terminalMarkupAmount: 0,
        markupPercentVsMidMarket: 0,
        markupPercentVsCard: 0,
        verdict: .unavailable
    )
}

struct MarkupShieldTrip: Equatable, Sendable {
    let homeCode: String
    let localCode: String
    let localAmount: Double
    let midMarketRateLocalToHome: Double

    /// Maps the converter pair onto home vs local for a terminal check.
    /// Default: top card is home, bottom card is local. If the user swapped
    /// so the locale home currency sits on the bottom card, invert the pair.
    static func resolve(
        fromCode: String,
        toCode: String,
        fromAmount: Double,
        toAmount: Double,
        fromToRate: Double,
        localeHomeCode: String
    ) -> MarkupShieldTrip {
        let inverted = fromCode != localeHomeCode && toCode == localeHomeCode
        if inverted {
            return MarkupShieldTrip(
                homeCode: toCode,
                localCode: fromCode,
                localAmount: sanitisedAmount(fromAmount),
                midMarketRateLocalToHome: sanitisedRate(fromToRate)
            )
        }

        let inverseRate = fromToRate > 0 && fromToRate.isFinite ? (1 / fromToRate) : 0
        return MarkupShieldTrip(
            homeCode: fromCode,
            localCode: toCode,
            localAmount: sanitisedAmount(toAmount),
            midMarketRateLocalToHome: sanitisedRate(inverseRate)
        )
    }

    private static func sanitisedAmount(_ value: Double) -> Double {
        guard value.isFinite, value > 0 else { return 0 }
        return value
    }

    private static func sanitisedRate(_ value: Double) -> Double {
        guard value.isFinite, value > 0 else { return 0 }
        return value
    }
}

enum MarkupShieldCalculator {
    static let fairRateThresholdPercent = 0.5
    static let minimumFeePercent = 0.0
    static let maximumFeePercent = 25.0

    static func clampFeePercent(_ value: Double) -> Double {
        guard value.isFinite else { return minimumFeePercent }
        return min(max(value, minimumFeePercent), maximumFeePercent)
    }

    /// Destination amount after a card FX fee. Mid-market local units shrink
    /// because the same home spend buys less once the fee is applied.
    static func feeAdjustedDestinationAmount(midMarketAmount: Double, feePercent: Double) -> Double {
        guard midMarketAmount.isFinite, midMarketAmount >= 0 else { return 0 }
        let fee = clampFeePercent(feePercent)
        let multiplier = 1 + fee / 100
        guard multiplier > 0 else { return 0 }
        return midMarketAmount / multiplier
    }

    /// Source amount after a card FX fee. Paying a local total costs more
    /// home currency once the fee is applied.
    static func feeAdjustedSourceAmount(midMarketAmount: Double, feePercent: Double) -> Double {
        guard midMarketAmount.isFinite, midMarketAmount >= 0 else { return 0 }
        let fee = clampFeePercent(feePercent)
        return midMarketAmount * (1 + fee / 100)
    }

    /// Applies the card fee to a Convert result.
    /// `local → home` increases the home-currency cost; `home → local` reduces
    /// the local amount received.
    static func applyConverterFee(
        midMarketConverted: Double,
        feePercent: Double,
        destinationIsHome: Bool
    ) -> Double {
        guard feePercent > 0 else { return midMarketConverted }
        if destinationIsHome {
            return feeAdjustedSourceAmount(midMarketAmount: midMarketConverted, feePercent: feePercent)
        }
        return feeAdjustedDestinationAmount(midMarketAmount: midMarketConverted, feePercent: feePercent)
    }

    /// Recovers the mid-market amount from a fee-adjusted Convert field.
    static func midMarketAmountBeforeFee(
        displayed: Double,
        feePercent: Double,
        displayedIsHomeCost: Bool
    ) -> Double {
        guard displayed.isFinite else { return 0 }
        guard feePercent > 0 else { return displayed }
        let multiplier = 1 + clampFeePercent(feePercent) / 100
        guard multiplier > 0 else { return displayed }
        if displayedIsHomeCost {
            return displayed / multiplier
        }
        return displayed * multiplier
    }

    static func evaluate(
        localAmount: Double,
        midMarketRate: Double,
        cardFeePercent: Double,
        terminalHomeQuote: Double
    ) -> MarkupShieldEvaluation {
        guard isPositiveFinite(localAmount),
              isPositiveFinite(midMarketRate),
              isPositiveFinite(terminalHomeQuote),
              cardFeePercent.isFinite,
              cardFeePercent >= 0
        else {
            return .unavailable
        }

        let fee = clampFeePercent(cardFeePercent)
        let midMarketHomeCost = localAmount * midMarketRate
        guard isPositiveFinite(midMarketHomeCost) else { return .unavailable }

        let yourCardHomeCost = midMarketHomeCost * (1 + fee / 100)
        guard isPositiveFinite(yourCardHomeCost) else { return .unavailable }

        let terminalMarkupAmount = terminalHomeQuote - yourCardHomeCost
        let markupPercentVsMidMarket = ((terminalHomeQuote - midMarketHomeCost) / midMarketHomeCost) * 100
        let markupPercentVsCard = ((terminalHomeQuote - yourCardHomeCost) / yourCardHomeCost) * 100

        guard markupPercentVsCard.isFinite, markupPercentVsMidMarket.isFinite else {
            return .unavailable
        }

        let verdict: MarkupShieldVerdict
        if markupPercentVsCard >= fairRateThresholdPercent {
            verdict = .payInLocal(
                savingsHome: terminalMarkupAmount,
                markupPercent: markupPercentVsCard
            )
        } else if markupPercentVsCard <= -fairRateThresholdPercent {
            verdict = .terminalCheaper(savingsHome: yourCardHomeCost - terminalHomeQuote)
        } else {
            verdict = .fairRate(differenceHome: terminalMarkupAmount)
        }

        return MarkupShieldEvaluation(
            isValid: true,
            localAmount: localAmount,
            midMarketRate: midMarketRate,
            cardFeePercent: fee,
            terminalHomeQuote: terminalHomeQuote,
            midMarketHomeCost: midMarketHomeCost,
            yourCardHomeCost: yourCardHomeCost,
            terminalMarkupAmount: terminalMarkupAmount,
            markupPercentVsMidMarket: markupPercentVsMidMarket,
            markupPercentVsCard: markupPercentVsCard,
            verdict: verdict
        )
    }

    private static func isPositiveFinite(_ value: Double) -> Bool {
        value.isFinite && value > 0
    }
}
