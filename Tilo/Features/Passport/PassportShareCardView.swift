//
//  PassportShareCardView.swift
//  Tilo
//
//  On-device share card composition. Never uses glassEffect — ImageRenderer
//  snapshots Liquid Glass as blank or black.
//

import SwiftUI

enum PassportShareAspect: String, CaseIterable, Identifiable {
    case portrait
    case story

    var id: String { rawValue }

    var title: String {
        switch self {
        case .portrait: return "Portrait (4:5)"
        case .story: return "Story (9:16)"
        }
    }

    var size: CGSize {
        switch self {
        case .portrait: return CGSize(width: 360, height: 450)
        case .story: return CGSize(width: 360, height: 640)
        }
    }

    var columns: Int { 3 }

    var maxStamps: Int {
        switch self {
        case .portrait: return 6
        case .story: return 9
        }
    }
}

struct PassportShareCardView: View {
    let stamps: [CurrencyStamp]
    let yearLabel: String
    let aspect: PassportShareAspect
    let currencyCount: Int
    let regionCount: Int

    private var visibleStamps: [CurrencyStamp] {
        Array(stamps.prefix(aspect.maxStamps))
    }

    private var overflowCount: Int {
        max(0, stamps.count - aspect.maxStamps)
    }

    var body: some View {
        ZStack {
            CurrencyPassportCanvas.gradient

            Color.black.opacity(0.25)

            RadialGradient(
                colors: [
                    Color(red: 0.48, green: 0.28, blue: 0.86).opacity(0.38),
                    Color.clear
                ],
                center: .center,
                startRadius: 10,
                endRadius: aspect == .story ? 280 : 220
            )

            VStack(spacing: 0) {
                header
                    .padding(.top, aspect == .story ? 36 : 28)

                Spacer(minLength: 12)

                stampGrid

                if overflowCount > 0 {
                    Text("+\(overflowCount) more")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(.white.opacity(0.86))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            Capsule()
                                .fill(Color.white.opacity(0.06))
                                .overlay(
                                    Capsule()
                                        .stroke(
                                            LinearGradient(
                                                colors: [
                                                    Color.white.opacity(0.35),
                                                    Color.white.opacity(0.06)
                                                ],
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            ),
                                            lineWidth: 0.75
                                        )
                                )
                        )
                        .padding(.top, 12)
                }

                Spacer(minLength: 12)

                footer
                    .padding(.bottom, aspect == .story ? 32 : 24)
            }
            .padding(.horizontal, 22)
        }
        .frame(width: aspect.size.width, height: aspect.size.height)
        .environment(\.colorScheme, .dark)
    }

    private var header: some View {
        VStack(spacing: 6) {
            Text("TILO PASSPORT")
                .font(.system(size: 11, weight: .semibold))
                .tracking(1.1)
                .foregroundColor(.white.opacity(0.55))
            Text(yearLabel)
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundColor(.white)
        }
        .frame(maxWidth: .infinity)
    }

    private var stampGrid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: aspect.columns)
        let stampWidth: CGFloat = aspect == .story ? 88 : 92

        return LazyVGrid(columns: columns, spacing: 14) {
            ForEach(visibleStamps) { stamp in
                CurrencyStampView(
                    currencyCode: stamp.currencyCode,
                    symbol: stamp.symbol,
                    regionCode: stamp.regionCode,
                    width: stampWidth,
                    presentation: .share,
                    appliesTilt: true
                )
            }
        }
    }

    private var footer: some View {
        VStack(spacing: 10) {
            Rectangle()
                .fill(Color.white.opacity(0.18))
                .frame(height: 0.5)

            Text("\(currencyCount) \(currencyCount == 1 ? "CURRENCY" : "CURRENCIES") · \(regionCount) \(regionCount == 1 ? "REGION" : "REGIONS")")
                .font(.system(size: 11, weight: .semibold))
                .tracking(1.1)
                .foregroundColor(.white.opacity(0.7))

            Text("tilo")
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.55))
        }
    }
}
