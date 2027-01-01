//
//  RatePulseBadgeView.swift
//  Tilo
//
//  One calm buying-power line above the historical chart plot.
//

import SwiftUI

struct RatePulseBadgeView: View {
    let snapshot: RatePulseSnapshot

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: snapshot.state.symbolName)
                .font(.caption2.weight(.semibold))
                .foregroundColor(accent)
                .accessibilityHidden(true)

            Text(snapshot.headline)
                .font(.caption.weight(.medium).monospacedDigit())
                .foregroundColor(accent)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .contentTransition(reduceMotion ? .identity : .numericText())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(snapshot.accessibilityLabel)
        .animation(.easeOut(duration: 0.2), value: snapshot.headline)
    }

    private var accent: Color {
        snapshot.state.accentColor
    }
}

extension RatePulseState {
    var accentColor: Color {
        switch self {
        case .nearHigh:
            return Color(red: 124 / 255, green: 199 / 255, blue: 164 / 255) // #7CC7A4
        case .aboveAverage:
            return Color(red: 127 / 255, green: 180 / 255, blue: 232 / 255) // #7FB4E8
        case .steady:
            return Color(red: 191 / 255, green: 168 / 255, blue: 245 / 255) // #BFA8F5
        case .belowAverage, .nearLow:
            return Color(red: 227 / 255, green: 184 / 255, blue: 111 / 255) // #E3B86F
        }
    }

    var symbolName: String {
        switch self {
        case .nearHigh, .aboveAverage:
            return "arrow.up.right"
        case .steady:
            return "minus"
        case .belowAverage, .nearLow:
            return "arrow.down.right"
        }
    }
}

#Preview {
    let snapshot = RatePulseAnalyzer.analyse(
        fromCode: "GBP",
        toCode: "JPY",
        range: .oneMonth,
        points: [
            HistoricalRate(date: Date().addingTimeInterval(-86_400 * 5), rate: 188.2),
            HistoricalRate(date: Date().addingTimeInterval(-86_400 * 4), rate: 189.4),
            HistoricalRate(date: Date().addingTimeInterval(-86_400 * 3), rate: 190.1),
            HistoricalRate(date: Date().addingTimeInterval(-86_400 * 2), rate: 191.8),
            HistoricalRate(date: Date().addingTimeInterval(-86_400), rate: 193.0),
            HistoricalRate(date: Date(), rate: 194.6)
        ]
    )

    return Group {
        if let snapshot {
            RatePulseBadgeView(snapshot: snapshot)
        }
    }
    .padding()
    .background(Color(red: 20 / 255, green: 8 / 255, blue: 58 / 255))
    .preferredColorScheme(.dark)
}
