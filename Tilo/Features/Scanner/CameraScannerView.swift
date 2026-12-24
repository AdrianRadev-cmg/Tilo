//
//  CameraScannerView.swift
//  Tilo
//
//  Full-screen price-tag and menu scanner with live currency conversion.
//

import SwiftUI
import UIKit

struct CameraScannerView: View {
    @StateObject private var viewModel: ScannerViewModel
    var onApply: (ScannerAppliedAmount) -> Void
    var onClose: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var didTrackOpen = false

    init(
        sourceCode: String,
        sourceName: String,
        sourceFlag: String,
        targetCode: String,
        targetName: String,
        targetFlag: String,
        onApply: @escaping (ScannerAppliedAmount) -> Void,
        onClose: @escaping () -> Void
    ) {
        _viewModel = StateObject(
            wrappedValue: ScannerViewModel(
                sourceCode: sourceCode,
                sourceName: sourceName,
                sourceFlag: sourceFlag,
                targetCode: targetCode,
                targetName: targetName,
                targetFlag: targetFlag
            )
        )
        self.onApply = onApply
        self.onClose = onClose
    }

    var body: some View {
        ZStack {
            cameraLayer
            reticle
            if viewModel.accessState == .authorised {
                VStack(spacing: 0) {
                    topBar
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                    if viewModel.isFrozen {
                        pausedIndicator
                            .padding(.top, 10)
                    }
                    Spacer(minLength: 12)
                    bottomStack
                        .padding(.horizontal, 16)
                        .padding(.bottom, 16)
                }
            }

            if viewModel.accessState != .authorised {
                permissionOverlay
            }
        }
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .accessibilityAddTraits(.isModal)
        .sensoryFeedback(.selection, trigger: viewModel.selectionTick)
        .task {
            if !didTrackOpen {
                didTrackOpen = true
                Analytics.shared.trackCameraScannerOpened(
                    fromCurrency: viewModel.sourceCode,
                    toCurrency: viewModel.targetCode
                )
            }
            await viewModel.prepare()
        }
        .onChange(of: scenePhase) { _, newPhase in
            guard newPhase == .active else { return }
            Task { await viewModel.prepare() }
        }
        .onDisappear {
            viewModel.tearDown()
        }
        .transaction { transaction in
            if reduceMotion {
                transaction.animation = nil
            }
        }
    }

    // MARK: - Camera

    @ViewBuilder
    private var cameraLayer: some View {
        if viewModel.accessState == .authorised {
            if viewModel.isFrozen, let frozenImage = viewModel.frozenImage {
                Image(uiImage: frozenImage)
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
                    .accessibilityHidden(true)
            } else {
                CameraPreviewView(session: viewModel.cameraService.session)
                    .ignoresSafeArea()
                    .accessibilityHidden(true)
            }
        } else {
            LinearGradient(
                colors: [
                    Color(red: 0.18, green: 0.09, blue: 0.38),
                    Color(red: 0.08, green: 0.03, blue: 0.15)
                ],
                startPoint: .topTrailing,
                endPoint: .bottomLeading
            )
            .ignoresSafeArea()
        }
    }

    private var reticle: some View {
        GeometryReader { geometry in
            let width = min(geometry.size.width * 0.72, 280)
            let height = width * 0.62
            ViewfinderReticle()
                .stroke(Color.white.opacity(0.86), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                .shadow(color: Color.black.opacity(0.35), radius: 2)
                .frame(width: width, height: height)
                .position(x: geometry.size.width / 2, y: geometry.size.height * 0.42)
                .opacity(viewModel.accessState == .authorised ? 1 : 0)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var pausedIndicator: some View {
        Text("Paused")
            .font(.caption.weight(.semibold))
            .foregroundColor(.white.opacity(0.78))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(Color.black.opacity(0.45))
            )
            .accessibilityLabel("Paused")
    }

    // MARK: - Top bar

    private var topBar: some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 12) {
                glassCircleButton(
                    systemName: "xmark",
                    label: "Close scanner",
                    hint: "Double tap to return to the converter"
                ) {
                    close()
                }

                Spacer(minLength: 8)

                Button {
                    viewModel.swapCurrencies()
                } label: {
                    HStack(spacing: 6) {
                        Text(viewModel.pairLabel)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.white)
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        Image(systemName: "arrow.left.arrow.right")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.white.opacity(0.86))
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .contentShape(Capsule())
                }
                .buttonStyle(TiloPressableButtonStyle())
                .glassEffect(.regular.tint(Color.black.opacity(0.45)), in: .capsule)
                .overlay(
                    Capsule()
                        .stroke(Color.white.opacity(0.16), lineWidth: 0.5)
                )
                .accessibilityLabel("Currency pair \(viewModel.sourceCode) to \(viewModel.targetCode)")
                .accessibilityHint("Double tap to swap the scanned currency and home currency")

                Spacer(minLength: 8)

                if viewModel.isTorchAvailable {
                    glassCircleButton(
                        systemName: viewModel.isTorchOn ? "flashlight.on.fill" : "flashlight.off.fill",
                        label: viewModel.isTorchOn ? "Turn torch off" : "Turn torch on",
                        hint: "Double tap to toggle the torch"
                    ) {
                        viewModel.toggleTorch()
                    }
                } else {
                    Color.clear
                        .frame(width: 44, height: 44)
                        .accessibilityHidden(true)
                }
            }
        }
    }

    // MARK: - Bottom

    private var bottomStack: some View {
        VStack(spacing: 12) {
            if viewModel.detectedPrices.count > 1 {
                priceChips
            }

            resultCard
        }
    }

    private var priceChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(viewModel.detectedPrices) { price in
                    let isSelected = viewModel.selectedPrice?.id == price.id
                    Button {
                        viewModel.selectPrice(price)
                    } label: {
                        Text(viewModel.formatSourceAmount(price.amount))
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.white)
                            .monospacedDigit()
                            .padding(.horizontal, 14)
                            .frame(minHeight: 44)
                            .background(chipBackground(isSelected: isSelected))
                            .overlay(
                                Capsule()
                                    .stroke(Color.white.opacity(isSelected ? 0.28 : 0.18), lineWidth: 0.5)
                            )
                    }
                    .buttonStyle(TiloPressableButtonStyle())
                    .accessibilityLabel("Price \(viewModel.formatSourceAmount(price.amount)) \(viewModel.sourceCode)")
                    .accessibilityHint("Double tap to convert this price")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(.horizontal, 4)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Detected prices")
    }

    @ViewBuilder
    private func chipBackground(isSelected: Bool) -> some View {
        if isSelected {
            Capsule()
                .fill(TiloPurpleCTA.solid)
        } else {
            Capsule()
                .fill(Color.black.opacity(0.55))
                .glassEffect(in: .capsule)
        }
    }

    private var resultCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            resultCopy

            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 10) {
                    useAmountButton
                    freezeButton
                }
            } else {
                HStack(spacing: 10) {
                    freezeButton
                    useAmountButton
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(glassCardBackground)
    }

    @ViewBuilder
    private var resultCopy: some View {
        if let price = viewModel.selectedPrice {
            VStack(alignment: .leading, spacing: 6) {
                Text("\(viewModel.formatSourceAmount(price.amount)) \(viewModel.sourceCode)")
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.62))
                    .monospacedDigit()

                if let converted = viewModel.convertedAmount {
                    Text("\(viewModel.formatTargetAmount(converted)) \(viewModel.targetCode)")
                        .font(.largeTitle.weight(.bold))
                        .foregroundColor(.white)
                        .monospacedDigit()
                        .minimumScaleFactor(0.7)
                        .lineLimit(2)
                        .contentTransition(reduceMotion ? .identity : .numericText())
                        .animation(reduceMotion ? nil : .snappy(duration: 0.2), value: converted)
                } else if viewModel.isConverting {
                    Text("Converting…")
                        .font(.title3.weight(.semibold))
                        .foregroundColor(.white.opacity(0.7))
                } else {
                    Text("Rate unavailable")
                        .font(.title3.weight(.semibold))
                        .foregroundColor(.white.opacity(0.7))
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(resultAccessibilityLabel(price: price))
        } else {
            VStack(alignment: .leading, spacing: 6) {
                Text(viewModel.isFrozen ? "No price on this frame" : "Point at a price")
                    .font(.headline)
                    .foregroundColor(.white)
                Text("Scan a price tag or menu. Tilo converts it on your device.")
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.62))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private var useAmountButton: some View {
        Button {
            applyAmount()
        } label: {
            Text("Use amount")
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
        .disabled(viewModel.selectedPrice == nil)
        .opacity(viewModel.selectedPrice == nil ? 0.45 : 1)
        .accessibilityLabel("Use amount")
        .accessibilityHint("Double tap to apply the scanned amount to the converter")
    }

    private var freezeButton: some View {
        Button {
            viewModel.toggleFreeze()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: viewModel.isFrozen ? "play.fill" : "pause.fill")
                    .font(.subheadline.weight(.semibold))
                    .accessibilityHidden(true)
                Text(viewModel.isFrozen ? "Live" : "Freeze")
                    .font(.body.weight(.semibold))
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 44)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white.opacity(0.10))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.16), lineWidth: 0.5)
            )
        }
        .buttonStyle(TiloPressableButtonStyle())
        .disabled(viewModel.accessState != .authorised)
        .accessibilityLabel(viewModel.isFrozen ? "Live" : "Freeze")
        .accessibilityHint(
            viewModel.isFrozen
                ? "Double tap to resume the live camera"
                : "Double tap to freeze the current frame"
        )
    }

    // MARK: - Permission

    private var permissionOverlay: some View {
        ZStack {
            Color.black.opacity(0.45)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                Image(systemName: permissionIcon)
                    .font(.largeTitle.weight(.light))
                    .foregroundColor(.white.opacity(0.86))
                    .accessibilityHidden(true)

                Text(permissionTitle)
                    .font(.title3.weight(.semibold))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)

                Text(permissionMessage)
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.7))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                if viewModel.accessState == .denied {
                    Button {
                        viewModel.openSettings()
                    } label: {
                        Text("Open Settings")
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
                    .accessibilityLabel("Open Settings")
                    .accessibilityHint("Double tap to open Settings and allow camera access")
                }

                Button {
                    close()
                } label: {
                    Text("Not now")
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(.white.opacity(0.78))
                        .frame(minWidth: 44, minHeight: 44)
                }
                .buttonStyle(TiloPressableButtonStyle())
                .accessibilityLabel("Not now")
                .accessibilityHint("Double tap to close the scanner")
            }
            .padding(22)
            .frame(maxWidth: 360)
            .background(glassCardBackground)
            .padding(.horizontal, 24)
        }
        .accessibilityAddTraits(.isModal)
    }

    private var permissionIcon: String {
        switch viewModel.accessState {
        case .unavailable:
            return "camera.metering.unknown"
        case .denied:
            return "camera.fill"
        case .notDetermined, .authorised:
            return "camera.viewfinder"
        }
    }

    private var permissionTitle: String {
        switch viewModel.accessState {
        case .unavailable:
            return "No camera available"
        case .denied:
            return "Camera access needed"
        case .notDetermined:
            return "Camera access"
        case .authorised:
            return ""
        }
    }

    private var permissionMessage: String {
        switch viewModel.accessState {
        case .unavailable:
            return "This device or Simulator does not have a camera Tilo can use. You can still convert amounts by typing them in."
        case .denied:
            return "Tilo needs the camera to scan price tags and menus. Images stay on your device. You can allow access in Settings."
        case .notDetermined:
            return "Tilo uses the camera to scan price tags and menus for instant conversion. Images stay on your device."
        case .authorised:
            return ""
        }
    }

    // MARK: - Chrome

    private var glassCardBackground: some View {
        Color.clear
            .glassEffect(.regular.tint(Color.black.opacity(0.45)), in: .rect(cornerRadius: 24))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(Color.white.opacity(0.16), lineWidth: 0.5)
            )
            .shadow(color: Color.black.opacity(0.22), radius: 10, x: 0, y: 4)
    }

    private func glassCircleButton(
        systemName: String,
        label: String,
        hint: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.body.weight(.semibold))
                .foregroundColor(.white)
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(TiloPressableButtonStyle())
        .glassEffect(.regular.tint(Color.black.opacity(0.45)), in: .circle)
        .overlay(
            Circle()
                .stroke(Color.white.opacity(0.16), lineWidth: 0.5)
        )
        .accessibilityLabel(label)
        .accessibilityHint(hint)
    }

    private func resultAccessibilityLabel(price: ParsedPriceCandidate) -> String {
        let source = "\(viewModel.formatSourceAmount(price.amount)) \(viewModel.sourceCode)"
        if let converted = viewModel.convertedAmount {
            return "\(source), converted to \(viewModel.formatTargetAmount(converted)) \(viewModel.targetCode)"
        }
        return source
    }

    private func applyAmount() {
        guard let applied = viewModel.appliedAmount() else { return }
        Analytics.shared.trackCameraPriceApplied(
            fromCurrency: applied.sourceCode,
            toCurrency: applied.targetCode
        )
        onApply(applied)
        close()
    }

    private func close() {
        viewModel.tearDown()
        onClose()
        dismiss()
    }
}

/// Subtle corner-bracket reticle. No bounding boxes over every detected word.
private struct ViewfinderReticle: Shape {
    func path(in rect: CGRect) -> Path {
        let length = min(rect.width, rect.height) * 0.18
        var path = Path()

        // Top left
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + length))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + length, y: rect.minY))

        // Top right
        path.move(to: CGPoint(x: rect.maxX - length, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + length))

        // Bottom right
        path.move(to: CGPoint(x: rect.maxX, y: rect.maxY - length))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX - length, y: rect.maxY))

        // Bottom left
        path.move(to: CGPoint(x: rect.minX + length, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - length))

        return path
    }
}

#Preview {
    CameraScannerView(
        sourceCode: "JPY",
        sourceName: "Japanese Yen",
        sourceFlag: "🇯🇵",
        targetCode: "GBP",
        targetName: "British Pound",
        targetFlag: "🇬🇧",
        onApply: { _ in },
        onClose: {}
    )
}
