//
//  SettingsView.swift
//  Tilo
//
//  Tilo Pro status, early-adopter thanks, restore, Currency Passport, and custom app icons.
//

import SwiftUI
import StoreKit

struct SettingsView: View {
    var onOpenConvert: () -> Void = {}
    var onConvertCurrency: (String) -> Void = { _ in }

    @State private var entitlements = ProEntitlementManager.shared
    @State private var passport = CurrencyPassportStore.shared
    @State private var showPassport = false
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

                        CurrencyPassportEntryCard(
                            stampedCount: passport.currencyCount,
                            unseenCount: passport.unseenStampCount
                        ) {
                            showPassport = true
                        }

                        AppIconPickerView()
                    }
                    .padding(.horizontal, max(16, geometry.size.width * 0.04))
                    .padding(.top, max(36, geometry.size.height * 0.02 + 16))
                    .padding(.bottom, 40)
                }
            }
        }
        .sheet(isPresented: $showPassport) {
            CurrencyPassportView(
                onOpenConvert: {
                    showPassport = false
                    onOpenConvert()
                },
                onConvertCurrency: { code in
                    showPassport = false
                    onConvertCurrency(code)
                },
                onClose: { showPassport = false }
            )
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .accessibilityAddTraits(.isModal)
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
    }

    fileprivate var glassCardBackground: some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .glassEffect(in: .rect(cornerRadius: 16))
            .shadow(color: Color.black.opacity(0.2), radius: 8, x: 0, y: 4)
    }
}

/// Wise-style dark dashed-border entry banner into the Currency Passport. Free for every user.
struct CurrencyPassportEntryCard: View {
    let stampedCount: Int
    var unseenCount: Int = 0
    var onOpen: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var iconSize: CGFloat = 48

    private var clampedIconSize: CGFloat {
        min(iconSize, 60)
    }

    private var subtitle: String {
        CurrencyPassportFormat.entryBannerSubtitle(count: stampedCount)
    }

    var body: some View {
        Button(action: onOpen) {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            passportIcon
                            Spacer()
                            trailingAccessories
                        }
                        copyStack
                    }
                } else {
                    HStack(alignment: .center, spacing: 14) {
                        passportIcon
                        copyStack
                        Spacer(minLength: 8)
                        trailingAccessories
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, minHeight: 76, alignment: .leading)
            .background(bannerSurface)
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(PassportEntryBannerButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(accessibilityBannerLabel)
        .accessibilityHint("Double tap to open your Currency Passport")
    }

    private var passportIcon: some View {
        Image("PassportBooklet3D")
            .resizable()
            .scaledToFit()
            .frame(width: clampedIconSize, height: clampedIconSize)
            .shadow(color: Color.black.opacity(0.35), radius: 6, x: 0, y: 3)
            .accessibilityHidden(true)
    }

    private var copyStack: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Currency Passport")
                .font(.headline)
                .foregroundStyle(PassportTheme.primaryText)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)

            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(Color.white.opacity(0.60))
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var trailingAccessories: some View {
        HStack(spacing: 8) {
            if unseenCount > 0 {
                Text("\(unseenCount) new")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color(passportHex: "E8C872"))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        Capsule()
                            .fill(Color(passportHex: "E8C872").opacity(0.14))
                    )
                    .overlay(
                        Capsule()
                            .stroke(Color(passportHex: "E8C872").opacity(0.35), lineWidth: 0.5)
                    )
            }
            chevron
        }
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.footnote.weight(.semibold))
            .foregroundStyle(Color.white.opacity(0.45))
            .accessibilityHidden(true)
    }

    private var accessibilityBannerLabel: String {
        if unseenCount > 0 {
            return "Currency Passport, \(subtitle), \(unseenCount) new"
        }
        return "Currency Passport, \(subtitle)"
    }

    private var bannerSurface: some View {
        RoundedRectangle(cornerRadius: 20, style: .continuous)
            .fill(PassportTheme.entrySurface.opacity(0.88))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(
                        Color.white.opacity(0.18),
                        style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: [6, 4])
                    )
            )
    }
}

private struct PassportEntryBannerButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.985 : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(
                reduceMotion ? nil : .spring(duration: 0.2, bounce: 0),
                value: configuration.isPressed
            )
    }
}

#Preview {
    SettingsView()
        .preferredColorScheme(.dark)
}
