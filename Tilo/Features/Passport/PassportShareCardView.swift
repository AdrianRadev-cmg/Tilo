//
//  PassportShareCardView.swift
//  Tilo
//
//  Flighty-grade physical booklet share card. Never uses glassEffect —
//  ImageRenderer snapshots Liquid Glass as blank or black.
//

import SwiftUI

enum PassportShareAspect: String, CaseIterable, Identifiable {
    case story
    case square

    var id: String { rawValue }

    var title: String {
        switch self {
        case .story: return "Story 9:16"
        case .square: return "Square 1:1"
        }
    }

    var size: CGSize {
        switch self {
        case .story: return CGSize(width: 360, height: 640)
        case .square: return CGSize(width: 360, height: 360)
        }
    }

    var bookletSize: CGSize {
        switch self {
        case .story: return CGSize(width: 312, height: 572)
        case .square: return CGSize(width: 328, height: 332)
        }
    }

    var waistRatio: CGFloat {
        self == .story ? 0.53 : 0.46
    }

    var upperHeight: CGFloat {
        self == .story ? 303 : 152
    }

    var lowerHeight: CGFloat {
        self == .story ? 269 : 180
    }

    var flagLimit: Int {
        self == .story ? 12 : 10
    }

    var flagSize: CGFloat {
        self == .story ? 24 : 20
    }

    var horizontalPadding: CGFloat {
        self == .story ? 24 : 16
    }

    var verticalPadding: CGFloat {
        self == .story ? 34 : 14
    }
}

struct PassportShareCardView: View {
    let stamps: [CurrencyStamp]
    let yearLabel: String
    let aspect: PassportShareAspect
    let currencyCount: Int
    let regionCount: Int
    let conversionCount: Int
    var topCode: String? = nil
    var rarestCode: String? = nil
    var homeCode: String = "GBP"
    var tier: PassportCollectorTier = .classicNavy
    var issuedAt: Date = Date()

    private var booklet: PassportBookletSilhouette {
        PassportBookletSilhouette(waistRatio: aspect.waistRatio)
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: tier.shareBackdrop,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            RadialGradient(
                colors: [tier.foil.opacity(0.16), Color.clear],
                center: .top,
                startRadius: 8,
                endRadius: aspect == .story ? 280 : 180
            )

            bookletCard
                .frame(width: aspect.bookletSize.width, height: aspect.bookletSize.height)
                .shadow(color: Color.black.opacity(0.55), radius: 24, x: 0, y: 14)
        }
        .frame(width: aspect.size.width, height: aspect.size.height)
        .environment(\.colorScheme, .dark)
        .environment(\.locale, Locale(identifier: "en_GB"))
    }

    private var bookletCard: some View {
        ZStack {
            booklet
                .fill(
                    LinearGradient(
                        colors: tier.coverGradient,
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            VStack(spacing: 0) {
                upperPage
                    .frame(height: aspect.upperHeight)
                lowerPage
                    .frame(height: aspect.lowerHeight)
            }
            .overlay(foldCrease)
            .clipShape(booklet)

            flagRibbon
        }
        .overlay(
            booklet
                .stroke(tier.foil.opacity(0.32), lineWidth: 0.75)
        )
    }

    private var upperPage: some View {
        ZStack(alignment: .top) {
            PassportWorldMapCanvas(
                stamps: stamps,
                homeCode: homeCode,
                foil: tier.foil
            )
            .padding(.horizontal, 18)
            .padding(.top, aspect == .story ? 28 : 18)
            .padding(.bottom, aspect == .story ? 28 : 18)

            Text("£  ¥  €  ●  \(homeCode)  ●  ฿  $  CHF  ●  £  ¥  €")
                .font(.system(size: 7.5, weight: .semibold, design: .monospaced))
                .tracking(1.4)
                .foregroundColor(tier.foil.opacity(0.48))
                .lineLimit(1)
                .padding(.top, 10)

            HStack {
                Text("TILO APP")
                    .font(.system(size: 7, weight: .bold, design: .monospaced))
                    .tracking(2.0)
                    .foregroundColor(Color.white.opacity(0.18))
                    .rotationEffect(.degrees(-90))
                    .fixedSize()
                    .frame(width: 12)
                Spacer()
            }
            .padding(.leading, 4)
            .padding(.top, aspect.upperHeight * 0.38)
        }
    }

    private var lowerPage: some View {
        ZStack {
            isoWatermark
            VStack(alignment: .leading, spacing: aspect == .story ? 10 : 4) {
                headerRow
                statsGrid
                Spacer(minLength: 4)
                holographicStrip
                mrzFooter
            }
            .padding(.horizontal, aspect == .story ? 16 : 12)
            .padding(.top, aspect == .story ? 18 : 10)
            .padding(.bottom, aspect == .story ? 12 : 8)
        }
    }

    private var headerRow: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 3) {
                Text(yearLabel == "ALL TIME" ? "MY TILO PASSPORT" : "\(yearLabel) TILO PASSPORT")
                    .font(.system(size: aspect == .story ? 16 : 13, weight: .bold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                HStack(spacing: 4) {
                    Image(systemName: "globe")
                        .font(.system(size: 8, weight: .semibold))
                    Text("PASSPORT · PASS · PASAPORTE")
                        .font(.system(size: 8, weight: .semibold))
                        .tracking(1.4)
                }
                .foregroundColor(tier.foil.opacity(0.80))
            }
            Spacer()
            ZStack {
                Circle()
                    .stroke(tier.foil.opacity(0.7), lineWidth: 0.75)
                TiloMicroMark(color: tier.foil)
                    .frame(width: 12, height: 12)
            }
            .frame(width: 24, height: 24)
        }
    }

    private var statsGrid: some View {
        VStack(alignment: .leading, spacing: aspect == .story ? 8 : 4) {
            HStack(alignment: .top, spacing: 12) {
                shareStat(label: "CURRENCIES", value: "\(currencyCount)", size: aspect == .story ? 24 : 18)
                shareStat(label: "REGIONS", value: "\(regionCount)/5", size: aspect == .story ? 24 : 18)
            }
            HStack(alignment: .top, spacing: 10) {
                shareStat(label: "CONVERSIONS", value: "\(conversionCount)", size: aspect == .story ? 17 : 14)
                shareStat(label: "TOP CURRENCY", value: topCode ?? "—", size: aspect == .story ? 17 : 14)
                shareStat(label: "RAREST", value: rarestCode ?? "—", size: aspect == .story ? 17 : 14)
            }
        }
    }

    private func shareStat(label: String, value: String, size: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(size: size, weight: .bold).monospacedDigit())
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.system(size: aspect == .story ? 8.5 : 7.5, weight: .semibold))
                .foregroundColor(Color.white.opacity(0.55))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var holographicStrip: some View {
        LinearGradient(
            colors: [
                Color(passportHex: "E8C872"),
                Color(passportHex: "5FD19B"),
                Color(passportHex: "7FB2FF"),
                Color(passportHex: "E8C872")
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
        .opacity(0.38)
        .frame(height: 2)
    }

    private var mrzFooter: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(mrzLine1)
            Text(mrzLine2)
        }
        .font(.system(size: aspect == .story ? 8 : 7, weight: .medium, design: .monospaced))
        .foregroundColor(Color.white.opacity(0.42))
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    private var mrzYear: String {
        yearLabel == "ALL TIME" ? "ALLTIME" : yearLabel
    }

    private var mrzDate: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.dateFormat = "ddMMMyy"
        return formatter.string(from: issuedAt).uppercased()
    }

    private var mrzLine1: String {
        padMRZ("\(mrzYear)<<TILO<<CURRENCY<PASSPORT")
    }

    private var mrzLine2: String {
        padMRZ("ISSUED\(mrzDate)<<\(homeCode)<<<<<<<<<<<<TILOTRAVEL.APP")
    }

    private func padMRZ(_ value: String) -> String {
        if value.count >= 44 { return String(value.prefix(44)) }
        return value + String(repeating: "<", count: 44 - value.count)
    }

    private var isoWatermark: some View {
        let codes = watermarkCodes
        return GeometryReader { geometry in
            let columns = 6
            VStack(spacing: 10) {
                ForEach(0..<8, id: \.self) { row in
                    HStack(spacing: 12) {
                        ForEach(0..<columns, id: \.self) { column in
                            Text(codes[(row * columns + column) % codes.count])
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundColor(Color.white.opacity(0.045))
                        }
                    }
                }
            }
            .rotationEffect(.degrees(-28))
            .frame(width: geometry.size.width * 1.4, height: geometry.size.height * 1.4)
            .position(x: geometry.size.width / 2, y: geometry.size.height / 2)
        }
        .clipped()
        .allowsHitTesting(false)
    }

    private var watermarkCodes: [String] {
        let stamped = stamps.map(\.currencyCode)
        let flagships = ["GBP", "JPY", "THB", "EUR", "USD", "VND", "CHF", "AUD"]
        let combined = stamped.isEmpty ? flagships : stamped + flagships
        return combined
    }

    private var foldCrease: some View {
        VStack(spacing: 0) {
            Spacer()
                .frame(height: aspect.bookletSize.height * aspect.waistRatio - 5)
            LinearGradient(
                colors: [
                    Color.clear,
                    Color.black.opacity(0.45),
                    Color.white.opacity(0.08),
                    Color.clear
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 10)
            Spacer()
        }
        .allowsHitTesting(false)
    }

    private var flagRibbon: some View {
        let visible = Array(stamps.prefix(aspect.flagLimit))
        let overflow = max(0, stamps.count - aspect.flagLimit)
        return VStack {
            Spacer()
                .frame(height: aspect.bookletSize.height * aspect.waistRatio - aspect.flagSize / 2 - 10)
            HStack(spacing: -5) {
                ForEach(visible) { stamp in
                    Text(stamp.flag)
                        .font(.system(size: aspect.flagSize * 0.78))
                        .frame(width: aspect.flagSize, height: aspect.flagSize)
                        .background(Circle().fill(Color(passportHex: "0D1322")))
                        .clipShape(Circle())
                        .overlay(Circle().stroke(Color(passportHex: "0A0E18"), lineWidth: 1.5))
                }
                if overflow > 0 {
                    Text("+\(overflow)")
                        .font(.system(size: 8, weight: .bold).monospacedDigit())
                        .foregroundColor(tier.foil)
                        .frame(width: aspect.flagSize, height: aspect.flagSize)
                        .background(Circle().fill(Color(passportHex: "1A2030")))
                        .overlay(Circle().stroke(Color(passportHex: "0A0E18"), lineWidth: 1.5))
                }
            }
            Spacer()
        }
        .allowsHitTesting(false)
    }
}
