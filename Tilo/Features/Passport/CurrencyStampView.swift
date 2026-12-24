//
//  CurrencyStampView.swift
//  Tilo
//
//  Dual-tone collectible currency stamps and editorial stamp cards.
//  No nested glassEffect.
//

import SwiftUI

enum CurrencyStampPresentation: Equatable {
    case collected
    case ghost
    case share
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

    private var resolvedRegion: String {
        regionCode ?? CurrencyPassportRegion.code(for: currencyCode)
    }

    private var height: CGFloat {
        width / appearance.silhouette.aspectRatio
    }

    private var ink: Color {
        presentation == .ghost ? palette.ink.opacity(0.28) : palette.ink
    }

    private var secondary: Color {
        presentation == .ghost ? palette.secondary.opacity(0.28) : palette.secondary
    }

    private var foil: Color {
        presentation == .ghost ? palette.foil.opacity(0.28) : palette.foil
    }

    private var tilt: Double {
        guard appliesTilt, presentation != .ghost else { return 0 }
        return appearance.tiltDegrees
    }

    private var scale: CGFloat { width / 132 }

    var body: some View {
        ZStack {
            silhouette
            stampContents
        }
        .rotationEffect(.degrees(tilt))
        .frame(width: width, height: height)
        .scaleEffect(unlockScale)
        .opacity(unlockOpacity)
        .onAppear {
            playUnlockIfNeeded()
        }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var silhouette: some View {
        let fillOpacity: Double = appearance.silhouette == .perforatedPostage ? 0.09 : 0.055
        let fill = ink.opacity(presentation == .ghost ? 0.04 : fillOpacity)

        switch appearance.silhouette {
        case .stadiumOval:
            Capsule()
                .fill(fill)
                .overlay(Capsule().stroke(ink, lineWidth: 1.75 * scale))
                .overlay(
                    Capsule()
                        .stroke(secondary, lineWidth: 0.75 * scale)
                        .padding(4.5 * scale)
                )
        case .roundedRect:
            RoundedRectangle(cornerRadius: 12 * scale, style: .continuous)
                .fill(fill)
                .overlay(
                    RoundedRectangle(cornerRadius: 12 * scale, style: .continuous)
                        .stroke(ink, lineWidth: 1.75 * scale)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 9 * scale, style: .continuous)
                        .stroke(secondary, lineWidth: 0.75 * scale)
                        .padding(4 * scale)
                )
                .overlay(notchedCornerDots)
        case .circleSeal:
            Circle()
                .fill(fill)
                .overlay(Circle().stroke(ink, lineWidth: 1.75 * scale))
                .overlay(
                    Circle()
                        .stroke(secondary, style: StrokeStyle(lineWidth: 0.75 * scale, dash: [3 * scale, 2.5 * scale]))
                        .padding(5 * scale)
                )
                .overlay(cardinalTicks)
        case .roundedHexagon:
            RoundedHexagon(cornerRadius: 6 * scale)
                .fill(fill)
                .overlay(
                    RoundedHexagon(cornerRadius: 6 * scale)
                        .stroke(ink, lineWidth: 1.75 * scale)
                )
                .overlay(
                    RoundedHexagon(cornerRadius: 5 * scale)
                        .stroke(secondary, lineWidth: 0.75 * scale)
                        .padding(4.5 * scale)
                )
        case .perforatedPostage:
            PerforatedStampShape(toothRadius: 3 * scale, spacing: 9 * scale)
                .fill(fill)
                .overlay(
                    PerforatedStampShape(toothRadius: 3 * scale, spacing: 9 * scale)
                        .stroke(ink, lineWidth: 1.25 * scale)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 3 * scale, style: .continuous)
                        .stroke(secondary, lineWidth: 0.75 * scale)
                        .padding(5.5 * scale)
                )
        }
    }

    private var stampContents: some View {
        let flankWidth = 20 * scale
        return VStack(spacing: 3 * scale) {
            Text(currencyCode)
                .font(.system(size: 12 * scale, weight: .bold, design: .rounded))
                .tracking(1.6 * scale)
                .foregroundColor(ink)

            HStack(spacing: 4 * scale) {
                Text(resolvedRegion)
                    .font(.system(size: 9 * scale, weight: .semibold))
                    .foregroundColor(secondary)
                    .frame(width: flankWidth, alignment: .leading)

                Text(resolvedSymbol)
                    .font(.system(size: 28 * scale, weight: .medium))
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [foil, ink],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(maxWidth: .infinity)

                TiloMicroMark(color: secondary.opacity(0.85))
                    .frame(width: 9 * scale, height: 9 * scale)
                    .frame(width: flankWidth, alignment: .trailing)
            }
            .padding(.horizontal, (appearance.silhouette == .circleSeal ? 14 : 10) * scale)

            if let stampedAt {
                Text(CurrencyPassportFormat.microStampDate(stampedAt))
                    .font(.system(size: 8.5 * scale, weight: .semibold).monospacedDigit())
                    .tracking(1.0 * scale)
                    .foregroundColor(secondary.opacity(0.88))
            }
        }
        .padding(.vertical, 8 * scale)
    }

    private var notchedCornerDots: some View {
        GeometryReader { geometry in
            let inset: CGFloat = 7 * scale
            let positions = [
                CGPoint(x: inset, y: inset),
                CGPoint(x: geometry.size.width - inset, y: inset),
                CGPoint(x: inset, y: geometry.size.height - inset),
                CGPoint(x: geometry.size.width - inset, y: geometry.size.height - inset)
            ]
            ForEach(Array(positions.enumerated()), id: \.offset) { _, point in
                Circle()
                    .fill(secondary)
                    .frame(width: 2.4 * scale, height: 2.4 * scale)
                    .position(point)
            }
        }
        .allowsHitTesting(false)
    }

    private var cardinalTicks: some View {
        GeometryReader { geometry in
            Circle()
                .fill(secondary)
                .frame(width: 3 * scale, height: 3 * scale)
                .position(x: 7 * scale, y: geometry.size.height / 2)
            Circle()
                .fill(secondary)
                .frame(width: 3 * scale, height: 3 * scale)
                .position(x: geometry.size.width - 7 * scale, y: geometry.size.height / 2)
        }
        .allowsHitTesting(false)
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

    private var gridCell: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                HStack(spacing: 6) {
                    Circle()
                        .fill(stamp.palette.ink)
                        .frame(width: 6, height: 6)
                    Text(stamp.regionCode)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(PassportTheme.secondaryText)
                }
                Spacer()
                Text("×\(stamp.conversionCount)")
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundColor(PassportTheme.tertiaryText)
            }

            stampStage(width: 118)
                .frame(maxWidth: .infinity)
                .frame(height: 106)

            VStack(alignment: .leading, spacing: 3) {
                Text(stamp.currencyName)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(PassportTheme.primaryText)
                    .lineLimit(1)
                Text(CurrencyPassportFormat.metadataDateRate(date: stamp.firstStampedAt, rate: stamp.rateWhenStamped))
                    .font(.system(size: 12).monospacedDigit())
                    .foregroundColor(PassportTheme.secondaryText)
                    .lineLimit(1)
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
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(PassportTheme.primaryText)
                Text("\(stamp.currencyCode) · \(stamp.regionCode) · ×\(stamp.conversionCount)")
                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                    .foregroundColor(PassportTheme.secondaryText)
                Text(CurrencyPassportFormat.metadataDateRate(date: stamp.firstStampedAt, rate: stamp.rateWhenStamped))
                    .font(.system(size: 12).monospacedDigit())
                    .foregroundColor(PassportTheme.tertiaryText)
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
        .shadow(color: stamp.palette.ink.opacity(0.14), radius: 12, x: 0, y: 0)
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
                                stamp.palette.ink.opacity(0.26),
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
        let rate = CurrencyPassportFormat.compactRate(stamp.rateWhenStamped)
        let conversions = stamp.conversionCount == 1 ? "1 conversion" : "\(stamp.conversionCount) conversions"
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

/// Compact overlapping mini-seal outlines for the Settings entry card.
struct CurrencyPassportMiniSeals: View {
    var codes: [String]

    var body: some View {
        let shown = Array(codes.prefix(3))
        ZStack(alignment: .leading) {
            if shown.isEmpty {
                miniSeal(code: "GBP", offset: 0)
                miniSeal(code: "EUR", offset: 10)
                miniSeal(code: "JPY", offset: 20)
            } else {
                ForEach(Array(shown.enumerated()), id: \.offset) { index, code in
                    miniSeal(code: code, offset: CGFloat(index) * 10)
                }
            }
        }
        .frame(width: 44, height: 28, alignment: .leading)
        .accessibilityHidden(true)
    }

    private func miniSeal(code: String, offset: CGFloat) -> some View {
        let appearance = CurrencyStampHash.appearance(for: code)
        let fill = PassportTheme.cover
        let stroke = CurrencyStampPalette.forCurrency(code).ink.opacity(0.85)
        return Group {
            switch appearance.silhouette {
            case .stadiumOval:
                Capsule()
                    .fill(fill)
                    .overlay(Capsule().stroke(stroke, lineWidth: 1))
            case .roundedRect:
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(fill)
                    .overlay(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .stroke(stroke, lineWidth: 1)
                    )
            case .circleSeal:
                Circle()
                    .fill(fill)
                    .overlay(Circle().stroke(stroke, lineWidth: 1))
            case .roundedHexagon:
                RoundedHexagon(cornerRadius: 2)
                    .fill(fill)
                    .overlay(
                        RoundedHexagon(cornerRadius: 2)
                            .stroke(stroke, lineWidth: 1)
                    )
            case .perforatedPostage:
                PerforatedStampShape(toothRadius: 1.4, spacing: 4)
                    .fill(fill)
                    .overlay(
                        PerforatedStampShape(toothRadius: 1.4, spacing: 4)
                            .stroke(stroke, lineWidth: 1)
                    )
            }
        }
        .frame(width: 22, height: 16)
        .offset(x: offset)
    }
}

// MARK: - Liquid Glass buttons

struct PassportGlassPrimaryChrome: View {
    let title: String
    var systemImage: String? = nil
    var tintColor: Color? = nil
    var tintOpacity: Double = 0.28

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
            Color.clear
                .glassEffect(
                    tintColor.map { .regular.tint($0.opacity(tintOpacity)).interactive() }
                        ?? .regular.interactive(),
                    in: .capsule
                )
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
