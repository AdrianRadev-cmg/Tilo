//
//  TiloProPaywallView.swift
//  Tilo
//
//  Obsidian lifetime paywall for the Tilo Pro unlock.
//

import SwiftUI
import StoreKit

struct TiloProPaywallView: View {
    var source: String = "unknown"

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.openURL) private var openURL

    @State private var entitlements = ProEntitlementManager.shared
    @State private var didTrackShow = false
    @State private var didCompletePurchase = false
    @State private var selectedSlide = 0
    @State private var purchaseTapCount = 0
    @State private var heroVisible = false
    @State private var copyVisible = false
    @State private var ctaVisible = false

    private let privacyURL = URL(string: "https://tilotravel.app/privacy.html")!
    private let termsURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!

    var body: some View {
        GeometryReader { geometry in
            let compact = geometry.size.height < 700
            ZStack {
                PaywallPalette.obsidian.ignoresSafeArea()

                if compact || dynamicTypeSize.isAccessibilitySize {
                    ScrollView(showsIndicators: false) {
                        paywallColumn(compact: compact, scrolls: true)
                    }
                } else {
                    paywallColumn(compact: compact, scrolls: false)
                }
            }
        }
        .accessibilityAddTraits(.isModal)
        .onAppear {
            guard !didTrackShow else { return }
            didTrackShow = true
            Analytics.shared.trackPaywallShown(source: source, isPro: entitlements.isPro)
        }
        .task {
            await runEntrance()
        }
        .onDisappear {
            if !didCompletePurchase {
                Analytics.shared.trackPaywallDismissed(source: source, isPro: entitlements.isPro)
            }
        }
        .onChange(of: entitlements.isPro) { _, isPro in
            if isPro {
                selectedSlide = 0
            }
        }
        .task {
            if entitlements.product == nil {
                await entitlements.loadProduct()
            }
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: purchaseTapCount)
        .sensoryFeedback(.success, trigger: didCompletePurchase)
        .transaction { transaction in
            if reduceMotion {
                transaction.animation = nil
            }
        }
    }

    private func paywallColumn(compact: Bool, scrolls: Bool) -> some View {
        VStack(spacing: 0) {
            topBar
                .padding(.horizontal, 20)
                .padding(.top, 12)

            heroStage(compact: compact)
                .padding(.top, 8)
                .opacity(heroVisible ? 1 : 0)
                .scaleEffect(heroVisible || reduceMotion ? 1 : 0.97)
                .offset(y: heroVisible || reduceMotion ? 0 : 10)

            copyBlock
                .padding(.top, -8)
                .opacity(copyVisible ? 1 : 0)
                .offset(y: copyVisible || reduceMotion ? 0 : 8)

            pageDots
                .padding(.top, 16)

            if !scrolls {
                Spacer(minLength: 8)
            }

            Group {
                if entitlements.isPro {
                    unlockedBlock
                } else {
                    offerCard
                    if let message = entitlements.lastErrorMessage {
                        errorBanner(message)
                            .padding(.top, 10)
                    }
                    ctaDock
                        .padding(.top, 18)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .opacity(copyVisible ? 1 : 0)
            .offset(y: copyVisible || reduceMotion ? 0 : 8)

            footer
                .padding(.horizontal, 24)
                .padding(.top, 12)
                .padding(.bottom, 12)
                .opacity(ctaVisible ? 1 : 0)
        }
        .frame(maxWidth: .infinity, maxHeight: scrolls ? nil : .infinity, alignment: .top)
    }

    private var topBar: some View {
        HStack {
            Button {
                Task { await self.restore() }
            } label: {
                Group {
                    if entitlements.isRestoring {
                        ProgressView()
                            .tint(.white.opacity(0.8))
                    } else {
                        Text("Restore")
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(.white.opacity(0.65))
                    }
                }
                .frame(minWidth: 44, minHeight: 44, alignment: .leading)
            }
            .buttonStyle(.plain)
            .disabled(entitlements.isPurchasing || entitlements.isRestoring)
            .accessibilityLabel("Restore purchases")

            Spacer()

            Button {
                close()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white.opacity(0.85))
                    .frame(width: 34, height: 34)
                    .background {
                        Color.clear
                            .glassEffect(.regular.interactive(), in: .circle)
                    }
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close")
        }
    }

    private func heroStage(compact: Bool) -> some View {
        ZStack {
            PaywallHeroBackdrop()
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            TabView(selection: $selectedSlide) {
                PaywallObsidianBanknote(reduceMotion: reduceMotion)
                    .tag(0)

                PaywallPhoneShowcaseFrame {
                    PaywallConvertPreview()
                }
                .tag(1)

                PaywallPhoneShowcaseFrame {
                    PaywallChartPreview()
                }
                .tag(2)

                PaywallPhoneShowcaseFrame {
                    PaywallWidgetsPreview()
                }
                .tag(3)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .background(Color.clear)
        }
        .frame(height: compact ? 260 : 316)
    }

    private var copyBlock: some View {
        VStack(spacing: 6) {
            Text(slideHeadline)
                .font(.title.weight(.bold))
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .contentTransition(.opacity)

            Text(slideSubtitle)
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.60))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .contentTransition(.opacity)
        }
        .padding(.horizontal, 24)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: selectedSlide)
    }

    private var pageDots: some View {
        HStack(spacing: 8) {
            ForEach(0..<4, id: \.self) { index in
                Button {
                    withAnimation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0)) {
                        selectedSlide = index
                    }
                } label: {
                    Circle()
                        .fill(index == selectedSlide ? Color.white : Color.white.opacity(0.25))
                        .frame(width: 6, height: 6)
                }
                .buttonStyle(.plain)
                .accessibilityHidden(true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Feature preview \(selectedSlide + 1) of 4")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment:
                selectedSlide = min(3, selectedSlide + 1)
            case .decrement:
                selectedSlide = max(0, selectedSlide - 1)
            @unknown default:
                break
            }
        }
    }

    private var offerCard: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 6) {
                    offerCopy
                    priceLabel
                }
            } else {
                HStack(alignment: .center, spacing: 12) {
                    offerCopy
                    Spacer(minLength: 8)
                    priceLabel
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .background(offerBackground)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Lifetime unlock, \(entitlements.displayPrice). Pay once. Yours forever. No subscription.")
    }

    private var offerCopy: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("LIFETIME UNLOCK")
                .font(.caption2.weight(.semibold))
                .tracking(1.2)
                .foregroundColor(PaywallPalette.champagne)

            Text("Pay once. Yours forever. No subscription.")
                .font(.footnote)
                .foregroundColor(.white.opacity(0.62))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var priceLabel: some View {
        if entitlements.isLoadingProduct && entitlements.product == nil {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color.white.opacity(0.12))
                .frame(width: 56, height: 24)
                .accessibilityHidden(true)
        } else {
            Text(entitlements.displayPrice)
                .font(.title2.weight(.bold))
                .monospacedDigit()
                .foregroundColor(.white)
        }
    }

    private var offerBackground: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(PaywallPalette.offerFill.opacity(reduceTransparency ? 0.92 : 0.55))
            Color.clear
                .glassEffect(.regular, in: .rect(cornerRadius: 20))
        }
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.22), Color.white.opacity(0.05)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.5
                )
        )
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Image(systemName: "exclamationmark.circle")
                .font(.caption.weight(.semibold))
            Text(message)
                .font(.caption)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundColor(PaywallPalette.error)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private var ctaDock: some View {
        Button {
            purchaseTapCount += 1
            Task { await purchase() }
        } label: {
            ZStack {
                Text("Unlock Tilo Pro — \(entitlements.displayPrice)")
                    .font(.body.weight(.semibold))
                    .foregroundColor(PaywallPalette.ink)
                    .multilineTextAlignment(.center)
                    .opacity(entitlements.isPurchasing ? 0 : 1)

                if entitlements.isPurchasing {
                    ProgressView()
                        .tint(PaywallPalette.ink)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 56)
            .padding(.vertical, dynamicTypeSize.isAccessibilitySize ? 16 : 0)
            .background(Capsule().fill(Color.white))
            .overlay(
                Capsule()
                    .stroke(Color.white.opacity(0.6), lineWidth: 0.5)
            )
        }
        .background {
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [
                            PaywallPalette.amber,
                            PaywallPalette.rose,
                            PaywallPalette.indigo,
                            PaywallPalette.teal
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .opacity(reduceTransparency ? 0.18 : 0.34)
                .blur(radius: 22)
                .offset(y: 2)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .buttonStyle(
            PaywallWhiteCTAStyle(
                isEnabled: !(entitlements.isPurchasing || entitlements.isRestoring),
                reduceMotion: reduceMotion
            )
        )
        .disabled(entitlements.isPurchasing || entitlements.isRestoring)
        .accessibilityLabel("Unlock Tilo Pro, \(entitlements.displayPrice)")
        .accessibilityHint("Double tap to buy Tilo Pro with a one-time payment")
        .opacity(ctaVisible ? 1 : 0)
    }

    private var unlockedBlock: some View {
        VStack(spacing: 14) {
            Image(systemName: "checkmark.circle.fill")
                .font(.title2)
                .foregroundColor(PaywallPalette.champagne)
                .accessibilityHidden(true)

            Text("Tilo Pro is unlocked")
                .font(.headline)
                .foregroundColor(.white)

            Text("Thank you for supporting Tilo.")
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.62))

            Button {
                close()
            } label: {
                Text("Done")
                    .font(.body.weight(.semibold))
                    .foregroundColor(PaywallPalette.ink)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 56)
                    .padding(.vertical, dynamicTypeSize.isAccessibilitySize ? 16 : 0)
                    .background(Capsule().fill(Color.white))
            }
            .buttonStyle(PaywallWhiteCTAStyle(isEnabled: true, reduceMotion: reduceMotion))
            .accessibilityLabel("Done")
        }
        .opacity(ctaVisible ? 1 : 0)
    }

    @ViewBuilder
    private var footer: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: 4) {
                legalLinks
                Text("One-time payment. Works offline.")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.50))
            }
        } else {
            HStack {
                legalLinks
                Spacer(minLength: 8)
                Text("One-time payment. Works offline.")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.50))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
        }
    }

    private var legalLinks: some View {
        HStack(spacing: 6) {
            Button("Privacy") { openURL(privacyURL) }
                .font(.caption)
                .foregroundColor(.white.opacity(0.50))
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            Text("·")
                .font(.caption)
                .foregroundColor(.white.opacity(0.50))
                .accessibilityHidden(true)
            Button("Terms") { openURL(termsURL) }
                .font(.caption)
                .foregroundColor(.white.opacity(0.50))
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var slideHeadline: String {
        switch selectedSlide {
        case 1: return "Multi-Currency"
        case 2: return "Rate History"
        case 3: return "Widgets & Icons"
        default: return "Tilo Pro"
        }
    }

    private var slideSubtitle: String {
        switch selectedSlide {
        case 1: return "Compare up to six currencies side by side, offline."
        case 2: return "Spot the right moment to exchange with live FX charts."
        case 3: return "Cheat-sheet widgets and six crafted Home Screen icons."
        default: return "Every rate, chart, and widget — unlocked for life."
        }
    }

    private func runEntrance() async {
        if reduceMotion {
            heroVisible = true
            copyVisible = true
            ctaVisible = true
            return
        }

        withAnimation(.spring(duration: 0.42, bounce: 0)) {
            heroVisible = true
        }
        try? await Task.sleep(for: .milliseconds(90))
        withAnimation(.spring(duration: 0.42, bounce: 0)) {
            copyVisible = true
        }
        try? await Task.sleep(for: .milliseconds(90))
        withAnimation(.spring(duration: 0.42, bounce: 0)) {
            ctaVisible = true
        }
    }

    private func purchase() async {
        let success = await entitlements.purchase()
        if success {
            didCompletePurchase = true
            close()
        }
    }

    private func restore() async {
        let success = await entitlements.restorePurchases()
        if success {
            didCompletePurchase = true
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
