//
//  PaywallHeroStage.swift
//  Tilo
//
//  Guilloché backdrop, obsidian banknote, and titanium iPhone showcase frames.
//

import SwiftUI

struct PaywallHeroBackdrop: View {
    var body: some View {
        ZStack {
            Canvas { context, size in
                let centre = CGPoint(x: size.width / 2, y: size.height * 0.46)
                for index in 0..<7 {
                    let scale = 0.42 + CGFloat(index) * 0.11
                    let rect = CGRect(
                        x: centre.x - size.width * scale * 0.52,
                        y: centre.y - size.height * scale * 0.38,
                        width: size.width * scale * 1.04,
                        height: size.height * scale * 0.76
                    )
                    let opacity = 0.035 + Double(index) * 0.005
                    context.stroke(
                        Path(ellipseIn: rect),
                        with: .color(.white.opacity(min(opacity, 0.065))),
                        lineWidth: 0.75
                    )
                }
            }

            LinearGradient(
                colors: [Color.white.opacity(0.055), Color.clear],
                startPoint: .topLeading,
                endPoint: UnitPoint(x: 0.55, y: 0.55)
            )
            .mask(
                RadialGradient(
                    colors: [.white, .white.opacity(0.55), .clear],
                    center: .center,
                    startRadius: 20,
                    endRadius: 220
                )
            )
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct PaywallObsidianBanknote: View {
    var reduceMotion: Bool
    @State private var glintPhase: CGFloat = 0.35

    var body: some View {
        ZStack {
            banknoteBody
            medallion
        }
        .frame(width: 286, height: 168)
        .rotation3DEffect(
            .degrees(reduceMotion ? -5 : -7),
            axis: (x: 0.35, y: -0.65, z: 0.18),
            perspective: 0.55
        )
        .shadow(color: Color.black.opacity(0.85), radius: 28, x: 0, y: 18)
        .shadow(color: PaywallPalette.champagne.opacity(0.08), radius: 30, x: 0, y: 10)
        .accessibilityHidden(true)
        .onAppear {
            guard !reduceMotion else {
                glintPhase = 0.35
                return
            }
            glintPhase = 0
            withAnimation(.linear(duration: 5.5).repeatForever(autoreverses: false)) {
                glintPhase = 1
            }
        }
    }

    private var banknoteBody: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(hex: "#1D1D26"),
                            Color(hex: "#0E0E14"),
                            Color(hex: "#16161F"),
                            Color(hex: "#0A0A0F")
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            LinearGradient(
                colors: [.clear, Color.white.opacity(0.10), .clear],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

            Canvas { context, size in
                drawGuilloche(context: context, size: size)
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

            foilStrip

            markings
        }
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color(hex: "#F2DFB4").opacity(0.55),
                            Color(hex: "#A5ACBC").opacity(0.18),
                            Color.white.opacity(0.06),
                            PaywallPalette.champagne.opacity(0.28)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
    }

    private var foilStrip: some View {
        RoundedRectangle(cornerRadius: 2, style: .continuous)
            .fill(
                LinearGradient(
                    colors: [
                        Color(hex: "#E8C67A"),
                        Color(hex: "#5EEAD4"),
                        Color(hex: "#A78BFA"),
                        Color(hex: "#F5D0FE")
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .opacity(0.28)
            .blendMode(.screen)
            .frame(width: 5)
            .padding(.vertical, 18)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.trailing, 26)
    }

    private var markings: some View {
        VStack {
            HStack {
                Text("TILO PRO")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(2.0)
                    .foregroundColor(.white.opacity(0.68))
                Spacer()
                Text("SERIES 01 · ∞")
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .tracking(0.8)
                    .foregroundColor(.white.opacity(0.34))
            }
            Spacer()
            HStack {
                Text("£ · € · ¥ · $")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundColor(.white.opacity(0.30))
                Spacer()
                Text("LIFETIME")
                    .font(.system(size: 9, weight: .semibold))
                    .tracking(1.6)
                    .foregroundColor(PaywallPalette.champagne.opacity(0.55))
            }
        }
        .padding(16)
    }

    private var medallion: some View {
        ZStack {
            Canvas { context, size in
                let centre = CGPoint(x: size.width / 2, y: size.height / 2)
                for ring in 0..<5 {
                    let radius = 28 + CGFloat(ring) * 3.4
                    var path = Path()
                    for step in 0..<48 {
                        let angle = Double(step) / 48 * .pi * 2
                        let wobble = 1 + 0.08 * sin(angle * 8)
                        let point = CGPoint(
                            x: centre.x + CGFloat(cos(angle)) * radius * wobble,
                            y: centre.y + CGFloat(sin(angle)) * radius * wobble
                        )
                        if step == 0 {
                            path.move(to: point)
                        } else {
                            path.addLine(to: point)
                        }
                    }
                    path.closeSubpath()
                    context.stroke(path, with: .color(.white.opacity(0.11)), lineWidth: 0.6)
                }
            }
            .frame(width: 86, height: 86)

            Circle()
                .fill(
                    RadialGradient(
                        colors: [Color(hex: "#171720"), Color(hex: "#09090E")],
                        center: .center,
                        startRadius: 4,
                        endRadius: 36
                    )
                )
                .frame(width: 68, height: 68)
                .overlay(
                    Circle()
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.white.opacity(0.24), Color.black.opacity(0.60)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.75
                        )
                )
                .shadow(color: Color.black.opacity(0.55), radius: 4, x: 0, y: 2)

            embossedMark

            Color.clear
                .frame(width: 68, height: 68)
                .overlay {
                    LinearGradient(
                        colors: [.clear, Color.white.opacity(0.45), .clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: 20, height: 84)
                    .rotationEffect(.degrees(18))
                    .offset(x: (glintPhase - 0.5) * 96)
                }
                .clipShape(Circle())
                .allowsHitTesting(false)
        }
    }

    private var embossedMark: some View {
        ZStack {
            glyph
                .foregroundColor(Color.black.opacity(0.72))
                .offset(x: 1.5, y: 1.8)
                .blur(radius: 1.4)

            glyph
                .foregroundColor(Color.white.opacity(0.58))
                .offset(x: -1.0, y: -1.0)
                .blur(radius: 0.4)

            LinearGradient(
                colors: [
                    Color(hex: "#F7EAD0"),
                    Color(hex: "#D5DAE6"),
                    Color(hex: "#8E94A8"),
                    PaywallPalette.champagne
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .mask(glyph)
        }
        .frame(width: 36, height: 36)
    }

    private var glyph: some View {
        Image("TiloMarkGlyph")
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
    }

    private func drawGuilloche(context: GraphicsContext, size: CGSize) {
        for band in 0..<3 {
            var path = Path()
            let yBase = band == 0 ? 22.0 : (band == 1 ? size.height - 22 : size.height * 0.5)
            path.move(to: CGPoint(x: 16, y: yBase))
            for x in stride(from: 16.0, through: size.width - 16, by: 2) {
                let y = yBase + sin((x / 18) + Double(band)) * (band == 2 ? 3.5 : 2.4)
                path.addLine(to: CGPoint(x: x, y: y))
            }
            context.stroke(path, with: .color(.white.opacity(0.08)), lineWidth: 0.5)
        }

        for corner in [CGPoint(x: 22, y: 22), CGPoint(x: size.width - 22, y: 22), CGPoint(x: 22, y: size.height - 22), CGPoint(x: size.width - 22, y: size.height - 22)] {
            var arc = Path()
            arc.addArc(center: corner, radius: 10, startAngle: .degrees(0), endAngle: .degrees(270), clockwise: false)
            context.stroke(arc, with: .color(.white.opacity(0.08)), lineWidth: 0.5)
        }
    }
}

struct PaywallPhoneShowcaseFrame<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 42, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color(hex: "#8E9099"),
                            Color(hex: "#3A3B42"),
                            Color(hex: "#6C6E78"),
                            Color(hex: "#1F2026")
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 2.5
                )

            RoundedRectangle(cornerRadius: 36, style: .continuous)
                .fill(Color(hex: "#0D0D14"))
                .overlay {
                    VStack(spacing: 0) {
                        statusBar
                        content
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 16)
                    .padding(.bottom, 10)
                }
                .overlay(alignment: .top) {
                    Capsule()
                        .fill(Color.black)
                        .frame(width: 68, height: 20)
                        .padding(.top, 12)
                }
                .clipShape(RoundedRectangle(cornerRadius: 36, style: .continuous))
                .padding(6)
        }
        .frame(width: 232, height: 292)
        .mask(
            LinearGradient(
                stops: [
                    .init(color: .white, location: 0.0),
                    .init(color: .white, location: 0.66),
                    .init(color: .clear, location: 0.98)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .accessibilityHidden(true)
    }

    private var statusBar: some View {
        HStack {
            Text("9:41")
                .font(.system(size: 9, weight: .semibold))
            Spacer()
            HStack(spacing: 3) {
                Image(systemName: "cellularbars")
                Image(systemName: "wifi")
                Image(systemName: "battery.100")
            }
            .font(.system(size: 8, weight: .semibold))
        }
        .foregroundColor(.white.opacity(0.85))
        .padding(.horizontal, 8)
        .padding(.bottom, 10)
    }
}

struct PaywallConvertPreview: View {
    private let rows: [(flag: String, code: String, amount: String)] = [
        ("🇯🇵", "JPY", "¥19,420"),
        ("🇪🇺", "EUR", "€117.40"),
        ("🇹🇭", "THB", "฿4,380"),
        ("🇺🇸", "USD", "$127.80")
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Convert")
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(.white)

            Text("🇬🇧 GBP · 100.00")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(
                    Capsule()
                        .fill(PaywallPalette.cobalt.opacity(0.16))
                )
                .overlay(
                    Capsule()
                        .stroke(PaywallPalette.cobalt.opacity(0.45), lineWidth: 0.5)
                )

            ForEach(rows, id: \.code) { row in
                HStack {
                    Text("\(row.flag) \(row.code)")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.white.opacity(0.82))
                    Spacer()
                    Text(row.amount)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.white)
                        .monospacedDigit()
                }
                .padding(.vertical, 4)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct PaywallChartPreview: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("GBP → JPY")
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.white.opacity(0.7))

            HStack(alignment: .firstTextBaseline) {
                Text("194.20")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(.white)
                    .monospacedDigit()
                Spacer()
                Text("↗ +1.8%")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(PaywallPalette.emerald)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(PaywallPalette.emerald.opacity(0.16)))
            }

            PaywallSparkline()
                .frame(height: 78)

            HStack(spacing: 6) {
                ForEach(["1W", "1M", "3M", "1Y"], id: \.self) { label in
                    Text(label)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(label == "1M" ? .white : .white.opacity(0.45))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(label == "1M" ? Color.white.opacity(0.14) : Color.clear)
                        )
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct PaywallSparkline: View {
    var body: some View {
        GeometryReader { geometry in
            let points = sparkPoints(in: geometry.size)
            ZStack {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: geometry.size.height * 0.62))
                    path.addLine(to: CGPoint(x: geometry.size.width, y: geometry.size.height * 0.62))
                }
                .stroke(Color.white.opacity(0.12), style: StrokeStyle(lineWidth: 0.6, dash: [3, 3]))

                Path { path in
                    guard let first = points.first else { return }
                    path.move(to: CGPoint(x: first.x, y: geometry.size.height))
                    path.addLine(to: first)
                    addCurve(to: &path, points: points)
                    if let last = points.last {
                        path.addLine(to: CGPoint(x: last.x, y: geometry.size.height))
                    }
                    path.closeSubpath()
                }
                .fill(
                    LinearGradient(
                        colors: [PaywallPalette.emerald.opacity(0.35), PaywallPalette.emerald.opacity(0)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                Path { path in
                    guard let first = points.first else { return }
                    path.move(to: first)
                    addCurve(to: &path, points: points)
                }
                .stroke(PaywallPalette.emerald, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))

                if let last = points.last {
                    Circle()
                        .fill(PaywallPalette.emerald)
                        .frame(width: 7, height: 7)
                        .shadow(color: PaywallPalette.emerald.opacity(0.7), radius: 4)
                        .position(last)
                }
            }
        }
    }

    private func sparkPoints(in size: CGSize) -> [CGPoint] {
        let values: [CGFloat] = [0.62, 0.58, 0.64, 0.50, 0.46, 0.52, 0.40, 0.34, 0.38, 0.28]
        return values.enumerated().map { index, value in
            CGPoint(
                x: size.width * CGFloat(index) / CGFloat(values.count - 1),
                y: size.height * value
            )
        }
    }

    private func addCurve(to path: inout Path, points: [CGPoint]) {
        guard points.count > 1 else { return }
        for index in 1..<points.count {
            let previous = points[index - 1]
            let current = points[index]
            let mid = CGPoint(x: (previous.x + current.x) / 2, y: (previous.y + current.y) / 2)
            path.addQuadCurve(to: mid, control: previous)
            path.addQuadCurve(to: current, control: current)
        }
    }
}

struct PaywallWidgetsPreview: View {
    private let columns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                Text("🇬🇧 GBP → 🇯🇵 JPY")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.white)
                widgetRow("10", "¥1,942")
                widgetRow("20", "¥3,884")
                widgetRow("50", "¥9,710")
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(hex: "#14141C"))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.10), lineWidth: 0.5)
            )

            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(AppIconOption.allCases) { option in
                    Image(option.previewImageName)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 42, height: 42)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(Color.white.opacity(0.14), lineWidth: 0.5)
                        )
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func widgetRow(_ from: String, _ to: String) -> some View {
        HStack {
            Text(from)
                .monospacedDigit()
            Spacer()
            Text(to)
                .monospacedDigit()
        }
        .font(.system(size: 10, weight: .medium))
        .foregroundColor(.white.opacity(0.8))
    }
}
