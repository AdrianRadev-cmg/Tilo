//
//  TiloProPaywallView.swift
//  Tilo
//
//  Minimal Liquid Glass paywall for the Tilo Pro lifetime unlock.
//

import SwiftUI
import StoreKit

struct TiloProPaywallView: View {
    var source: String = "unknown"

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var entitlements = ProEntitlementManager.shared
    @State private var didTrackShow = false
    @State private var didCompletePurchase = false

    private let features: [(icon: String, title: String, detail: String)] = [
        ("rectangle.on.rectangle", "Home Screen widgets", "ready-made conversion tables"),
        ("chart.line.uptrend.xyaxis", "Rate history charts", "see how a currency has moved"),
        ("square.stack.3d.up", "Multi-currency view", "compare several currencies at once"),
        ("app.badge", "Custom app icons", "tailored for your Home Screen")
    ]

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 28) {
                    header
                    featureList
                }
                .padding(.horizontal, 24)
                .padding(.top, 28)
                .padding(.bottom, 16)
            }

            actions
                .padding(.horizontal, 24)
                .padding(.bottom, 20)
        }
        .background(paywallBackground)
        .accessibilityAddTraits(.isModal)
        .onAppear {
            guard !didTrackShow else { return }
            didTrackShow = true
            Analytics.shared.trackPaywallShown(source: source, isPro: entitlements.isPro)
        }
        .onDisappear {
            if !didCompletePurchase {
                Analytics.shared.trackPaywallDismissed(source: source, isPro: entitlements.isPro)
            }
        }
        .task {
            if entitlements.product == nil {
                await entitlements.loadProduct()
            }
        }
        .transaction { transaction in
            if reduceMotion {
                transaction.animation = nil
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Tilo Pro")
                .font(.largeTitle.weight(.bold))
                .foregroundColor(.white)
                .accessibilityAddTraits(.isHeader)

            Text("Pay once. No subscription, no ads.")
                .font(.body)
                .foregroundColor(.white.opacity(0.7))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var featureList: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(features, id: \.title) { feature in
                featureRow(feature)
            }
        }
        .padding(18)
        .background(glassCardBackground)
    }

    @ViewBuilder
    private func featureRow(_ feature: (icon: String, title: String, detail: String)) -> some View {
        let icon = Image(systemName: feature.icon)
            .font(.body.weight(.semibold))
            .foregroundColor(.white)
            .frame(width: 36, height: 36)
            .background(Circle().fill(Color.white.opacity(0.10)))
            .overlay(
                Circle()
                    .stroke(Color.white.opacity(0.14), lineWidth: 0.5)
            )
            .accessibilityHidden(true)

        let copy = VStack(alignment: .leading, spacing: 2) {
            Text(feature.title)
                .font(.body.weight(.semibold))
                .foregroundColor(.white)
                .fixedSize(horizontal: false, vertical: true)

            Text(feature.detail)
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.62))
                .fixedSize(horizontal: false, vertical: true)
        }

        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) {
                    icon
                    copy
                }
            } else {
                HStack(alignment: .top, spacing: 14) {
                    icon
                    copy
                    Spacer(minLength: 0)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(feature.title), \(feature.detail)")
    }

    private var actions: some View {
        VStack(spacing: 14) {
            if entitlements.isPro {
                Text("Tilo Pro is unlocked")
                    .font(.body.weight(.semibold))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)

                Button {
                    let generator = UIImpactFeedbackGenerator(style: .light)
                    generator.impactOccurred()
                    close()
                } label: {
                    Text("Done")
                        .font(.body.weight(.semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 44)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 14)
                                .fill(TiloPurpleCTA.gradient)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(Color.white.opacity(0.16), lineWidth: 0.5)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Done")
            } else {
                Button {
                    let generator = UIImpactFeedbackGenerator(style: .medium)
                    generator.impactOccurred()
                    Task { await purchase() }
                } label: {
                    ZStack {
                        Text("Unlock Tilo Pro — \(entitlements.displayPrice)")
                            .font(.body.weight(.semibold))
                            .foregroundColor(.white)
                            .multilineTextAlignment(.center)
                            .opacity(entitlements.isPurchasing ? 0 : 1)

                        if entitlements.isPurchasing {
                            ProgressView()
                                .tint(.white)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 44)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 14)
                            .fill(TiloPurpleCTA.gradient)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(Color.white.opacity(0.16), lineWidth: 0.5)
                    )
                }
                .buttonStyle(.plain)
                .disabled(entitlements.isPurchasing || entitlements.isRestoring)
                .accessibilityLabel("Unlock Tilo Pro — \(entitlements.displayPrice)")
                .accessibilityHint("Double tap to buy Tilo Pro with a one-time payment")

                secondaryActions

                if let message = entitlements.lastErrorMessage {
                    Text(message)
                        .font(.caption)
                        .foregroundColor(Color.white.opacity(0.6))
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }

                Text("One-time payment. Works offline. No account required.")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.62))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    @ViewBuilder
    private var secondaryActions: some View {
        let restore = Button {
            let generator = UIImpactFeedbackGenerator(style: .light)
            generator.impactOccurred()
            Task { await self.restore() }
        } label: {
            Group {
                if entitlements.isRestoring {
                    ProgressView()
                        .tint(.white.opacity(0.8))
                } else {
                    Text("Restore purchase")
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(.white.opacity(0.78))
                }
            }
            .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.plain)
        .disabled(entitlements.isPurchasing || entitlements.isRestoring)
        .accessibilityLabel("Restore purchase")

        let notNow = Button {
            let generator = UIImpactFeedbackGenerator(style: .light)
            generator.impactOccurred()
            close()
        } label: {
            Text("Not now")
                .font(.subheadline.weight(.medium))
                .foregroundColor(.white.opacity(0.78))
                .frame(minWidth: 44, minHeight: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Not now")

        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: 4) {
                restore
                notNow
            }
        } else {
            HStack(spacing: 6) {
                restore
                Text("·")
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.35))
                    .accessibilityHidden(true)
                notNow
            }
        }
    }

    private var paywallBackground: some View {
        ZStack {
            Color(red: 10/255, green: 6/255, blue: 24/255)
            LinearGradient(
                colors: [
                    Color(red: 0.18, green: 0.09, blue: 0.38).opacity(0.9),
                    Color(red: 0.08, green: 0.03, blue: 0.15)
                ],
                startPoint: .topTrailing,
                endPoint: .bottomLeading
            )
        }
        .ignoresSafeArea()
    }

    private var glassCardBackground: some View {
        RoundedRectangle(cornerRadius: 20)
            .glassEffect(in: .rect(cornerRadius: 20))
            .shadow(color: Color.black.opacity(0.2), radius: 8, x: 0, y: 4)
    }

    private func purchase() async {
        let success = await entitlements.purchase()
        if success {
            didCompletePurchase = true
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.success)
            close()
        }
    }

    private func restore() async {
        let success = await entitlements.restorePurchases()
        if success {
            didCompletePurchase = true
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.success)
            close()
        }
    }

    private func close() {
        PaywallPresenter.shared.dismiss()
        dismiss()
    }
}

#Preview {
    TiloProPaywallView(source: "preview")
        .preferredColorScheme(.dark)
}
