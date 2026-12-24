//
//  PassportShareCardView.swift
//  Tilo
//
//  Museum-grade share card. Never uses glassEffect — ImageRenderer
//  snapshots Liquid Glass as blank or black.
//

import SwiftUI

enum PassportShareAspect: String, CaseIterable, Identifiable {
    case story
    case square

    var id: String { rawValue }

    var title: String {
        switch self {
        case .story: return "Story 9:16"
        case .square: return "Square 1:1"
        }
    }

    var size: CGSize {
        switch self {
        case .story: return CGSize(width: 360, height: 640)
        case .square: return CGSize(width: 360, height: 360)
        }
    }

    var columns: Int { 2 }

    var maxStamps: Int {
        switch self {
        case .story: return 6
        case .square: return 4
        }
    }
}

struct PassportShareCardView: View {
    let stamps: [CurrencyStamp]
    let yearLabel: String
    let aspect: PassportShareAspect
    let currencyCount: Int
    let regionCount: Int
    let conversionCount: Int

    private var visibleStamps: [CurrencyStamp] {
        Array(stamps.prefix(aspect.maxStamps))
    }

    private var overflowCount: Int {
        max(0, stamps.count - aspect.maxStamps)
    }

    var body: some View {
        ZStack {
            PassportTheme.shareCanvas

            RadialGradient(
                colors: [
                    PassportTheme.shareVignette.opacity(0.65),
                    Color.clear
                ],
                center: .top,
                startRadius: 8,
                endRadius: aspect == .story ? 280 : 200
            )

            PassportGuillocheWatermark(color: PassportTheme.gold.opacity(0.05))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .allowsHitTesting(false)
                .accessibilityHidden(true)

            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            PassportTheme.gold.opacity(0.28),
                            Color.white.opacity(0.08)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.75
                )
                .padding(14)

            VStack(spacing: 0) {
                header
                    .padding(.top, aspect == .story ? 32 : 20)

                statsRow
                    .padding(.top, aspect == .story ? 16 : 10)

                Spacer(minLength: aspect == .story ? 10 : 6)

                stampGrid

                if overflowCount > 0 {
                    Text("+\(overflowCount) more currencies")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(PassportTheme.gold)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .overlay(
                            Capsule()
                                .stroke(PassportTheme.gold.opacity(0.45), lineWidth: 0.75)
                        )
                        .padding(.top, aspect == .story ? 10 : 6)
                }

                Spacer(minLength: aspect == .story ? 10 : 6)

                footer
                    .padding(.bottom, aspect == .story ? 28 : 18)
            }
            .padding(.horizontal, 24)
        }
        .frame(width: aspect.size.width, height: aspect.size.height)
        .environment(\.colorScheme, .dark)
        .environment(\.locale, Locale(identifier: "en_GB"))
    }

    private var header: some View {
        HStack {
            Text("TILO PASSPORT")
                .font(.system(size: 11, weight: .bold))
                .tracking(2.4)
                .foregroundColor(PassportTheme.gold)
            Spacer()
            Text(yearLabel)
                .font(.system(size: 11, weight: .semibold).monospacedDigit())
                .foregroundColor(PassportTheme.gold.opacity(0.75))
        }
    }

    private var statsRow: some View {
        HStack(spacing: 0) {
            shareStat(value: currencyCount, label: currencyCount == 1 ? "Currency" : "Currencies", color: PassportTheme.emerald)
            shareHairline
            shareStat(value: regionCount, label: regionCount == 1 ? "Region" : "Regions", color: PassportTheme.cobalt)
            shareHairline
            shareStat(value: conversionCount, label: conversionCount == 1 ? "Conversion" : "Conversions", color: PassportTheme.coral)
        }
    }

    private func shareStat(value: Int, label: String, color: Color) -> some View {
        VStack(spacing: 3) {
            Text("\(value)")
                .font(.system(size: aspect == .story ? 22 : 18, weight: .bold).monospacedDigit())
                .foregroundColor(color)
            Text(label)
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(PassportTheme.secondaryText)
        }
        .frame(maxWidth: .infinity)
    }

    private var shareHairline: some View {
        Rectangle()
            .fill(PassportTheme.gold.opacity(0.28))
            .frame(width: 0.5, height: 28)
    }

    private var stampGrid: some View {
        let stampWidth: CGFloat = aspect == .story ? 92 : 68
        let rows = stride(from: 0, to: visibleStamps.count, by: aspect.columns).map { start in
            Array(visibleStamps[start..<min(start + aspect.columns, visibleStamps.count)])
        }

        return VStack(spacing: aspect == .story ? 10 : 8) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 10) {
                    ForEach(row) { stamp in
                        sharePlaque(stamp: stamp, stampWidth: stampWidth)
                    }
                    if row.count < aspect.columns {
                        ForEach(0..<(aspect.columns - row.count), id: \.self) { _ in
                            Color.clear
                                .frame(maxWidth: .infinity)
                        }
                    }
                }
            }
        }
    }

    private func sharePlaque(stamp: CurrencyStamp, stampWidth: CGFloat) -> some View {
        CurrencyStampView(
            currencyCode: stamp.currencyCode,
            symbol: stamp.symbol,
            regionCode: stamp.regionCode,
            stampedAt: stamp.firstStampedAt,
            width: stampWidth,
            presentation: .share,
            appliesTilt: true
        )
        .padding(.vertical, aspect == .story ? 10 : 6)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(PassportTheme.sharePlaque)
                .overlay(
                    RadialGradient(
                        colors: [stamp.palette.wash.opacity(0.18), Color.clear],
                        center: .topLeading,
                        startRadius: 2,
                        endRadius: 80
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(stamp.palette.ink.opacity(0.24), lineWidth: 0.5)
                )
        )
    }

    private var footer: some View {
        HStack(spacing: 6) {
            TiloMicroMark(color: PassportTheme.secondaryText.opacity(0.70))
                .frame(width: 12, height: 12)
            Text("tilotravel.app")
                .font(.system(size: 11))
                .foregroundColor(PassportTheme.secondaryText.opacity(0.70))
        }
    }
}
