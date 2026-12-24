//
//  MultiCurrencyTrayView.swift
//  Tilo
//
//  Unified obsidian tray for the Convert Multi mode.
//

import SwiftUI

struct MultiCurrencyTrayView: View {
    @Bindable var model: MultiCurrencyModel
    var isPro: Bool
    var baseCode: String
    var targetCode: String
    var onEdited: () -> Void
    var onRequestAdd: () -> Void
    var onChangeCurrency: (String) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var focusedCode: String?

    private var rows: [Currency] {
        model.visibleCurrencies(isPro: isPro, baseCode: baseCode, targetCode: targetCode)
    }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.element.code) { index, currency in
                MultiCurrencyRow(
                    currency: currency,
                    model: model,
                    isPro: isPro,
                    isActive: currency.code == model.activeCode,
                    canReorder: isPro && rows.count > MultiCurrencyModel.minCurrencies,
                    canRemove: isPro && rows.count > MultiCurrencyModel.minCurrencies,
                    isFocused: focusedCode == currency.code,
                    focus: Binding(
                        get: { focusedCode == currency.code },
                        set: { isFocused in
                            if isFocused {
                                focusedCode = currency.code
                            } else if focusedCode == currency.code {
                                focusedCode = nil
                            }
                        }
                    ),
                    onEdited: onEdited,
                    onChangeCurrency: { onChangeCurrency(currency.code) }
                )

                if index < rows.count - 1 || !isPro {
                    Rectangle()
                        .fill(Color.white.opacity(0.08))
                        .frame(height: 0.5)
                        .padding(.leading, 56)
                        .padding(.trailing, 16)
                }
            }

            if !isPro {
                Button(action: onRequestAdd) {
                    HStack(spacing: 10) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(PaywallPalette.champagne)
                        Text("Add more currencies")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.90))
                        Spacer(minLength: 8)
                        ProBadge()
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 56)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add more currencies")
                .accessibilityHint("Requires Tilo Pro")
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(PaywallPalette.offerFill.opacity(reduceTransparency ? 0.96 : 0.90))
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.white.opacity(0.10), lineWidth: 0.5)
        )
        .shadow(color: Color.black.opacity(0.32), radius: 16, x: 0, y: 8)
        .transaction { transaction in
            if reduceMotion {
                transaction.animation = nil
            }
        }
    }
}

private struct MultiCurrencyRow: View {
    let currency: Currency
    @Bindable var model: MultiCurrencyModel
    let isPro: Bool
    let isActive: Bool
    let canReorder: Bool
    let canRemove: Bool
    let isFocused: Bool
    @Binding var focus: Bool
    var onEdited: () -> Void
    var onChangeCurrency: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .title2) private var amountSize: CGFloat = 24
    @State private var swipeOffset: CGFloat = 0
    @State private var swipeAxisLocked = false

    var body: some View {
        ZStack(alignment: .trailing) {
            if canRemove && swipeOffset < 0 {
                Button(action: deleteRow) {
                    Image(systemName: "trash.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                        .padding(.trailing, 16)
                        .background(Color(hex: "#EF4444"))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Remove \(currency.code)")
                .accessibilityHidden(swipeOffset == 0)
                .allowsHitTesting(swipeOffset < 0)
            }

            rowContent
                .background {
                    ZStack {
                        PaywallPalette.offerFill
                        if isActive {
                            Color.white.opacity(0.06)
                        }
                    }
                }
                .overlay(alignment: .leading) {
                    if isActive {
                        Capsule()
                            .fill(PaywallPalette.champagne)
                            .frame(width: 2, height: 28)
                            .padding(.leading, 4)
                    }
                }
                .offset(x: swipeOffset)
                .modifier(RowReorderModifier(
                    enabled: canReorder,
                    code: currency.code,
                    reduceMotion: reduceMotion,
                    onMove: { dragged in
                        model.move(dragged, to: currency.code)
                    }
                ))
                .gesture(swipeGesture, isEnabled: canRemove)
        }
        .clipped()
        .contextMenu {
            Button("Change currency", action: onChangeCurrency)
            if canReorder {
                Button("Move up") { model.moveUp(index) }
                Button("Move down") { model.moveDown(index) }
            }
            if canRemove {
                Button("Remove", role: .destructive, action: deleteRow)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilitySummary)
        .accessibilityAddTraits(isActive ? .isSelected : [])
        .accessibilityAction(named: "Change currency", onChangeCurrency)
        .modifier(RowAccessibilityActionsModifier(
            canReorder: canReorder,
            canRemove: canRemove,
            code: currency.code,
            onMoveUp: { model.moveUp(index) },
            onMoveDown: { model.moveDown(index) },
            onRemove: deleteRow
        ))
    }

    private var rowContent: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) {
                    identityButton
                    amountBlock
                }
            } else {
                HStack(alignment: .center, spacing: 12) {
                    identityButton
                    Spacer(minLength: 8)
                    amountBlock
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(minHeight: 68, alignment: .center)
    }

    private var identityButton: some View {
        Button(action: onChangeCurrency) {
            HStack(alignment: .center, spacing: 10) {
                Text(currency.flag)
                    .font(.system(size: 28))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 4) {
                        Text(currency.code)
                            .font(.headline.weight(.semibold))
                            .foregroundStyle(.white)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(Color.white.opacity(0.35))
                            .accessibilityHidden(true)
                    }
                    Text(currency.name)
                        .font(.caption)
                        .foregroundStyle(Color.white.opacity(0.50))
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                }
            }
            .frame(minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Change \(currency.name)")
    }

    private var amountBlock: some View {
        Group {
            if isActive && isFocused {
                KeyboardAccessoryTextField(
                    text: Binding(
                        get: { model.amountText },
                        set: { newValue in
                            model.updateAmountText(newValue)
                            onEdited()
                        }
                    ),
                    font: .monospacedDigitSystemFont(ofSize: amountSize, weight: .semibold),
                    textColor: .white,
                    keyboardType: .decimalPad,
                    textAlignment: .right,
                    isFirstResponder: $focus
                )
                .frame(minWidth: 96, minHeight: 44)
            } else {
                Button {
                    activateAndFocus()
                } label: {
                    VStack(alignment: .trailing, spacing: 4) {
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(model.formattedAmount(for: currency.code))
                                .font(.system(size: amountSize, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(isActive ? Color.white : Color.white.opacity(0.90))
                                .lineLimit(1)
                                .minimumScaleFactor(0.65)
                                .fixedSize(horizontal: true, vertical: false)
                                .overlay(alignment: .bottom) {
                                    if !isActive {
                                        Rectangle()
                                            .fill(Color.white.opacity(0.16))
                                            .frame(height: 1)
                                            .offset(y: 2)
                                    }
                                }
                        }
                        .frame(minHeight: 44, alignment: .trailing)

                        if !isActive {
                            Text(model.unitRateText(for: currency.code))
                                .font(.system(size: 11, weight: .regular))
                                .monospacedDigit()
                                .foregroundStyle(Color.white.opacity(0.45))
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .accessibilityLabel(isActive ? "Active input, \(currency.name), \(model.formattedAmount(for: currency.code))" : "\(currency.name), \(model.formattedAmount(for: currency.code))")
    }

    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 16)
            .onChanged { value in
                let horizontal = abs(value.translation.width)
                let vertical = abs(value.translation.height)
                if !swipeAxisLocked {
                    guard horizontal > vertical * 1.5 else { return }
                    swipeAxisLocked = true
                }
                let translation = value.translation.width
                guard translation < 0 else {
                    swipeOffset = 0
                    return
                }
                if translation < -84 {
                    let extra = translation + 84
                    swipeOffset = -84 + extra * 0.35
                } else {
                    swipeOffset = translation
                }
            }
            .onEnded { value in
                defer { swipeAxisLocked = false }
                guard swipeAxisLocked else { return }
                if value.translation.width < -140 {
                    let generator = UINotificationFeedbackGenerator()
                    generator.notificationOccurred(.warning)
                    deleteRow()
                } else {
                    withAnimation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0)) {
                        swipeOffset = value.translation.width < -48 ? -84 : 0
                    }
                }
            }
    }

    private var index: Int {
        model.currencies.firstIndex(where: { $0.code == currency.code }) ?? 0
    }

    private var accessibilitySummary: String {
        if isActive {
            return "Active input, \(currency.name), \(model.formattedAmount(for: currency.code))"
        }
        return "\(currency.name), \(model.formattedAmount(for: currency.code))"
    }

    private func activateAndFocus() {
        let generator = UISelectionFeedbackGenerator()
        generator.selectionChanged()
        model.makeActive(currency)
        focus = true
        onEdited()
    }

    private func deleteRow() {
        withAnimation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0)) {
            model.remove(currency)
            swipeOffset = 0
        }
        onEdited()
    }
}

private struct RowAccessibilityActionsModifier: ViewModifier {
    let canReorder: Bool
    let canRemove: Bool
    let code: String
    let onMoveUp: () -> Void
    let onMoveDown: () -> Void
    let onRemove: () -> Void

    func body(content: Content) -> some View {
        content
            .modifier(OptionalAccessibilityAction(enabled: canReorder, name: "Move up", action: onMoveUp))
            .modifier(OptionalAccessibilityAction(enabled: canReorder, name: "Move down", action: onMoveDown))
            .modifier(OptionalAccessibilityAction(enabled: canRemove, name: "Remove \(code)", action: onRemove))
    }
}

private struct OptionalAccessibilityAction: ViewModifier {
    let enabled: Bool
    let name: String
    let action: () -> Void

    func body(content: Content) -> some View {
        if enabled {
            content.accessibilityAction(named: name, action)
        } else {
            content
        }
    }
}

private struct RowReorderModifier: ViewModifier {
    let enabled: Bool
    let code: String
    let reduceMotion: Bool
    let onMove: (String) -> Void

    func body(content: Content) -> some View {
        if enabled {
            content
                .draggable(code)
                .dropDestination(for: String.self) { items, _ in
                    guard let dragged = items.first else { return false }
                    withAnimation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0)) {
                        onMove(dragged)
                    }
                    return true
                }
        } else {
            content
        }
    }
}
