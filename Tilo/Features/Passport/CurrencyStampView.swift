//
//  CurrencyStampView.swift
//  Tilo
//
//  3D jewel-enamel collectible medallions, recessed ghost sockets, and
//  editorial stamp cards. No nested glassEffect. No glass inside stamps.
//

import SwiftUI

enum CurrencyStampPresentation: Equatable {
    case collected
    case ghost
    case share
}

struct StampSilhouetteShape: Shape {
    var silhouette: CurrencyStampSilhouette
    var scale: CGFloat = 1

    func path(in rect: CGRect) -> Path {
        switch silhouette {
        case .stadiumOval:
            return Capsule().path(in: rect)
        case .roundedRect:
            return RoundedRectangle(cornerRadius: 12 * scale, style: .continuous).path(in: rect)
        case .circleSeal:
            return Circle().path(in: rect)
        case .roundedHexagon:
            return RoundedHexagon(cornerRadius: 6 * scale).path(in: rect)
        case .perforatedPostage:
            return PerforatedStampShape(toothRadius: 3 * scale, spacing: 9 * scale).path(in: rect)
        }
    }
}

struct CurrencyStampView: View {
    let currencyCode: String
    var symbol: String? = nil
    var regionCode: String? = nil
    var stampedAt: Date? = nil
    var width: CGFloat = 132
    var presentation: CurrencyStampPresentation = .collected
    var appliesTilt: Bool = true
    var showsUnlockAnimation: Bool = false
    var specularShift: CGSize = .zero

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var unlockScale: CGFloat = 1
    @State private var unlockOpacity: Double = 1

    private var appearance: CurrencyStampAppearance {
        CurrencyStampHash.appearance(for: currencyCode)
    }

    private var palette: CurrencyStampPalette {
        CurrencyStampPalette.forCurrency(currencyCode)
    }

    private var resolvedSymbol: String {
        symbol ?? BanknoteCatalog.currencySymbol(for: currencyCode)
    }

    private var height: CGFloat {
        width / appearance.silhouette.aspectRatio
    }

    private var tilt: Double {
        guard appliesTilt, presentation != .ghost else { return 0 }
        return appearance.tiltDegrees
    }

    private var scale: CGFloat { width / 132 }

    private var bezelWidth: CGFloat {
        min(6.5, max(3.0, width * 0.036))
    }

    private var silhouette: StampSilhouetteShape {
        StampSilhouetteShape(silhouette: appearance.silhouette, scale: scale)
    }

    private var innerSilhouette: AnyShape {
        if appearance.silhouette == .perforatedPostage {
            return AnyShape(RoundedRectangle(cornerRadius: 6 * scale, style: .continuous))
        }
        return AnyShape(silhouette)
    }

    var body: some View {
        ZStack {
            if presentation == .ghost {
                ghostBody
            } else {
                enamelBody
            }
        }
        .rotationEffect(.degrees(tilt))
        .frame(width: width, height: height)
        .shadow(color: presentation == .ghost ? .clear : palette.glow.opacity(0.28), radius: 10, x: 0, y: 5)
        .shadow(color: presentation == .ghost ? .clear : Color.black.opacity(0.45), radius: 4, x: 0, y: 2)
        .scaleEffect(unlockScale)
        .opacity(unlockOpacity)
        .onAppear {
            playUnlockIfNeeded()
        }
        .accessibilityHidden(true)
    }

    private var enamelBody: some View {
        ZStack {
            silhouette
                .fill(
                    LinearGradient(
                        colors: [palette.bezelLight, palette.foil, palette.bezelDark],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            silhouette
                .stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.45), Color.black.opacity(0.45)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.75
                )

            enamelFace
                .padding(bezelWidth)
        }
    }

    private var enamelFace: some View {
        ZStack {
            innerSilhouette
                .fill(
                    LinearGradient(
                        colors: [palette.enamelTop, palette.enamelBottom],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            innerSilhouette
                .fill(
                    RadialGradient(
                        colors: [Color.white.opacity(0.16), Color.clear],
                        center: UnitPoint(x: 0.28, y: 0.22),
                        startRadius: 2,
                        endRadius: width * 0.55
                    )
                )
            innerSilhouette
                .stroke(Color.black.opacity(0.35), lineWidth: 1.1)

            specularSheen
            microRing
            StampMicroMotif(currencyCode: currencyCode, color: Color.white.opacity(0.16))
                .padding(width * 0.12)
            stampContents
        }
        .clipShape(innerSilhouette)
    }

    private var specularSheen: some View {
        Rectangle()
            .fill(
                LinearGradient(
                    colors: [Color.white.opacity(0.26), Color.white.opacity(0.0)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .mask(
                Ellipse()
                    .fill(Color.white)
                    .frame(width: width * 0.72, height: height * 0.42)
                    .offset(x: -width * 0.08 + specularShift.width * 0.12, y: -height * 0.22 + specularShift.height * 0.12)
            )
            .allowsHitTesting(false)
    }

    private var microRing: some View {
        innerSilhouette
            .stroke(
                Color.white.opacity(0.28),
                style: StrokeStyle(lineWidth: 0.75, dash: [2.4 * scale, 2.2 * scale])
            )
            .padding(5 * scale)
            .allowsHitTesting(false)
    }

    private var ghostBody: some View {
        ZStack {
            silhouette
                .fill(PassportTheme.socket)
            silhouette
                .stroke(Color.white.opacity(0.16), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
            stampContents
                .opacity(0.28)
        }
    }

    private var stampContents: some View {
        VStack(spacing: 2 * scale) {
            Text(resolvedSymbol)
                .font(.system(size: 22 * scale, weight: .semibold))
                .minimumScaleFactor(0.7)
                .lineLimit(1)
                .foregroundStyle(Color.white)
                .shadow(color: Color.black.opacity(0.45), radius: 0, x: 0, y: 1)

            Text(currencyCode)
                .font(.system(size: 13 * scale, weight: .bold, design: .rounded))
                .tracking(1.4 * scale)
                .foregroundStyle(palette.foil)
                .shadow(color: Color.black.opacity(0.45), radius: 0, x: 0, y: 1)

            if let stampedAt {
                Text(CurrencyPassportFormat.microStampDate(stampedAt))
                    .font(.system(size: 8 * scale, weight: .semibold).monospacedDigit())
                    .tracking(0.8 * scale)
                    .foregroundStyle(Color.white.opacity(0.82))
                    .shadow(color: Color.black.opacity(0.45), radius: 0, x: 0, y: 1)
            }
        }
        .padding(.horizontal, 8 * scale)
        .padding(.vertical, 6 * scale)
    }

    private func playUnlockIfNeeded() {
        guard showsUnlockAnimation else { return }
        if reduceMotion {
            unlockScale = 1
            unlockOpacity = 0
            withAnimation(.easeOut(duration: 0.2)) {
                unlockOpacity = 1
            }
        } else {
            unlockScale = 1.14
            unlockOpacity = 0
            withAnimation(.spring(response: 0.42, dampingFraction: 0.78)) {
                unlockScale = 1
                unlockOpacity = 1
            }
        }
    }
}

struct StampMicroMotif: View {
    let currencyCode: String
    var color: Color

    var body: some View {
        Canvas { context, size in
            let rect = CGRect(origin: .zero, size: size)
            let u = min(size.width, size.height) / 100
            var path = Path()
            let code = currencyCode.uppercased()
            switch code {
            case "JPY":
                path.addArc(center: CGPoint(x: rect.midX, y: rect.midY + 6 * u), radius: 28 * u, startAngle: .degrees(200), endAngle: .degrees(-20), clockwise: false)
                path.move(to: CGPoint(x: rect.midX - 16 * u, y: rect.midY + 10 * u))
                path.addLine(to: CGPoint(x: rect.midX + 16 * u, y: rect.midY + 10 * u))
            case "GBP":
                for index in 0..<8 {
                    let inset = CGFloat(index) * 3.2 * u
                    path.addEllipse(in: rect.insetBy(dx: 10 * u + inset, dy: 12 * u + inset * 0.7))
                }
            case "THB":
                path.addArc(center: CGPoint(x: rect.midX, y: rect.midY + 4 * u), radius: 14 * u, startAngle: .degrees(200), endAngle: .degrees(-20), clockwise: false)
                path.addArc(center: CGPoint(x: rect.midX - 10 * u, y: rect.midY + 2 * u), radius: 10 * u, startAngle: .degrees(210), endAngle: .degrees(20), clockwise: false)
                path.addArc(center: CGPoint(x: rect.midX + 10 * u, y: rect.midY + 2 * u), radius: 10 * u, startAngle: .degrees(160), endAngle: .degrees(-30), clockwise: false)
            case "EUR":
                for index in 0..<12 {
                    let angle = Double(index) / 12 * .pi * 2 - .pi / 2
                    let point = CGPoint(
                        x: rect.midX + CGFloat(cos(angle)) * 32 * u,
                        y: rect.midY + CGFloat(sin(angle)) * 32 * u
                    )
                    path.addEllipse(in: CGRect(x: point.x - 1.4 * u, y: point.y - 1.4 * u, width: 2.8 * u, height: 2.8 * u))
                }
            case "USD":
                path.addArc(center: CGPoint(x: rect.midX, y: rect.midY), radius: 30 * u, startAngle: .degrees(200), endAngle: .degrees(-20), clockwise: false)
            case "CHF":
                let arm: CGFloat = 11 * u
                path.addRect(CGRect(x: rect.midX - 3 * u, y: rect.midY - arm, width: 6 * u, height: arm * 2))
                path.addRect(CGRect(x: rect.midX - arm, y: rect.midY - 3 * u, width: arm * 2, height: 6 * u))
            case "AED":
                path.addArc(center: CGPoint(x: rect.midX + 4 * u, y: rect.midY), radius: 14 * u, startAngle: .degrees(40), endAngle: .degrees(320), clockwise: false)
            case "SGD":
                for index in 0..<5 {
                    let angle = Double(index) / 5 * .pi * 2 - .pi / 2
                    let point = CGPoint(
                        x: rect.midX + CGFloat(cos(angle)) * 12 * u,
                        y: rect.midY + CGFloat(sin(angle)) * 12 * u
                    )
                    path.addEllipse(in: CGRect(x: point.x - 4 * u, y: point.y - 4 * u, width: 8 * u, height: 8 * u))
                }
            case "AUD":
                let stars = [(-10.0, -8.0), (8.0, -10.0), (12.0, 4.0), (-2.0, 10.0)]
                for star in stars {
                    path.addEllipse(in: CGRect(x: rect.midX + CGFloat(star.0) * u, y: rect.midY + CGFloat(star.1) * u, width: 3.4 * u, height: 3.4 * u))
                }
            case "KRW":
                path.addEllipse(in: CGRect(x: rect.midX - 12 * u, y: rect.midY - 12 * u, width: 24 * u, height: 24 * u))
                path.move(to: CGPoint(x: rect.midX - 16 * u, y: rect.midY - 16 * u))
                path.addLine(to: CGPoint(x: rect.midX - 8 * u, y: rect.midY - 16 * u))
                path.move(to: CGPoint(x: rect.midX + 8 * u, y: rect.midY + 16 * u))
                path.addLine(to: CGPoint(x: rect.midX + 16 * u, y: rect.midY + 16 * u))
            case "VND":
                addStar(to: &path, center: CGPoint(x: rect.midX, y: rect.midY), radius: 13 * u)
            case "CAD":
                path.move(to: CGPoint(x: rect.midX, y: rect.midY - 14 * u))
                path.addLine(to: CGPoint(x: rect.midX + 12 * u, y: rect.midY))
                path.addLine(to: CGPoint(x: rect.midX, y: rect.midY + 14 * u))
                path.addLine(to: CGPoint(x: rect.midX - 12 * u, y: rect.midY))
                path.closeSubpath()
            case "MXN":
                for index in 0..<10 {
                    let angle = Double(index) / 10 * .pi * 2
                    path.move(to: CGPoint(x: rect.midX + CGFloat(cos(angle)) * 8 * u, y: rect.midY + CGFloat(sin(angle)) * 8 * u))
                    path.addLine(to: CGPoint(x: rect.midX + CGFloat(cos(angle)) * 16 * u, y: rect.midY + CGFloat(sin(angle)) * 16 * u))
                }
            default:
                path.addEllipse(in: rect.insetBy(dx: 12 * u, dy: 14 * u))
                path.addEllipse(in: rect.insetBy(dx: 18 * u, dy: 20 * u))
            }
            context.stroke(path, with: .color(color), lineWidth: max(0.8, u))
            if ["EUR", "CHF", "SGD", "AUD", "VND", "CAD"].contains(code) {
                context.fill(path, with: .color(color.opacity(0.35)))
            }
        }
        .allowsHitTesting(false)
    }

    private func addStar(to path: inout Path, center: CGPoint, radius: CGFloat) {
        let points = (0..<10).map { index -> CGPoint in
            let angle = Double(index) * .pi / 5 - .pi / 2
            let length = index.isMultiple(of: 2) ? radius : radius * 0.42
            return CGPoint(
                x: center.x + CGFloat(cos(angle)) * length,
                y: center.y + CGFloat(sin(angle)) * length
            )
        }
        path.move(to: points[0])
        for point in points.dropFirst() {
            path.addLine(to: point)
        }
        path.closeSubpath()
    }
}

struct GhostedStampSocketView: View {
    let currencyCode: String
    var width: CGFloat = 118
    var onTap: () -> Void

    private var appearance: CurrencyStampAppearance {
        CurrencyStampHash.appearance(for: currencyCode)
    }

    private var height: CGFloat {
        width / appearance.silhouette.aspectRatio
    }

    private var silhouette: StampSilhouetteShape {
        StampSilhouetteShape(silhouette: appearance.silhouette, scale: width / 132)
    }

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 10) {
                ZStack(alignment: .topTrailing) {
                    ZStack {
                        silhouette
                            .fill(PassportTheme.socket)
                            .overlay(
                                silhouette
                                    .stroke(Color.black.opacity(0.55), lineWidth: 3)
                                    .blur(radius: 1.2)
                                    .offset(x: -0.6, y: -0.6)
                                    .mask(silhouette)
                            )
                            .overlay(
                                silhouette
                                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
                                    .offset(x: 0.6, y: 0.8)
                                    .mask(silhouette)
                            )
                        silhouette
                            .stroke(Color.white.opacity(0.16), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        VStack(spacing: 3) {
                            Text(BanknoteCatalog.currencySymbol(for: currencyCode))
                                .font(.system(size: 20, weight: .semibold))
                            Text(currencyCode)
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                                .tracking(1.2)
                        }
                        .foregroundStyle(Color.white.opacity(0.28))
                    }
                    .frame(width: width, height: height)

                    Text("+")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.white.opacity(0.55))
                        .frame(width: 18, height: 18)
                        .background(Circle().fill(Color.white.opacity(0.08)))
                        .offset(x: 4, y: -4)
                }

                Text(BanknoteCatalog.currency(for: currencyCode).name)
                    .font(.caption.weight(.semibold))
                    .foregroundColor(PassportTheme.secondaryText)
                    .lineLimit(1)
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(PassportTheme.card)
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.5)
                    )
            )
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(TiloPressableButtonStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("\(currencyCode), next to collect")
        .accessibilityHint("Double tap to log a past trip or convert now")
    }
}

struct CurrencyStampCell: View {
    let stamp: CurrencyStamp
    var isNewlyUnlocked: Bool = false
    var onTap: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var unlockHapticTick = 0

    var body: some View {
        Button(action: onTap) {
            if dynamicTypeSize.isAccessibilitySize {
                accessibilityRow
            } else {
                gridCell
            }
        }
        .buttonStyle(TiloPressableButtonStyle())
        .sensoryFeedback(.impact(weight: .medium, intensity: 0.75), trigger: unlockHapticTick)
        .onAppear {
            if isNewlyUnlocked {
                unlockHapticTick += 1
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityHint("Double tap to view stamp details")
    }

    private var caption: String {
        if stamp.isBackfilled && stamp.rateWhenStamped == 0 {
            return CurrencyPassportFormat.longDate(stamp.firstStampedAt)
        }
        return CurrencyPassportFormat.metadataDateRate(date: stamp.firstStampedAt, rate: stamp.rateWhenStamped)
    }

    private var gridCell: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(stamp.palette.enamelTop)
                        .frame(width: 6, height: 6)
                    Text(stamp.travelRegion.rawValue)
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(PassportTheme.secondaryText)
                        .lineLimit(1)
                }
                Spacer()
                Text("×\(stamp.conversionCount)")
                    .font(.caption2.monospacedDigit())
                    .foregroundColor(PassportTheme.tertiaryText)
            }

            stampStage(width: 118)
                .frame(maxWidth: .infinity)
                .frame(height: 106)

            VStack(alignment: .leading, spacing: 3) {
                Text(stamp.currencyName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(PassportTheme.primaryText)
                    .lineLimit(1)
                Text(caption)
                    .font(.caption.monospacedDigit())
                    .foregroundColor(PassportTheme.secondaryText)
                    .lineLimit(1)
                if let note = stamp.tripNote {
                    Text(note)
                        .font(.caption2)
                        .foregroundColor(PassportTheme.gold.opacity(0.85))
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .background(editorialCardBackground)
        .frame(maxWidth: .infinity)
        .frame(minWidth: 44, minHeight: 44)
        .contentShape(Rectangle())
    }

    private var accessibilityRow: some View {
        HStack(spacing: 14) {
            stampStage(width: 88)

            VStack(alignment: .leading, spacing: 4) {
                Text(stamp.currencyName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(PassportTheme.primaryText)
                Text("\(stamp.currencyCode) · \(stamp.travelRegion.rawValue) · ×\(stamp.conversionCount)")
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundColor(PassportTheme.secondaryText)
                Text(caption)
                    .font(.caption.monospacedDigit())
                    .foregroundColor(PassportTheme.tertiaryText)
                if let note = stamp.tripNote {
                    Text(note)
                        .font(.caption)
                        .foregroundColor(PassportTheme.gold.opacity(0.85))
                }
            }

            Spacer(minLength: 0)
        }
        .padding(14)
        .background(editorialCardBackground)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }

    private func stampStage(width: CGFloat) -> some View {
        CurrencyStampView(
            currencyCode: stamp.currencyCode,
            symbol: stamp.symbol,
            regionCode: stamp.regionCode,
            stampedAt: stamp.firstStampedAt,
            width: width,
            showsUnlockAnimation: isNewlyUnlocked
        )
    }

    private var editorialCardBackground: some View {
        RoundedRectangle(cornerRadius: 20, style: .continuous)
            .fill(PassportTheme.card)
            .overlay(
                RadialGradient(
                    colors: [stamp.palette.wash.opacity(0.28), Color.clear],
                    center: .topLeading,
                    startRadius: 4,
                    endRadius: 140
                )
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                stamp.palette.enamelTop.opacity(0.26),
                                Color.white.opacity(0.06)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.75
                    )
            )
    }

    private var accessibilityLabel: String {
        let date = CurrencyPassportFormat.longMonthDate(stamp.firstStampedAt)
        let conversions = stamp.conversionCount == 1 ? "1 conversion" : "\(stamp.conversionCount) conversions"
        if stamp.isBackfilled && stamp.rateWhenStamped == 0 {
            return "\(stamp.currencyName), \(stamp.currencyCode), \(stamp.countryName), logged \(date), \(conversions)"
        }
        let rate = CurrencyPassportFormat.compactRate(stamp.rateWhenStamped)
        return "\(stamp.currencyName), \(stamp.currencyCode), \(stamp.countryName), stamped \(date) at \(rate), \(conversions)"
    }
}

struct TiloMicroMark: View {
    var color: Color

    var body: some View {
        Image("SplashLogo")
            .resizable()
            .renderingMode(.template)
            .scaledToFit()
            .foregroundColor(color)
            .accessibilityHidden(true)
    }
}

// MARK: - Liquid Glass buttons

struct PassportGlassPrimaryChrome: View {
    let title: String
    var systemImage: String? = nil
    var tintColor: Color? = nil
    var tintOpacity: Double = 0.28

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        HStack(spacing: 8) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.subheadline.weight(.semibold))
            }
            Text(title)
                .font(.body.weight(.semibold))
        }
        .foregroundStyle(PassportTheme.primaryText)
        .frame(maxWidth: .infinity)
        .frame(minHeight: 50)
        .padding(.horizontal, 20)
        .background {
            if reduceTransparency {
                Capsule()
                    .fill(Color.white.opacity(0.12))
            } else {
                Color.clear
                    .glassEffect(
                        tintColor.map { .regular.tint($0.opacity(tintOpacity)).interactive() }
                            ?? .regular.interactive(),
                        in: .capsule
                    )
            }
        }
        .overlay(
            Capsule()
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            (tintColor ?? .white).opacity(0.32),
                            Color.white.opacity(0.08)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 0.75
                )
        )
    }
}

struct PassportGlassPrimaryButton: View {
    let title: String
    var systemImage: String? = nil
    var tintColor: Color? = nil
    var tintOpacity: Double = 0.28
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            PassportGlassPrimaryChrome(
                title: title,
                systemImage: systemImage,
                tintColor: tintColor,
                tintOpacity: tintOpacity
            )
        }
        .buttonStyle(TiloPressableButtonStyle())
    }
}

struct PassportLuminousPrimaryButton: View {
    let title: String
    var systemImage: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.body.weight(.bold))
                }
                Text(title)
                    .font(.body.weight(.bold))
            }
            .foregroundStyle(PassportTheme.luminousInk)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(Capsule().fill(Color.white))
        }
        .buttonStyle(TiloPressableButtonStyle())
        .accessibilityAddTraits(.isButton)
    }
}

struct PassportGlassCircleButton: View {
    let systemName: String
    var isEnabled: Bool = true
    let label: String
    var hint: String = ""
    let action: () -> Void

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(PassportTheme.primaryText)
                .frame(width: 44, height: 44)
                .background {
                    if reduceTransparency {
                        Circle().fill(Color.white.opacity(0.12))
                    } else {
                        Color.clear
                            .glassEffect(.regular.interactive(), in: .circle)
                    }
                }
                .contentShape(Circle())
        }
        .buttonStyle(TiloPressableButtonStyle())
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.4)
        .accessibilityLabel(label)
        .accessibilityHint(hint)
    }
}

// MARK: - Shapes

struct RoundedHexagon: Shape {
    var cornerRadius: CGFloat = 6

    func path(in rect: CGRect) -> Path {
        let inset = min(rect.width, rect.height) * 0.02
        let bounds = rect.insetBy(dx: inset, dy: inset)
        let points = hexagonPoints(in: bounds)
        return roundedPolygon(points: points, radius: min(cornerRadius, min(bounds.width, bounds.height) / 6))
    }

    private func hexagonPoints(in rect: CGRect) -> [CGPoint] {
        let cx = rect.midX
        let cy = rect.midY
        let rx = rect.width / 2
        let ry = rect.height / 2
        return (0..<6).map { index in
            let angle = CGFloat(index) * .pi / 3
            return CGPoint(x: cx + rx * cos(angle), y: cy + ry * sin(angle))
        }
    }

    private func roundedPolygon(points: [CGPoint], radius: CGFloat) -> Path {
        var path = Path()
        guard points.count >= 3 else { return path }

        let count = points.count
        for index in 0..<count {
            let previous = points[(index - 1 + count) % count]
            let current = points[index]
            let next = points[(index + 1) % count]

            let toCurrent = CGVector(dx: current.x - previous.x, dy: current.y - previous.y)
            let toNext = CGVector(dx: next.x - current.x, dy: next.y - current.y)
            let prevLength = max(hypot(toCurrent.dx, toCurrent.dy), 0.001)
            let nextLength = max(hypot(toNext.dx, toNext.dy), 0.001)
            let radiusClamped = min(radius, prevLength / 2, nextLength / 2)

            let start = CGPoint(
                x: current.x - toCurrent.dx / prevLength * radiusClamped,
                y: current.y - toCurrent.dy / prevLength * radiusClamped
            )
            let end = CGPoint(
                x: current.x + toNext.dx / nextLength * radiusClamped,
                y: current.y + toNext.dy / nextLength * radiusClamped
            )

            if index == 0 {
                path.move(to: start)
            } else {
                path.addLine(to: start)
            }
            path.addQuadCurve(to: end, control: current)
        }
        path.closeSubpath()
        return path
    }
}

struct PerforatedStampShape: Shape {
    var toothRadius: CGFloat = 3
    var spacing: CGFloat = 9

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let radius = min(toothRadius, min(rect.width, rect.height) / 6)
        let corners = [
            CGPoint(x: rect.minX, y: rect.minY),
            CGPoint(x: rect.maxX, y: rect.minY),
            CGPoint(x: rect.maxX, y: rect.maxY),
            CGPoint(x: rect.minX, y: rect.maxY)
        ]

        path.move(to: corners[0])
        for index in 0..<corners.count {
            let start = corners[index]
            let end = corners[(index + 1) % corners.count]
            addPerforatedEdge(to: &path, from: start, to: end, radius: radius)
        }
        path.closeSubpath()
        return path
    }

    /// Walks one edge clockwise, leaving square corners and cutting inward semicircle notches.
    private func addPerforatedEdge(to path: inout Path, from start: CGPoint, to end: CGPoint, radius: CGFloat) {
        let dx = end.x - start.x
        let dy = end.y - start.y
        let length = max(hypot(dx, dy), 0.001)
        let ux = dx / length
        let uy = dy / length
        let cornerInset = radius
        let usable = max(length - cornerInset * 2, radius * 2)
        let pitch = max(spacing, radius * 2 + 0.5)
        let count = max(Int((usable / pitch).rounded(.down)), 1)
        let gap = usable / CGFloat(count)

        for index in 0..<count {
            let centreDistance = cornerInset + gap * (CGFloat(index) + 0.5)
            let centre = CGPoint(
                x: start.x + ux * centreDistance,
                y: start.y + uy * centreDistance
            )
            let notchStart = CGPoint(x: centre.x - ux * radius, y: centre.y - uy * radius)
            let notchEnd = CGPoint(x: centre.x + ux * radius, y: centre.y + uy * radius)
            path.addLine(to: notchStart)

            let startAngle = Angle(radians: Double(atan2(notchStart.y - centre.y, notchStart.x - centre.x)))
            let endAngle = Angle(radians: Double(atan2(notchEnd.y - centre.y, notchEnd.x - centre.x)))
            // SwiftUI Y-down: clockwise semicircles cut inward along a clockwise perimeter.
            path.addArc(
                center: centre,
                radius: radius,
                startAngle: startAngle,
                endAngle: endAngle,
                clockwise: true
            )
            path.addLine(to: notchEnd)
        }

        path.addLine(to: end)
    }
}
