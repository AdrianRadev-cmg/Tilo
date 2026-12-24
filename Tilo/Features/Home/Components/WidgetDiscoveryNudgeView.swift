//
//  WidgetDiscoveryNudgeView.swift
//  Tilo
//
//  Compact Liquid Glass banner that previews the live Home Screen widget.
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

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 14) {
                    widgetPreview
                    copyBlock
                }

                VStack(alignment: .leading, spacing: 12) {
                    widgetPreview
                        .frame(maxWidth: .infinity, alignment: .center)
                    copyBlock
                }
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    primaryButton
                    secondaryButton
                }

                VStack(spacing: 8) {
                    primaryButton
                    secondaryButton
                }
            }
        }
        .padding(14)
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
                .stroke(Color.white.opacity(0.14), lineWidth: 0.5)
                .allowsHitTesting(false)
        }
        .shadow(color: Color.black.opacity(0.22), radius: 10, x: 0, y: 4)
        .accessibilityElement(children: .contain)
    }

    private var copyBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)

            Text(message)
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var widgetPreview: some View {
        WidgetMiniaturePreview(
            fromCode: fromCode,
            fromFlag: fromFlag,
            toCode: toCode,
            toFlag: toFlag,
            exchangeRate: exchangeRate
        )
        .accessibilityHidden(true)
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
            return "Add a Tilo widget to see quick conversions at a glance."
        }
    }

    private var primaryButtonTitle: String {
        switch state {
        case .freeDiscovery, .grandfathered, .proUnlocked:
            return "Show me how"
        case .proLocked:
            return "Show me how"
        }
    }

    private var primaryButton: some View {
        Button(action: {
            let generator = UIImpactFeedbackGenerator(style: .light)
            generator.impactOccurred()
            onShowMeHow()
        }) {
            Text(primaryButtonTitle)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 44)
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
                        .stroke(Color.white.opacity(0.15), lineWidth: 0.5)
                }
        }
        .buttonStyle(TiloPressableButtonStyle())
        .accessibilityLabel(primaryButtonTitle)
        .accessibilityHint("Double tap to learn how to add the Tilo widget")
    }

    private var secondaryButton: some View {
        Button(action: {
            let generator = UIImpactFeedbackGenerator(style: .light)
            generator.impactOccurred()
            onNotNow()
        }) {
            Text("Not now")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white.opacity(0.7))
                .frame(minWidth: 44, minHeight: 44)
                .padding(.horizontal, 8)
                .contentShape(Rectangle())
        }
        .buttonStyle(TiloPressableButtonStyle())
        .accessibilityLabel("Not now")
        .accessibilityHint("Double tap to dismiss the widget suggestion")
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
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 4) {
                    flagBadge(fromFlag)
                    flagBadge(toFlag)
                }

                Text("\(fromCode) → \(toCode)")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                Text(WidgetPreviewContent.rateCaption(rate: exchangeRate))
                    .font(.system(size: 9, weight: .regular))
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.55))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(width: 72, alignment: .leading)

            VStack(spacing: 1) {
                ForEach(rows) { row in
                    HStack(spacing: 4) {
                        Text(row.fromText)
                            .font(.system(size: 11, weight: .regular))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)

                        Spacer(minLength: 4)

                        Text(row.toText)
                            .font(.system(size: 11, weight: .bold))
                            .monospacedDigit()
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)
                    }
                    .padding(.vertical, 2)
                    .padding(.horizontal, 4)
                    .background {
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(row.isAlternate ? Color.white.opacity(0.08) : Color.clear)
                    }
                }
            }
        }
        .padding(8)
        .frame(width: 176)
        .background {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Self.widgetGradient)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
        }
        .shadow(color: Color.black.opacity(0.28), radius: 8, x: 0, y: 3)
    }

    private func flagBadge(_ flag: String) -> some View {
        Text(flag)
            .font(.system(size: 11))
            .frame(width: 18, height: 18)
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

        return amounts.enumerated().map { index, amount in
            WidgetPreviewRow(
                id: index,
                fromText: formatAmount(amount, code: fromCode),
                toText: hasRate ? formatAmount(amount * rate, code: toCode) : "—",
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
        formatter.minimumFractionDigits = rate >= 10 ? 2 : 4
        formatter.maximumFractionDigits = rate >= 10 ? 2 : 4
        return formatter.string(from: NSNumber(value: rate)) ?? String(format: rate >= 10 ? "%.2f" : "%.4f", rate)
    }

    static func formatAmount(_ amount: Double, code: String) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = amount >= 1000 || amount == floor(amount) ? 0 : 2
        let digits = formatter.string(from: NSNumber(value: amount)) ?? "\(Int(amount))"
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
        case "AED", "SAR", "QAR": return "﷼"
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
    nudgePreview(rate: 198.42)
}

#Preview("Rate loading") {
    nudgePreview(rate: 0)
}

private func nudgePreview(rate: Double) -> some View {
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
            fromCode: "GBP",
            fromFlag: "🇬🇧",
            toCode: "JPY",
            toFlag: "🇯🇵",
            exchangeRate: rate,
            onShowMeHow: {},
            onNotNow: {}
        )
        .padding()
    }
    .preferredColorScheme(.dark)
}
