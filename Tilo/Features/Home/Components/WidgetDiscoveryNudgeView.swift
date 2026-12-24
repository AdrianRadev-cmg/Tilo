//
//  WidgetDiscoveryNudgeView.swift
//  Tilo
//
//  Liquid Glass Convert-tab card that stages the live Home Screen widget.
//

import SwiftUI

struct WidgetDiscoveryNudgeView: View {
    let state: WidgetNudgeState
    let fromCode: String
    let fromFlag: String
    let toCode: String
    let toFlag: String
    let exchangeRate: Double
    let onShowMeHow: () -> Void
    let onNotNow: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast

    @State private var widgetLanded = false
    @State private var showMeHowHaptic = 0
    @State private var notNowHaptic = 0

    var body: some View {
        VStack(spacing: 0) {
            homeScreenStage
                .padding(.bottom, 16)

            Text(title)
                .font(.headline)
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)

            Text(message)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.72))
                .multilineTextAlignment(.center)
                .padding(.top, 4)

            primaryButton
                .padding(.top, 16)

            secondaryButton
                .padding(.top, 4)
        }
        .padding(16)
        .frame(maxWidth: .infinity)
        .background {
            ZStack {
                Color.clear
                    .glassEffect(in: .rect(cornerRadius: 20))

                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color(red: 20/255, green: 8/255, blue: 58/255).opacity(0.72))
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.white.opacity(strokeOpacity), lineWidth: 0.5)
                .allowsHitTesting(false)
        }
        .shadow(color: Color.black.opacity(0.22), radius: 10, x: 0, y: 4)
        .accessibilityElement(children: .contain)
        .sensoryFeedback(.impact(weight: .light), trigger: showMeHowHaptic)
        .sensoryFeedback(.selection, trigger: notNowHaptic)
        .onAppear {
            landWidget()
        }
    }

    private var strokeOpacity: Double {
        colorSchemeContrast == .increased ? 0.28 : 0.14
    }

    private var homeScreenStage: some View {
        GeometryReader { geometry in
            let stageWidth = geometry.size.width
            let widgetWidth = min(268, max(0, stageWidth - 32))
            let widgetHeight = widgetWidth * 155 / 329

            ZStack {
                stageWallpaper

                ghostIconGrid
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

                dock
                    .padding(.horizontal, 8)
                    .padding(.bottom, 8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)

                WidgetMiniaturePreview(
                    fromCode: fromCode,
                    fromFlag: fromFlag,
                    toCode: toCode,
                    toFlag: toFlag,
                    exchangeRate: exchangeRate
                )
                .frame(width: widgetWidth, height: widgetHeight)
                .scaleEffect(reduceMotion || widgetLanded ? 1 : 0.96)
                .offset(y: widgetVerticalOffset(widgetHeight: widgetHeight, stageHeight: geometry.size.height) + (reduceMotion || widgetLanded ? 0 : 6))
                .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 164)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 0.5)
        }
        .accessibilityHidden(true)
    }

    private var stageWallpaper: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.16, green: 0.07, blue: 0.36),
                    Color(red: 0.07, green: 0.02, blue: 0.18)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            RadialGradient(
                colors: [
                    Color(red: 0.50, green: 0.24, blue: 0.88).opacity(0.22),
                    Color.clear
                ],
                center: .top,
                startRadius: 0,
                endRadius: 180
            )
        }
    }

    private var ghostIconGrid: some View {
        VStack(spacing: 10) {
            ForEach(0..<2, id: \.self) { _ in
                HStack(spacing: 0) {
                    ForEach(0..<4, id: \.self) { index in
                        ghostIcon(size: 30, cornerRadius: 7)
                        if index < 3 {
                            Spacer(minLength: 8)
                        }
                    }
                }
            }
        }
    }

    private var dock: some View {
        HStack(spacing: 0) {
            ForEach(0..<4, id: \.self) { index in
                ghostIcon(size: 28, cornerRadius: 7)
                if index < 3 {
                    Spacer(minLength: 8)
                }
            }
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity)
        .frame(height: 44)
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.white.opacity(0.07))
        }
    }

    private func ghostIcon(size: CGFloat, cornerRadius: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .fill(Color.white.opacity(0.06))
            .frame(width: size, height: size)
    }

    private var title: String {
        switch state {
        case .freeDiscovery, .grandfathered, .proLocked, .proUnlocked:
            return "Your rates, on your Home Screen"
        }
    }

    private var message: String {
        switch state {
        case .freeDiscovery, .grandfathered, .proLocked, .proUnlocked:
            return "Add the Tilo widget to check conversions at a glance."
        }
    }

    private var primaryButtonTitle: String {
        switch state {
        case .freeDiscovery, .grandfathered, .proLocked, .proUnlocked:
            return "Show me how"
        }
    }

    private var primaryButton: some View {
        Button {
            showMeHowHaptic += 1
            onShowMeHow()
        } label: {
            Text(primaryButtonTitle)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.50, green: 0.24, blue: 0.88),
                                    Color(red: 0.38, green: 0.16, blue: 0.72)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.15), lineWidth: 0.5)
                }
        }
        .buttonStyle(TiloPressableButtonStyle())
        .accessibilityLabel(primaryButtonTitle)
        .accessibilityHint("Double tap to learn how to add the Tilo widget")
    }

    private var secondaryButton: some View {
        Button {
            notNowHaptic += 1
            onNotNow()
        } label: {
            Text("Not now")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white.opacity(0.72))
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(TiloPressableButtonStyle())
        .accessibilityLabel("Not now")
        .accessibilityHint("Double tap to dismiss the widget suggestion")
    }

    /// Centres the tile, then nudges it down so it overlaps the dock by about 6pt when it fits.
    private func widgetVerticalOffset(widgetHeight: CGFloat, stageHeight: CGFloat) -> CGFloat {
        let dockTop = stageHeight - 8 - 44
        let centredBottom = (stageHeight + widgetHeight) / 2
        let targetBottom = dockTop + 6
        let desired = targetBottom - centredBottom
        let maxDown = (stageHeight - widgetHeight) / 2
        return min(max(desired, 0), max(0, maxDown))
    }

    private func landWidget() {
        if reduceMotion {
            widgetLanded = true
            return
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) {
                widgetLanded = true
            }
        }
    }
}

// MARK: - Live miniature

private struct WidgetMiniaturePreview: View {
    let fromCode: String
    let fromFlag: String
    let toCode: String
    let toFlag: String
    let exchangeRate: Double

    private var rows: [WidgetPreviewRow] {
        WidgetPreviewContent.rows(fromCode: fromCode, toCode: toCode, rate: exchangeRate)
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    flagBadge(fromFlag)
                    flagBadge(toFlag)
                }

                HStack(spacing: 3) {
                    Text(fromCode)
                    Text("→")
                        .foregroundStyle(.white.opacity(0.6))
                    Text(toCode)
                }
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.75)

                Text(WidgetPreviewContent.rateCaption(rate: exchangeRate))
                    .font(.system(size: 9, weight: .regular))
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(width: 76, alignment: .leading)

            VStack(spacing: 2) {
                ForEach(rows) { row in
                    HStack(spacing: 6) {
                        Text(row.fromText)
                            .font(.system(size: 13, weight: .regular))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)

                        Spacer(minLength: 6)

                        Text(row.toText)
                            .font(.system(size: 13, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .padding(.vertical, 3)
                    .padding(.horizontal, 6)
                    .background {
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(row.isAlternate ? Color.white.opacity(0.05) : Color.clear)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .background {
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .fill(Self.widgetGradient)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0.32),
                            Color.white.opacity(0.04)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
        }
        .shadow(color: Color.black.opacity(0.30), radius: 10, x: 0, y: 5)
        .dynamicTypeSize(.medium)
    }

    private func flagBadge(_ flag: String) -> some View {
        Text(flag)
            .font(.system(size: 15))
            .frame(width: 24, height: 24)
            .background {
                Circle()
                    .fill(Color.white.opacity(0.15))
            }
    }

    private static var widgetGradient: LinearGradient {
        LinearGradient(
            gradient: Gradient(stops: [
                .init(color: Color(red: 0.22, green: 0.12, blue: 0.45), location: 0.00),
                .init(color: Color(red: 0.18, green: 0.09, blue: 0.38), location: 0.30),
                .init(color: Color(red: 0.12, green: 0.05, blue: 0.28), location: 0.70),
                .init(color: Color(red: 0.08, green: 0.03, blue: 0.18), location: 1.00)
            ]),
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

// MARK: - Preview rows

struct WidgetPreviewRow: Equatable, Identifiable {
    let id: Int
    let fromText: String
    let toText: String
    let isAlternate: Bool
}

enum WidgetPreviewContent {
    static func rows(fromCode: String, toCode: String, rate: Double) -> [WidgetPreviewRow] {
        let amounts = sourceAmounts(for: fromCode)
        let hasRate = rate > 0
        let usesISOCode = symbol(for: fromCode) == symbol(for: toCode)

        return amounts.enumerated().map { index, amount in
            WidgetPreviewRow(
                id: index,
                fromText: formatAmount(amount, code: fromCode, usesISOCode: usesISOCode),
                toText: hasRate ? formatAmount(amount * rate, code: toCode, usesISOCode: usesISOCode) : "—",
                isAlternate: index % 2 == 1
            )
        }
    }

    static func rateCaption(rate: Double) -> String {
        guard rate > 0 else { return "Rate loading" }
        return "1 = \(formatRate(rate))"
    }

    static func sourceAmounts(for currencyCode: String) -> [Double] {
        let amounts = SharedCurrencyDataManager.shared.getWidgetAmounts(for: currencyCode, count: 3)
        if amounts.count == 3 {
            return amounts
        }
        return [10, 50, 100]
    }

    static func formatRate(_ rate: Double) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        let fractionDigits = rate < 0.01 ? 6 : (rate >= 10 ? 2 : 4)
        formatter.minimumFractionDigits = fractionDigits
        formatter.maximumFractionDigits = fractionDigits
        return formatter.string(from: NSNumber(value: rate)) ?? String(format: "%.\(fractionDigits)f", rate)
    }

    static func formatAmount(_ amount: Double, code: String, usesISOCode: Bool = false) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = amount >= 1000 || amount == floor(amount) ? 0 : 2
        let digits = formatter.string(from: NSNumber(value: amount)) ?? "\(Int(amount))"
        if usesISOCode {
            return "\(code) \(digits)"
        }
        return prefixed(symbol: symbol(for: code), amount: digits)
    }

    static func symbol(for code: String) -> String {
        switch code {
        case "USD", "CAD", "AUD", "NZD", "SGD", "HKD", "MXN", "ARS", "CLP", "COP": return "$"
        case "EUR": return "€"
        case "GBP": return "£"
        case "JPY", "CNY": return "¥"
        case "KRW": return "₩"
        case "INR": return "₹"
        case "RUB": return "₽"
        case "THB": return "฿"
        case "CHF": return "Fr"
        case "SEK", "NOK", "DKK", "ISK": return "kr"
        case "PLN": return "zł"
        case "CZK": return "Kč"
        case "HUF": return "Ft"
        case "TRY": return "₺"
        case "ZAR": return "R"
        case "BRL": return "R$"
        case "ILS": return "₪"
        case "AED": return "د.إ"
        case "SAR", "QAR": return "﷼"
        case "PHP": return "₱"
        case "MYR": return "RM"
        case "IDR": return "Rp"
        case "VND": return "₫"
        case "EGP": return "E£"
        case "NGN": return "₦"
        case "KES", "UGX", "TZS": return "Sh"
        case "PKR", "LKR", "NPR": return "Rs"
        default: return code
        }
    }

    private static func prefixed(symbol: String, amount: String) -> String {
        let tight: Set<String> = ["$", "€", "£", "¥", "₩", "₹", "₽", "฿", "₺", "₪", "﷼", "₱", "₫", "₦"]
        if tight.contains(symbol) {
            return "\(symbol)\(amount)"
        }
        return "\(symbol) \(amount)"
    }
}

#Preview("GBP to JPY") {
    nudgePreview(from: "GBP", fromFlag: "🇬🇧", to: "JPY", toFlag: "🇯🇵", rate: 198.42)
}

#Preview("CAD to USD") {
    nudgePreview(from: "CAD", fromFlag: "🇨🇦", to: "USD", toFlag: "🇺🇸", rate: 0.73)
}

#Preview("Rate loading") {
    nudgePreview(from: "GBP", fromFlag: "🇬🇧", to: "JPY", toFlag: "🇯🇵", rate: 0)
}

private func nudgePreview(
    from: String,
    fromFlag: String,
    to: String,
    toFlag: String,
    rate: Double
) -> some View {
    ZStack {
        LinearGradient(
            gradient: Gradient(colors: [
                Color(red: 0.18, green: 0.09, blue: 0.38),
                Color(red: 0.08, green: 0.03, blue: 0.15)
            ]),
            startPoint: .topTrailing,
            endPoint: .bottomLeading
        )
        .ignoresSafeArea()

        WidgetDiscoveryNudgeView(
            state: .freeDiscovery,
            fromCode: from,
            fromFlag: fromFlag,
            toCode: to,
            toFlag: toFlag,
            exchangeRate: rate,
            onShowMeHow: {},
            onNotNow: {}
        )
        .padding()
    }
    .preferredColorScheme(.dark)
}
