//
//  WalletPassPreviewView.swift
//  Tilo
//
//  In-app preview of the Tilo Quick Cheat-Sheet when Wallet signing is unavailable.
//

import SwiftUI

struct WalletPassPreviewView: View {
    let request: WalletPassRequest
    var onClose: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .title) private var passCorner: CGFloat = 18

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.18, green: 0.09, blue: 0.38),
                    Color(red: 0.08, green: 0.03, blue: 0.15)
                ],
                startPoint: .topTrailing,
                endPoint: .bottomLeading
            )
            .ignoresSafeArea()

            VStack(spacing: 20) {
                HStack {
                    Spacer()
                    Button {
                        close()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.body.weight(.semibold))
                            .foregroundColor(.white)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(TiloPressableButtonStyle())
                    .accessibilityLabel("Close Wallet preview")
                    .accessibilityHint("Double tap to return to pocket notes")
                }

                passCard

                VStack(alignment: .leading, spacing: 8) {
                    Text("Wallet preview")
                        .font(.headline)
                        .foregroundColor(.white)
                        .accessibilityAddTraits(.isHeader)

                    Text("Apple Wallet export activates once the Pass Type ID certificate is configured on Vercel.")
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.72))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Spacer(minLength: 0)

                Button {
                    close()
                } label: {
                    Text("Done")
                        .font(.body.weight(.semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 44)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(TiloPurpleCTA.gradient)
                        )
                }
                .buttonStyle(TiloPressableButtonStyle())
                .accessibilityLabel("Done")
                .accessibilityHint("Double tap to close the Wallet preview")
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 20)
        }
        .preferredColorScheme(.dark)
        .accessibilityAddTraits(.isModal)
        .transaction { transaction in
            if reduceMotion {
                transaction.animation = nil
            }
        }
    }

    private var passCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("TILO")
                    .font(.caption.weight(.bold))
                    .tracking(1.4)
                    .foregroundColor(.white.opacity(0.78))
                Spacer()
                Text("Quick Cheat-Sheet")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.white.opacity(0.78))
            }

            Text("\(request.fromCode) → \(request.toCode)")
                .font(.title.weight(.bold))
                .foregroundColor(.white)
                .monospacedDigit()
                .accessibilityAddTraits(.isHeader)

            if let rate = request.rate, rate > 0 {
                Text("1 \(request.fromCode) = \(formattedRate(rate)) \(request.toCode)")
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.82))
                    .monospacedDigit()
            } else {
                Text("Live rate unavailable")
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.72))
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Common notes")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.white.opacity(0.62))

                ForEach(request.denominations, id: \.self) { value in
                    HStack {
                        Text(BanknoteCatalog.formatDenomination(value, currencyCode: request.fromCode))
                            .font(.body.weight(.semibold))
                            .foregroundColor(.white)
                            .monospacedDigit()
                        Spacer()
                        if let rate = request.rate, rate > 0 {
                            Text(BanknoteCatalog.formatConverted(value * rate, currencyCode: request.toCode))
                                .font(.body)
                                .foregroundColor(.white.opacity(0.86))
                                .monospacedDigit()
                        }
                    }
                    .frame(minHeight: 28)
                }
            }

            Text(timestampCopy)
                .font(.caption)
                .foregroundColor(.white.opacity(0.62))
                .monospacedDigit()
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: passCorner, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.22, green: 0.10, blue: 0.42),
                            Color(red: 0.12, green: 0.05, blue: 0.24)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: passCorner, style: .continuous)
                .stroke(Color.white.opacity(0.16), lineWidth: 0.5)
        )
        .shadow(color: Color.black.opacity(0.28), radius: 16, x: 0, y: 8)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(passAccessibilityLabel)
    }

    private var timestampCopy: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return "Updated \(formatter.string(from: request.updatedAt))"
    }

    private var passAccessibilityLabel: String {
        var parts = [
            "Tilo Quick Cheat-Sheet",
            "\(request.fromName) to \(request.toName)"
        ]
        if let rate = request.rate, rate > 0 {
            parts.append("1 \(request.fromCode) equals \(formattedRate(rate)) \(request.toCode)")
        }
        parts.append(timestampCopy)
        return parts.joined(separator: ", ")
    }

    private func formattedRate(_ rate: Double) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 4
        formatter.maximumFractionDigits = 4
        return formatter.string(from: NSNumber(value: rate)) ?? String(format: "%.4f", rate)
    }

    private func close() {
        onClose()
        dismiss()
    }
}

#Preview {
    WalletPassPreviewView(
        request: WalletPassRequest(
            fromCode: "JPY",
            fromName: "Japanese Yen",
            toCode: "GBP",
            toName: "British Pound",
            rate: 0.0052,
            updatedAt: Date(),
            denominations: [1_000, 5_000, 10_000]
        ),
        onClose: {}
    )
}
