//
//  TiloLiveActivity.swift
//  TiloWidget
//
//  Lock Screen, StandBy, and Dynamic Island presentations for Landing Mode.
//

import ActivityKit
import SwiftUI
import WidgetKit

struct TiloLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TiloLiveActivityAttributes.self) { context in
            TiloLiveActivityLockScreenView(context: context)
                .widgetURL(URL(string: "tilo://convert"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text("\(context.attributes.sourceCode) → \(context.attributes.targetCode)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(TiloLiveActivityCheatSheet.formatRateLine(
                        sourceCode: context.attributes.sourceCode,
                        targetCode: context.attributes.targetCode,
                        rate: context.state.rate
                    ))
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack(spacing: 8) {
                        ForEach(Array(context.state.denominations.prefix(3).enumerated()), id: \.offset) { _, denomination in
                            VStack(spacing: 2) {
                                Text(
                                    TiloLiveActivityCheatSheet.formatLocalAmount(
                                        denomination.localAmount,
                                        currencyCode: context.attributes.targetCode,
                                        symbol: context.attributes.targetSymbol
                                    )
                                )
                                .font(.caption2.weight(.medium).monospacedDigit())
                                .foregroundStyle(.white.opacity(0.72))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)

                                Text(
                                    TiloLiveActivityCheatSheet.formatHomeAmount(
                                        denomination.homeAmount,
                                        currencyCode: context.attributes.sourceCode,
                                        symbol: context.attributes.sourceSymbol
                                    )
                                )
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                                .foregroundStyle(.white)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    .padding(.top, 4)
                }
            } compactLeading: {
                Text(
                    TiloLiveActivityCheatSheet.compactLeadingLabel(
                        sourceSymbol: context.attributes.sourceSymbol,
                        targetSymbol: context.attributes.targetSymbol,
                        targetCode: context.attributes.targetCode
                    )
                )
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            } compactTrailing: {
                Text(TiloLiveActivityCheatSheet.formatCompactRate(context.state.rate))
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            } minimal: {
                Text(context.attributes.targetSymbol.isEmpty
                     ? context.attributes.sourceSymbol
                     : context.attributes.targetSymbol)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .widgetURL(URL(string: "tilo://convert"))
            .keylineTint(Color(red: 0.50, green: 0.24, blue: 0.88))
        }
    }
}

// MARK: - Lock Screen / StandBy banner

struct TiloLiveActivityLockScreenView: View {
    let context: ActivityViewContext<TiloLiveActivityAttributes>

    var body: some View {
        TiloLiveActivityBannerView(
            attributes: context.attributes,
            state: context.state
        )
        .activityBackgroundTint(Color(red: 20 / 255, green: 8 / 255, blue: 58 / 255))
        .activitySystemActionForegroundColor(.white)
    }
}

struct TiloLiveActivityBannerView: View {
    let attributes: TiloLiveActivityAttributes
    let state: TiloLiveActivityAttributes.ContentState

    @Environment(\.isLuminanceReduced) private var isLuminanceReduced

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            topRow
            cheatSheetRow
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
    }

    private var secondaryOpacity: Double {
        isLuminanceReduced ? 0.42 : 0.62
    }

    private var dividerOpacity: Double {
        isLuminanceReduced ? 0.06 : 0.10
    }

    private var topRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(TiloLiveActivityCheatSheet.bannerOverline(destinationLabel: attributes.destinationLabel))
                .font(.caption2.weight(.semibold))
                .tracking(1.1)
                .foregroundStyle(.white.opacity(secondaryOpacity))
                .lineLimit(1)
                .minimumScaleFactor(0.7)

            Spacer(minLength: 8)

            Text(
                TiloLiveActivityCheatSheet.formatRateLine(
                    sourceCode: attributes.sourceCode,
                    targetCode: attributes.targetCode,
                    rate: state.rate
                )
            )
            .font(.subheadline.weight(.semibold).monospacedDigit())
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.65)

            if state.isOffline {
                statusPill("Cached")
            }

            if state.cardFeePercent > 0 {
                statusPill(TiloLiveActivityCheatSheet.formatFeePill(state.cardFeePercent))
            }
        }
    }

    private func statusPill(_ title: String) -> some View {
        Text(title)
            .font(.caption2.weight(.semibold).monospacedDigit())
            .foregroundStyle(.white.opacity(isLuminanceReduced ? 0.58 : 0.78))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                Capsule()
                    .fill(Color.white.opacity(isLuminanceReduced ? 0.06 : 0.10))
            )
    }

    private var cheatSheetRow: some View {
        HStack(spacing: 0) {
            ForEach(Array(state.denominations.prefix(3).enumerated()), id: \.offset) { index, denomination in
                if index > 0 {
                    Rectangle()
                        .fill(Color.white.opacity(dividerOpacity))
                        .frame(width: 0.5)
                        .padding(.vertical, 2)
                }

                VStack(spacing: 2) {
                    Text(
                        TiloLiveActivityCheatSheet.formatLocalAmount(
                            denomination.localAmount,
                            currencyCode: attributes.targetCode,
                            symbol: attributes.targetSymbol
                        )
                    )
                    .font(.caption2.weight(.medium).monospacedDigit())
                    .foregroundStyle(.white.opacity(isLuminanceReduced ? 0.62 : 0.78))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                    Text(
                        TiloLiveActivityCheatSheet.formatHomeAmount(
                            denomination.homeAmount,
                            currencyCode: attributes.sourceCode,
                            symbol: attributes.sourceSymbol
                        )
                    )
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 6)
            }
        }
    }

    private var accessibilitySummary: String {
        let rate = TiloLiveActivityCheatSheet.formatRateLine(
            sourceCode: attributes.sourceCode,
            targetCode: attributes.targetCode,
            rate: state.rate
        )
        let pairs = state.denominations.prefix(3).map { denomination in
            TiloLiveActivityCheatSheet.cheatSheetPair(
                denomination: denomination,
                localCode: attributes.targetCode,
                localSymbol: attributes.targetSymbol,
                homeCode: attributes.sourceCode,
                homeSymbol: attributes.sourceSymbol
            )
        }.joined(separator: ", ")
        let cached = state.isOffline ? " Cached rates." : ""
        let fee = state.cardFeePercent > 0
            ? " Includes a \(TiloLiveActivityCheatSheet.formatFeePill(state.cardFeePercent))."
            : ""
        return "Tilo Landing Mode. \(rate). \(pairs).\(cached)\(fee)"
    }
}
