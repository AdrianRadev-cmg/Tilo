//
//  LandingModeSheet.swift
//  Tilo
//
//  Liquid Glass Landing Mode sheet: Lock Screen preview, pin CTA, and
//  optional arrival detection.
//

import SwiftUI
import UIKit

struct LandingModeSheet: View {
    let sourceCode: String
    let targetCode: String
    let sourceSymbol: String
    let targetSymbol: String
    let destinationLabel: String
    let rate: Double
    let isOffline: Bool
    let cardFeePercent: Double
    var onClose: () -> Void
    var onDetectedCurrency: ((String) -> Void)?

    @State private var manager = LandingModeManager.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL

    @State private var pinTick = 0
    @State private var isWorking = false

    private var previewAttributes: TiloLiveActivityAttributes {
        if manager.isActive {
            return manager.previewAttributes
        }
        return TiloLiveActivityAttributes(
            sourceCode: sourceCode,
            targetCode: targetCode,
            sourceSymbol: sourceSymbol,
            targetSymbol: targetSymbol,
            destinationLabel: destinationLabel
        )
    }

    private var previewState: TiloLiveActivityAttributes.ContentState {
        let previewRate = manager.isActive ? manager.rate : rate
        let previewOffline = manager.isActive ? manager.isOffline : isOffline
        let previewFee = manager.isActive ? manager.cardFeePercent : cardFeePercent
        let localCode = manager.isActive ? manager.targetCode : targetCode
        return TiloLiveActivityCheatSheet.makeContentState(
            rate: max(previewRate, 0.0001),
            localCurrency: localCode,
            isOffline: previewOffline,
            cardFeePercent: previewFee
        )
    }

    var body: some View {
        NavigationStack {
            ZStack {
                canvas
                VStack(spacing: 16) {
                    topBar
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 16) {
                            introCopy
                            previewCard
                            pinButton
                            pinStatus
                            autoDetectCard
                        }
                        .padding(.bottom, 12)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 16)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .preferredColorScheme(.dark)
        .environment(\.locale, Locale(identifier: "en_GB"))
        .accessibilityAddTraits(.isModal)
        .sensoryFeedback(.impact(weight: .medium), trigger: pinTick)
        .onAppear {
            if !manager.isActive {
                manager.configurePreview(
                    sourceCode: sourceCode,
                    targetCode: targetCode,
                    sourceSymbol: sourceSymbol,
                    targetSymbol: targetSymbol,
                    destinationLabel: destinationLabel,
                    rate: rate,
                    isOffline: isOffline,
                    cardFeePercent: cardFeePercent
                )
            }
            applyDetectedCurrencyIfNeeded()
            manager.refreshLocationDeniedMessage()
        }
        .onChange(of: manager.pendingDetectedCurrencyCode) { _, _ in
            applyDetectedCurrencyIfNeeded()
        }
        .onChange(of: manager.convertDeepLinkTick) { _, _ in
            close()
        }
    }

    private var canvas: some View {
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

    private var topBar: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text("TILO · LANDING MODE")
                    .font(.caption2.weight(.semibold))
                    .tracking(1.1)
                    .foregroundColor(.white.opacity(0.55))

                Text("Landing Mode")
                    .font(.title.bold())
                    .foregroundColor(.white)
                    .accessibilityAddTraits(.isHeader)
            }

            Spacer(minLength: 8)

            Button {
                close()
            } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .foregroundColor(.white)
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
                    .background(
                        Color.clear
                            .glassEffect(
                                .regular.tint(Color.white.opacity(0.12)),
                                in: .circle
                            )
                    )
            }
            .buttonStyle(TiloPressableButtonStyle())
            .accessibilityLabel("Close Landing Mode")
            .accessibilityHint("Double tap to return to Tilo")
        }
    }

    private var introCopy: some View {
        Text("Pin a calm cheat-sheet of \(previewAttributes.sourceCode) to \(previewAttributes.targetCode) on your Lock Screen, so the rate is there the moment you land.")
            .font(.subheadline)
            .foregroundColor(.white.opacity(0.72))
            .fixedSize(horizontal: false, vertical: true)
    }

    private var previewCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Lock Screen preview")
                .font(.headline)
                .foregroundColor(.white)

            LandingModeLockScreenPreview(
                attributes: previewAttributes,
                state: previewState
            )

            Text("This is what Tilo pins. Tap the Live Activity later to jump straight back into Convert.")
                .font(.caption)
                .foregroundColor(.white.opacity(0.62))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(glassCard)
        .accessibilityElement(children: .contain)
    }

    private var pinButton: some View {
        Button {
            pinTick += 1
            Task { await toggleLandingMode() }
        } label: {
            HStack(spacing: 8) {
                if isWorking {
                    ProgressView()
                        .tint(.white)
                        .controlSize(.small)
                }
                Text(manager.isActive ? "End Landing Mode" : "Pin to Lock Screen")
                    .font(.body.weight(.semibold))
                    .foregroundColor(.white)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 44)
            .padding(.vertical, 10)
            .background(pinButtonBackground)
        }
        .buttonStyle(TiloPressableButtonStyle())
        .disabled(isWorking)
        .accessibilityLabel(manager.isActive ? "End Landing Mode" : "Pin to Lock Screen")
        .accessibilityHint(
            manager.isActive
            ? "Double tap to remove the Live Activity from your Lock Screen"
            : "Double tap to pin live rates to your Lock Screen"
        )
        .accessibilityValue(isWorking ? "Working" : "")
    }

    @ViewBuilder
    private var pinButtonBackground: some View {
        if manager.isActive {
            Color.clear
                .glassEffect(
                    .regular.interactive().tint(Color.white.opacity(0.10)),
                    in: .rect(cornerRadius: 14)
                )
        } else {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(TiloPurpleCTA.gradient)
        }
    }

    @ViewBuilder
    private var pinStatus: some View {
        if let statusMessage = manager.statusMessage {
            VStack(alignment: .leading, spacing: 10) {
                Text(statusMessage)
                    .font(.footnote)
                    .foregroundColor(.white.opacity(0.68))
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(statusMessage)

                if manager.showsOpenSettingsButton {
                    openSettingsButton
                }
            }
            .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
        } else if manager.liveActivitiesNeedSettings {
            VStack(alignment: .leading, spacing: 10) {
                Text("Live Activities are off for Tilo. Open Settings to allow them, then pin Landing Mode again.")
                    .font(.footnote)
                    .foregroundColor(.white.opacity(0.68))
                    .fixedSize(horizontal: false, vertical: true)
                openSettingsButton
            }
        }
    }

    private var openSettingsButton: some View {
        Button {
            if let url = URL(string: UIApplication.openSettingsURLString) {
                openURL(url)
            }
        } label: {
            Text("Open Settings")
                .font(.subheadline.weight(.semibold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 44)
                .background(
                    Color.clear
                        .glassEffect(
                            .regular.interactive().tint(Color.white.opacity(0.10)),
                            in: .rect(cornerRadius: 12)
                        )
                )
        }
        .buttonStyle(TiloPressableButtonStyle())
        .accessibilityLabel("Open Settings")
        .accessibilityHint("Double tap to open iOS Settings for Tilo")
    }

    private var autoDetectCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle(isOn: autoDetectBinding) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Auto-detect country on arrival")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.white)
                    Text("Off by default. Tilo asks for location only after you turn this on, and only while the app is open.")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.62))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .tint(TiloPurpleCTA.solid)
            .frame(minHeight: 44)
            .accessibilityHint("When on, Tilo can detect the country you arrive in and suggest the local currency")

            if manager.locationNeedsSettings {
                Text("Location is off for Tilo. Open Settings to allow arrival detection.")
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.68))
                    .fixedSize(horizontal: false, vertical: true)
                openSettingsButton
            }

            if let country = manager.lastDetectedCountryCode,
               let name = CountryCurrencyMapper.countryName(forCountry: country),
               let currency = CountryCurrencyMapper.currencyCode(forCountry: country) {
                Text("Last detected · \(name) · \(currency)")
                    .font(.caption.monospacedDigit())
                    .foregroundColor(.white.opacity(0.68))
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(glassCard)
    }

    private var autoDetectBinding: Binding<Bool> {
        Binding(
            get: { manager.autoDetectOnArrival },
            set: { manager.setAutoDetectOnArrival($0) }
        )
    }

    private var glassCard: some View {
        Color.clear
            .glassEffect(
                .regular.tint(Color.white.opacity(0.10)),
                in: .rect(cornerRadius: 20)
            )
            .shadow(color: Color.black.opacity(0.22), radius: 10, x: 0, y: 4)
    }

    private func toggleLandingMode() async {
        isWorking = true
        if manager.isActive {
            await manager.end()
        } else {
            _ = await manager.start(
                sourceCode: sourceCode,
                targetCode: targetCode,
                sourceSymbol: sourceSymbol,
                targetSymbol: targetSymbol,
                destinationLabel: destinationLabel,
                rate: rate,
                isOffline: isOffline,
                cardFeePercent: cardFeePercent
            )
        }
        isWorking = false
    }

    private func applyDetectedCurrencyIfNeeded() {
        guard let currency = manager.consumeDetectedCurrency() else { return }
        onDetectedCurrency?(currency)
    }

    private func close() {
        onClose()
        dismiss()
    }
}

/// In-app preview of the Lock Screen banner travellers will pin.
struct LandingModeLockScreenPreview: View {
    let attributes: TiloLiveActivityAttributes
    let state: TiloLiveActivityAttributes.ContentState

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            topRow
            cheatSheet
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 20 / 255, green: 8 / 255, blue: 58 / 255),
                            Color(red: 30 / 255, green: 15 / 255, blue: 78 / 255)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Color.white.opacity(0.14), lineWidth: 0.5)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
    }

    @ViewBuilder
    private var topRow: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) {
                overline
                rateLabel
                statusPills
            }
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                overline
                Spacer(minLength: 8)
                rateLabel
                statusPills
            }
        }
    }

    @ViewBuilder
    private var statusPills: some View {
        if state.isOffline {
            cachedPill
        }
        if state.cardFeePercent > 0 {
            feePill
        }
    }

    private var overline: some View {
        Text(TiloLiveActivityCheatSheet.bannerOverline(destinationLabel: attributes.destinationLabel))
            .font(.caption2.weight(.semibold))
            .tracking(1.1)
            .foregroundColor(.white.opacity(0.62))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }

    private var rateLabel: some View {
        Text(
            TiloLiveActivityCheatSheet.formatRateLine(
                sourceCode: attributes.sourceCode,
                targetCode: attributes.targetCode,
                rate: state.rate
            )
        )
        .font(.subheadline.weight(.semibold).monospacedDigit())
        .foregroundColor(.white)
        .lineLimit(2)
        .minimumScaleFactor(0.7)
    }

    private var cachedPill: some View {
        statusPill("Cached")
    }

    private var feePill: some View {
        statusPill(TiloLiveActivityCheatSheet.formatFeePill(state.cardFeePercent))
    }

    private func statusPill(_ title: String) -> some View {
        Text(title)
            .font(.caption2.weight(.semibold).monospacedDigit())
            .foregroundColor(.white.opacity(0.78))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                Capsule()
                    .fill(Color.white.opacity(0.10))
            )
    }

    @ViewBuilder
    private var cheatSheet: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(state.denominations.prefix(3).enumerated()), id: \.offset) { _, denomination in
                    cheatSheetColumn(denomination)
                }
            }
        } else {
            HStack(spacing: 0) {
                ForEach(Array(state.denominations.prefix(3).enumerated()), id: \.offset) { index, denomination in
                    if index > 0 {
                        Rectangle()
                            .fill(Color.white.opacity(0.10))
                            .frame(width: 0.5)
                            .padding(.vertical, 2)
                    }
                    cheatSheetColumn(denomination)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 6)
                }
            }
        }
    }

    private func cheatSheetColumn(_ denomination: LiveActivityDenomination) -> some View {
        VStack(spacing: 2) {
            Text(
                TiloLiveActivityCheatSheet.formatLocalAmount(
                    denomination.localAmount,
                    currencyCode: attributes.targetCode,
                    symbol: attributes.targetSymbol
                )
            )
            .font(.caption2.weight(.medium).monospacedDigit())
            .foregroundColor(.white.opacity(0.78))
            .lineLimit(1)
            .minimumScaleFactor(0.7)

            Text(
                TiloLiveActivityCheatSheet.formatHomeAmount(
                    denomination.homeAmount,
                    currencyCode: attributes.sourceCode,
                    symbol: attributes.sourceSymbol
                )
            )
            .font(.subheadline.weight(.semibold).monospacedDigit())
            .foregroundColor(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
        }
    }

    private func pairText(_ denomination: LiveActivityDenomination) -> String {
        TiloLiveActivityCheatSheet.cheatSheetPair(
            denomination: denomination,
            localCode: attributes.targetCode,
            localSymbol: attributes.targetSymbol,
            homeCode: attributes.sourceCode,
            homeSymbol: attributes.sourceSymbol
        )
    }

    private var accessibilitySummary: String {
        let rate = TiloLiveActivityCheatSheet.formatRateLine(
            sourceCode: attributes.sourceCode,
            targetCode: attributes.targetCode,
            rate: state.rate
        )
        let pairs = state.denominations.prefix(3).map(pairText).joined(separator: ", ")
        let cached = state.isOffline ? " Cached rates." : ""
        let fee = state.cardFeePercent > 0
            ? " Includes a \(TiloLiveActivityCheatSheet.formatFeePill(state.cardFeePercent))."
            : ""
        return "Lock Screen preview. \(rate). \(pairs).\(cached)\(fee)"
    }
}

/// Compact Liquid Glass entry into Landing Mode. Free for every user.
struct LandingModeEntryCard: View {
    let isActive: Bool
    let pairLabel: String
    var onOpen: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button(action: onOpen) {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 8) {
                        entryTitleRow
                        if isActive {
                            activePill
                        }
                    }
                } else {
                    HStack(spacing: 12) {
                        entryTitleRow
                        Spacer(minLength: 8)
                        if isActive {
                            activePill
                        }
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundColor(.white.opacity(0.45))
                            .accessibilityHidden(true)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(entryGlassBackground)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(isActive ? "Landing Mode, Active · \(pairLabel)" : "Landing Mode, Pin live rates to your Lock Screen")
        .accessibilityHint("Double tap to open Landing Mode")
    }

    private var entryTitleRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "lock.iphone")
                .font(.body.weight(.semibold))
                .foregroundColor(.white)
                .frame(width: 28, height: 28)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text("Landing Mode")
                    .font(.headline)
                    .foregroundColor(.white)
                Text(isActive ? "Live rates are pinned to your Lock Screen" : "Pin live rates to your Lock Screen")
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.65))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var activePill: some View {
        Text("Active · \(pairLabel)")
            .font(.caption.weight(.semibold).monospacedDigit())
            .foregroundColor(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(Color.white.opacity(0.12))
            )
    }

    /// Matches Settings `glassCardBackground`. No outer clipShape, so the drop shadow is never sliced.
    private var entryGlassBackground: some View {
        Color.clear
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 16))
            .shadow(color: Color.black.opacity(0.2), radius: 8, x: 0, y: 4)
    }
}

#Preview {
    LandingModeSheet(
        sourceCode: "GBP",
        targetCode: "JPY",
        sourceSymbol: "£",
        targetSymbol: "¥",
        destinationLabel: "Japan",
        rate: 194.2,
        isOffline: false,
        cardFeePercent: 0,
        onClose: {}
    )
}
