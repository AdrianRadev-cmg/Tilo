//
//  StampPressOverlay.swift
//  Tilo
//
//  Tactile ink-press ceremony for a newly collected currency stamp.
//

import SwiftUI
import UIKit

struct StampPressOverlay: View {
    let stamp: CurrencyStamp
    var onFinished: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var pressed = false
    @State private var ringProgress: CGFloat = 0.7
    @State private var ringOpacity: Double = 0
    @State private var visible = false
    @State private var hasFinished = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.64)
                .ignoresSafeArea()

            VStack(spacing: 18) {
                ZStack {
                    Circle()
                        .stroke(stamp.palette.foil.opacity(ringOpacity), lineWidth: 2)
                        .frame(width: 192, height: 192)
                        .scaleEffect(ringProgress)

                    CurrencyStampView(
                        currencyCode: stamp.currencyCode,
                        symbol: stamp.symbol,
                        regionCode: stamp.regionCode,
                        stampedAt: stamp.firstStampedAt,
                        width: 192,
                        appliesTilt: false
                    )
                    .scaleEffect(pressed ? 1 : (reduceMotion ? 1 : 1.32))
                    .rotationEffect(.degrees(pressed || reduceMotion ? stamp.appearance.tiltDegrees : -8))
                    .opacity(visible ? 1 : 0)
                }

                VStack(spacing: 6) {
                    Text("\(stamp.currencyCode) STAMPED")
                        .font(.system(size: 12, weight: .bold))
                        .tracking(1.6)
                        .foregroundColor(stamp.palette.foil)
                    Text(stamp.currencyName)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(Color.white.opacity(0.85))
                }
                .opacity(visible ? 1 : 0)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            finishOnce()
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(stamp.currencyCode) stamped, \(stamp.currencyName)")
        .accessibilityAddTraits(.isModal)
        .task {
            await playCeremony()
        }
    }

    @MainActor
    private func playCeremony() async {
        if reduceMotion {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation(.easeOut(duration: 0.2)) {
                visible = true
                pressed = true
            }
            try? await Task.sleep(nanoseconds: 950_000_000)
            guard !Task.isCancelled else { return }
            finishOnce()
            return
        }

        withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
            visible = true
            pressed = true
        }

        try? await Task.sleep(nanoseconds: 140_000_000)
        guard !Task.isCancelled else { return }
        UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
        ringOpacity = 0.65
        await Task.yield()
        withAnimation(.easeOut(duration: 0.35)) {
            ringProgress = 1.48
            ringOpacity = 0
        }

        try? await Task.sleep(nanoseconds: 810_000_000)
        guard !Task.isCancelled else { return }
        finishOnce()
    }

    private func finishOnce() {
        guard !hasFinished else { return }
        hasFinished = true
        onFinished()
    }
}
