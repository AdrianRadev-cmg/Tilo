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
    }

    private var background: some View {
        LinearGradient(
            gradient: Gradient(stops: [
                Gradient.Stop(color: Color(red: 0.18, green: 0.09, blue: 0.38), location: 0.00),
                Gradient.Stop(color: Color(red: 0.21, green: 0.10, blue: 0.42), location: 0.06),
                Gradient.Stop(color: Color(red: 0.24, green: 0.11, blue: 0.48), location: 0.09),
                Gradient.Stop(color: Color(red: 0.13, green: 0.05, blue: 0.26), location: 0.38),
                Gradient.Stop(color: Color(red: 0.08, green: 0.03, blue: 0.15), location: 1.00)
            ]),
            startPoint: .topTrailing,
            endPoint: .bottomLeading
        )
        .overlay(Color.black.opacity(0.30))
        .ignoresSafeArea()
    }

    private var proCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Tilo Pro")
                    .font(.headline)
                    .foregroundColor(.white)
                Spacer()
                Text(entitlements.isPro ? "Unlocked" : "Free")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(entitlements.isPro ? Color("primary100") : .white.opacity(0.6))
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
                        .padding(.vertical, 14)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(Color("primary500").opacity(0.9))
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
        .overlay(glassCardHighlight)
        .clipShape(RoundedRectangle(cornerRadius: 20))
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
                    .foregroundColor(Color("primary100"))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Leave a review")
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(glassCardBackground)
        .overlay(glassCardHighlight)
        .clipShape(RoundedRectangle(cornerRadius: 20))
    }

    private var glassCardBackground: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20)
                .glassEffect(in: .rect(cornerRadius: 20))
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(red: 20/255, green: 8/255, blue: 58/255).opacity(0.75))
        }
        .shadow(color: Color.black.opacity(0.2), radius: 8, x: 0, y: 4)
    }

    private var glassCardHighlight: some View {
        RoundedRectangle(cornerRadius: 20)
            .fill(
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.08),
                        Color.white.opacity(0.02),
                        Color.clear
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .allowsHitTesting(false)
    }
}

#Preview {
    SettingsView()
        .preferredColorScheme(.dark)
}
