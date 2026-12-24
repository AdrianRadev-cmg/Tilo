//
//  CurrencyStampDetailSheet.swift
//  Tilo
//
//  Wise-grade stamp detail: hero stage, live rate card, and glass Convert CTA.
//

import SwiftUI

struct CurrencyStampDetailSheet: View {
    let stamp: CurrencyStamp
    var onConvert: (String) -> Void
    var onClose: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var currentRate: Double?
    @State private var isLoadingRate = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 18) {
                heroStage

                VStack(spacing: 6) {
                    Text(stamp.currencyName)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(PassportTheme.primaryText)
                    Text("\(stamp.currencyCode) · \(stamp.countryName) · Stamped \(CurrencyPassportFormat.longDate(stamp.firstStampedAt))")
                        .font(.system(size: 13))
                        .foregroundColor(PassportTheme.secondaryText)
                        .multilineTextAlignment(.center)
                }

                rateCard

                PassportGlassPrimaryButton(
                    title: "Convert to \(stamp.currencyCode)",
                    systemImage: "arrow.left.arrow.right",
                    tintColor: stamp.palette.ink
                ) {
                    onConvert(stamp.currencyCode)
                    close()
                }
                .accessibilityLabel("Convert to \(stamp.currencyCode)")
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(PassportTheme.detailCanvas.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .environment(\.locale, Locale(identifier: "en_GB"))
        .task {
            await refreshCurrentRate()
        }
    }

    private var heroStage: some View {
        CurrencyStampView(
            currencyCode: stamp.currencyCode,
            symbol: stamp.symbol,
            regionCode: stamp.regionCode,
            stampedAt: stamp.firstStampedAt,
            width: 184,
            appliesTilt: false
        )
        .frame(maxWidth: .infinity)
        .padding(.vertical, 22)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(PassportTheme.card)
                .overlay(
                    RadialGradient(
                        colors: [stamp.palette.wash.opacity(0.32), Color.clear],
                        center: .center,
                        startRadius: 8,
                        endRadius: 160
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .strokeBorder(stamp.palette.ink.opacity(0.28), lineWidth: 0.5)
                )
        )
    }

    private var rateCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Rate when stamped")
                    .font(.system(size: 13))
                    .foregroundColor(PassportTheme.secondaryText)
                Text("1 \(stamp.quoteCurrencyCode) = \(CurrencyPassportFormat.wiseRate(stamp.rateWhenStamped)) \(stamp.currencyCode)")
                    .font(.system(size: 17, weight: .semibold).monospacedDigit())
                    .foregroundColor(PassportTheme.primaryText)
            }
            .padding(.vertical, 12)

            hairline

            liveRateRow
                .padding(.vertical, 12)

            hairline

            HStack {
                Text("Conversions: \(stamp.conversionCount)")
                    .font(.system(size: 13))
                    .foregroundColor(PassportTheme.secondaryText)
                Spacer()
                Text("Last converted: \(CurrencyPassportFormat.relativeDay(stamp.lastConvertedAt))")
                    .font(.system(size: 13))
                    .foregroundColor(PassportTheme.primaryText)
            }
            .padding(.vertical, 12)
        }
        .padding(.horizontal, 16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(PassportTheme.card)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.5)
                )
        )
    }

    private var liveRateRow: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Live rate")
                    .font(.system(size: 13))
                    .foregroundColor(PassportTheme.secondaryText)
                if isLoadingRate && currentRate == nil {
                    ProgressView()
                        .tint(PassportTheme.primaryText)
                } else if let currentRate {
                    Text("1 \(stamp.quoteCurrencyCode) = \(CurrencyPassportFormat.wiseRate(currentRate)) \(stamp.currencyCode)")
                        .font(.system(size: 17, weight: .semibold).monospacedDigit())
                        .foregroundColor(PassportTheme.primaryText)
                } else {
                    Text("Unavailable")
                        .font(.system(size: 15))
                        .foregroundColor(PassportTheme.secondaryText)
                }
            }

            Spacer()

            if let currentRate,
               let percent = CurrencyPassportFormat.deltaPercent(stamp.rateWhenStamped, current: currentRate) {
                deltaPill(percent)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func deltaPill(_ percent: Double) -> some View {
        let positive = percent > 0.05
        let negative = percent < -0.05
        let accent = positive ? PassportTheme.emerald : (negative ? PassportTheme.coral : PassportTheme.secondaryText)
        let symbol = positive ? "arrow.up.right" : (negative ? "arrow.down.right" : "arrow.right")

        return HStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
            Text(CurrencyPassportFormat.deltaCopy(percent))
                .font(.caption.weight(.semibold).monospacedDigit())
        }
        .foregroundColor(accent)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            Capsule()
                .fill(accent.opacity(0.14))
        )
        .accessibilityLabel(deltaAccessibility(percent))
    }

    private var hairline: some View {
        Rectangle()
            .fill(Color.white.opacity(0.07))
            .frame(height: 0.5)
    }

    private func deltaAccessibility(_ percent: Double) -> String {
        if percent > 0.05 {
            return "Rate up \(CurrencyPassportFormat.deltaCopy(percent))"
        }
        if percent < -0.05 {
            return "Rate down \(CurrencyPassportFormat.deltaCopy(percent))"
        }
        return "Rate unchanged"
    }

    private func refreshCurrentRate() async {
        isLoadingRate = true
        currentRate = await ExchangeRateService.shared.getRate(
            from: stamp.quoteCurrencyCode,
            to: stamp.currencyCode
        )
        isLoadingRate = false
    }

    private func close() {
        onClose()
        dismiss()
    }
}
