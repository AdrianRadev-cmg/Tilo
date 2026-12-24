//
//  CurrencyStampDetailSheet.swift
//  Tilo
//
//  Medium stamp detail: hero seal, hairline facts, and Convert CTA.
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
            VStack(spacing: 20) {
                CurrencyStampView(
                    currencyCode: stamp.currencyCode,
                    symbol: stamp.symbol,
                    regionCode: stamp.regionCode,
                    width: 136 * 1.25,
                    appliesTilt: false
                )
                .padding(.top, 12)

                VStack(spacing: 4) {
                    Text(stamp.currencyName)
                        .font(.title3.weight(.semibold))
                        .foregroundColor(.white)
                    Text("\(stamp.currencyCode) · \(stamp.regionCode)")
                        .font(.subheadline.monospacedDigit())
                        .foregroundColor(.white.opacity(0.6))
                }

                VStack(spacing: 0) {
                    detailRow(title: "First stamped", value: CurrencyPassportFormat.longDate(stamp.firstStampedAt))
                    hairline
                    detailRow(
                        title: "Rate when stamped",
                        value: "1 \(stamp.quoteCurrencyCode) = \(CurrencyPassportFormat.detailRate(stamp.rateWhenStamped)) \(stamp.currencyCode)"
                    )
                    hairline
                    currentRateRow
                    hairline
                    detailRow(title: "Times converted", value: "\(stamp.conversionCount)")
                }
                .padding(.horizontal, 4)

                Button {
                    onConvert(stamp.currencyCode)
                    close()
                } label: {
                    Text("Convert \(stamp.currencyCode) now")
                        .font(.body.weight(.semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 44)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(TiloPurpleCTA.gradient)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Convert \(stamp.currencyCode) now")
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color("grey800").ignoresSafeArea())
        .preferredColorScheme(.dark)
        .task {
            await refreshCurrentRate()
        }
    }

    private var currentRateRow: some View {
        HStack(alignment: .center, spacing: 12) {
            Text("Current rate")
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.62))
            Spacer()
            if isLoadingRate && currentRate == nil {
                ProgressView()
                    .tint(.white)
            } else if let currentRate {
                Text("1 \(stamp.quoteCurrencyCode) = \(CurrencyPassportFormat.detailRate(currentRate)) \(stamp.currencyCode)")
                    .font(.subheadline.monospacedDigit())
                    .foregroundColor(.white)
                    .multilineTextAlignment(.trailing)
                if let percent = CurrencyPassportFormat.deltaPercent(stamp.rateWhenStamped, current: currentRate) {
                    Text(CurrencyPassportFormat.deltaCopy(percent))
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(deltaFill(percent))
                        )
                        .accessibilityLabel(deltaAccessibility(percent))
                }
            } else {
                Text("Unavailable")
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.5))
            }
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }

    private func detailRow(title: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.62))
            Spacer()
            Text(value)
                .font(.subheadline.monospacedDigit())
                .foregroundColor(.white)
                .multilineTextAlignment(.trailing)
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }

    private var hairline: some View {
        Rectangle()
            .fill(Color.white.opacity(0.10))
            .frame(height: 0.5)
    }

    private func deltaFill(_ percent: Double) -> Color {
        if percent > 0.05 {
            return Color(red: 0.28, green: 0.62, blue: 0.46).opacity(0.85)
        }
        if percent < -0.05 {
            return Color(red: 0.72, green: 0.32, blue: 0.32).opacity(0.85)
        }
        return Color.white.opacity(0.12)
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
