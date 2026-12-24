//
//  CurrencyStampView.swift
//  Tilo
//
//  Pure SwiftUI vector collectible currency stamps. No nested glassEffect.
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
    var width: CGFloat = 136
    var presentation: CurrencyStampPresentation = .collected
    var appliesTilt: Bool = true
    var showsUnlockAnimation: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var unlockScale: CGFloat = 1
    @State private var unlockOpacity: Double = 1

    private var appearance: CurrencyStampAppearance {
        CurrencyStampHash.appearance(for: currencyCode)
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
        presentation == .ghost ? Color.white.opacity(0.18) : appearance.inkColor
    }

    private var strokeWidth: CGFloat {
        presentation == .ghost ? 1.25 : 1.5
    }

    private var tilt: Double {
        guard appliesTilt, presentation != .ghost else { return 0 }
        return appearance.tiltDegrees
    }

    private var scale: CGFloat { width / 136 }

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
        let fill = presentation == .ghost ? Color.clear : ink.opacity(0.055)
        let stroke = ink.opacity(presentation == .ghost ? 1 : 0.92)

        switch appearance.silhouette {
        case .stadiumOval:
            Capsule()
                .fill(fill)
                .overlay(Capsule().stroke(stroke, lineWidth: strokeWidth))
        case .roundedRect:
            UnevenRoundedRectangle(
                cornerRadii: .init(topLeading: 14, bottomLeading: 10, bottomTrailing: 14, topTrailing: 10),
                style: .continuous
            )
            .fill(fill)
            .overlay(
                UnevenRoundedRectangle(
                    cornerRadii: .init(topLeading: 14, bottomLeading: 10, bottomTrailing: 14, topTrailing: 10),
                    style: .continuous
                )
                .stroke(stroke, lineWidth: strokeWidth)
            )
        case .circleSeal:
            Circle()
                .fill(fill)
                .overlay(Circle().stroke(stroke, lineWidth: strokeWidth))
                .overlay(
                    Circle()
                        .stroke(stroke, lineWidth: presentation == .ghost ? 0.75 : 0.75)
                        .padding(4.5)
                )
        case .roundedHexagon:
            RoundedHexagon(cornerRadius: 6)
                .fill(fill)
                .overlay(
                    RoundedHexagon(cornerRadius: 6)
                        .stroke(stroke, lineWidth: strokeWidth)
                )
        }
    }

    private var stampContents: some View {
        let contentInk = presentation == .ghost ? Color.white.opacity(0.18) : ink.opacity(0.92)
        let flankWidth = 18 * scale
        return VStack(spacing: 4 * scale) {
            Text(currencyCode)
                .font(.system(size: 13 * scale, weight: .bold, design: .rounded))
                .tracking(1.1 * scale)
                .foregroundColor(contentInk)

            HStack(spacing: 6 * scale) {
                Text(resolvedRegion)
                    .font(.system(size: 9 * scale, weight: .semibold))
                    .foregroundColor(contentInk)
                    .frame(width: flankWidth, alignment: .leading)

                Text(resolvedSymbol)
                    .font(.system(size: 28 * scale, weight: .light))
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                    .foregroundColor(contentInk)
                    .frame(maxWidth: .infinity)

                TiloMicroMark(color: contentInk)
                    .frame(width: 9 * scale, height: 9 * scale)
                    .frame(width: flankWidth, alignment: .trailing)
            }
            .padding(.horizontal, (appearance.silhouette == .circleSeal ? 16 : 12) * scale)
        }
        .padding(.vertical, 10 * scale)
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
            withAnimation(.spring(response: 0.34, dampingFraction: 0.86)) {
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
    @State private var tapTick = 0
    @State private var unlockHapticTick = 0

    var body: some View {
        Button {
            tapTick += 1
            onTap()
        } label: {
            if dynamicTypeSize.isAccessibilitySize {
                accessibilityRow
            } else {
                gridCell
            }
        }
        .buttonStyle(CurrencyStampPressStyle())
        .sensoryFeedback(.selection, trigger: tapTick)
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
        VStack(spacing: 8) {
            CurrencyStampView(
                currencyCode: stamp.currencyCode,
                symbol: stamp.symbol,
                regionCode: stamp.regionCode,
                width: 136,
                showsUnlockAnimation: isNewlyUnlocked
            )

            VStack(spacing: 2) {
                Text(stamp.currencyName)
                    .font(.footnote.weight(.medium))
                    .foregroundColor(.white.opacity(0.90))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)

                Text(CurrencyPassportFormat.metadataDateRate(date: stamp.firstStampedAt, rate: stamp.rateWhenStamped))
                    .font(.caption2.monospacedDigit())
                    .foregroundColor(.white.opacity(0.55))
            }
        }
        .frame(maxWidth: .infinity)
        .frame(minWidth: 44, minHeight: 44)
        .contentShape(Rectangle())
    }

    private var accessibilityRow: some View {
        HStack(spacing: 14) {
            CurrencyStampView(
                currencyCode: stamp.currencyCode,
                symbol: stamp.symbol,
                regionCode: stamp.regionCode,
                width: 88,
                showsUnlockAnimation: isNewlyUnlocked
            )

            VStack(alignment: .leading, spacing: 4) {
                Text(stamp.currencyName)
                    .font(.footnote.weight(.medium))
                    .foregroundColor(.white.opacity(0.90))
                Text("\(stamp.currencyCode) · \(stamp.regionCode)")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.white.opacity(0.7))
                Text(CurrencyPassportFormat.metadataDateRate(date: stamp.firstStampedAt, rate: stamp.rateWhenStamped))
                    .font(.caption2.monospacedDigit())
                    .foregroundColor(.white.opacity(0.55))
            }

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }

    private var accessibilityLabel: String {
        let date = CurrencyPassportFormat.longDate(stamp.firstStampedAt)
        let rate = CurrencyPassportFormat.detailRate(stamp.rateWhenStamped)
        return "\(stamp.currencyName), \(stamp.currencyCode), stamped \(date), rate \(rate)"
    }
}

private struct CurrencyStampPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect((reduceMotion || !configuration.isPressed) ? 1 : 0.96)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: configuration.isPressed)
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
        let fill = Color(red: 0.13, green: 0.05, blue: 0.26)
        let stroke = appearance.inkColor.opacity(0.85)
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
            }
        }
        .frame(width: 22, height: 16)
        .offset(x: offset)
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
        // Flat-top hexagon, slightly wider than tall.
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
