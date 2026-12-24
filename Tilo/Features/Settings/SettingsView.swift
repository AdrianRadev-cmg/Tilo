//
//  SettingsView.swift
//  Tilo
//
//  Tilo Pro status, early-adopter thanks, restore, and custom app icons.
//

import SwiftUI
import StoreKit

struct SettingsView: View {
    @State private var entitlements = ProEntitlementManager.shared
    @Environment(\.openURL) private var openURL
    @Environment(\.requestReview) private var requestReview
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .top) {
            background

            GeometryReader { geometry in
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 20) {
                        Text("Settings")
                            .font(.largeTitle.bold())
                            .foregroundColor(.white)
                            .accessibilityAddTraits(.isHeader)

                        proCard

                        if entitlements.isGrandfathered {
                            earlyAdopterCard
                        }

                        AppIconPickerView()
                    }
                    .padding(.horizontal, max(16, geometry.size.width * 0.04))
                    .padding(.top, max(36, geometry.size.height * 0.02 + 16))
                    .padding(.bottom, 40)
                }
            }
        }
        .transaction { transaction in
            if reduceMotion {
                transaction.animation = nil
            }
        }
    }

    private var background: some View {
        Color("grey800")
            .ignoresSafeArea()
    }

    private var proCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Tilo Pro")
                            .font(.headline)
                            .foregroundColor(.white)
                        Text(entitlements.isPro ? "Unlocked" : "Free")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.white.opacity(0.7))
                    }
                } else {
                    HStack {
                        Text("Tilo Pro")
                            .font(.headline)
                            .foregroundColor(.white)
                        Spacer()
                        Text(entitlements.isPro ? "Unlocked" : "Free")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.white.opacity(0.7))
                    }
                }
            }

            Text(entitlements.isPro
                 ? "Widgets, rate history, multi-currency view and custom icons are yours."
                 : "Single-pair conversion stays free. Unlock widgets, charts, Compare and custom icons.")
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.65))
                .fixedSize(horizontal: false, vertical: true)

            if !entitlements.isPro {
                Button {
                    let generator = UIImpactFeedbackGenerator(style: .medium)
                    generator.impactOccurred()
                    PaywallPresenter.shared.present(source: "settings")
                } label: {
                    Text("Unlock Tilo Pro — \(entitlements.displayPrice)")
                        .font(.body.weight(.semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 44)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(TiloPurpleCTA.gradient)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Unlock Tilo Pro — \(entitlements.displayPrice)")
            }

            Button {
                let generator = UIImpactFeedbackGenerator(style: .light)
                generator.impactOccurred()
                Task { await entitlements.restorePurchases() }
            } label: {
                HStack {
                    Text("Restore purchase")
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(.white.opacity(0.8))
                    Spacer()
                    if entitlements.isRestoring {
                        ProgressView()
                            .tint(.white)
                    }
                }
                .frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            .disabled(entitlements.isRestoring)
            .accessibilityLabel("Restore purchase")

            if let message = entitlements.lastErrorMessage {
                Text(message)
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.55))
            }
        }
        .padding(18)
        .background(glassCardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var earlyAdopterCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Early adopter · Thank you for being here early. Tilo Pro is yours, free.")
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.82))
                .fixedSize(horizontal: false, vertical: true)

            Button {
                let generator = UIImpactFeedbackGenerator(style: .light)
                generator.impactOccurred()
                if let url = URL(string: "https://apps.apple.com/app/id6757310918?action=write-review") {
                    openURL(url)
                } else {
                    requestReview()
                }
            } label: {
                Text("Leave a review")
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(.white.opacity(0.86))
                    .frame(minHeight: 44, alignment: .leading)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Leave a review")
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(glassCardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var glassCardBackground: some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .glassEffect(in: .rect(cornerRadius: 16))
            .shadow(color: Color.black.opacity(0.2), radius: 8, x: 0, y: 4)
    }
}

#Preview {
    SettingsView()
        .preferredColorScheme(.dark)
}
