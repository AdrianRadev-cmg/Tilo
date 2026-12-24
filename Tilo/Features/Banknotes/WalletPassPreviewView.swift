//
//  WalletPassPreviewView.swift
//  Tilo
//
//  In-app preview of the Tilo Quick Cheat-Sheet when Wallet signing is unavailable.
//

import SwiftUI

struct WalletPassPreviewView: View {
    let request: WalletPassRequest
    let state: WalletPassPreviewState
    var onRetry: (() -> Void)?

    @Environment(\.dismiss) private var dismiss
    private let passCorner: CGFloat = 18

    var body: some View {
        ZStack {
            Color("grey800")
                .ignoresSafeArea()

            VStack(spacing: 16) {
                HStack {
                    Spacer()
                    Button {
                        dismiss()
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

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 20) {
                        passCard
                        statusCopy
                    }
                    .padding(.bottom, 8)
                }

                actionButtons
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 20)
        }
        .preferredColorScheme(.dark)
        .accessibilityAddTraits(.isModal)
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
                Text("1 \(request.fromCode) = \(BanknoteCatalog.formatRate(rate)) \(request.toCode)")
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
                    .accessibilityElement(children: .combine)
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
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Tilo Quick Cheat-Sheet")
    }

    private var statusCopy: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Quick Cheat-Sheet")
                .font(.headline)
                .foregroundColor(.white)
                .accessibilityAddTraits(.isHeader)

            Text(statusMessage)
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var actionButtons: some View {
        if state == .failed {
            VStack(spacing: 10) {
                Button {
                    onRetry?()
                    dismiss()
                } label: {
                    Text("Try again")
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
                .accessibilityLabel("Try again")
                .accessibilityHint("Double tap to retry saving the cheat-sheet to Apple Wallet")

                Button {
                    dismiss()
                } label: {
                    Text("Done")
                        .font(.body.weight(.semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 44)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color.white.opacity(0.10))
                        )
                }
                .buttonStyle(TiloPressableButtonStyle())
                .accessibilityLabel("Done")
                .accessibilityHint("Double tap to close the Wallet preview")
            }
        } else {
            Button {
                dismiss()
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
    }

    private var statusMessage: String {
        switch state {
        case .comingSoon:
            return "Keep this handy for quick mental maths. Apple Wallet export is coming soon."
        case .failed:
            return "Couldn't reach Apple Wallet right now. Check your connection and try again."
        }
    }

    private var timestampCopy: String {
        "Updated \(BanknoteCatalog.formatTimestamp(request.updatedAt))"
    }
}

#Preview("Coming soon") {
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
        state: .comingSoon
    )
}

#Preview("Failed") {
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
        state: .failed,
        onRetry: {}
    )
}
