//
//  ConverterModeBar.swift
//  Tilo
//
//  Pair | Multi mode pill and the Multi add-currency button.
//

import SwiftUI

struct ConverterModeBar: View {
    @Binding var mode: ConverterMode
    var isPro: Bool
    var canAddCurrency: Bool
    var onAddCurrency: () -> Void

    @Namespace private var modeNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        HStack(spacing: 12) {
            ConverterModePill(mode: $mode, namespace: modeNamespace)

            Spacer(minLength: 8)

            if mode == .multi {
                Button(action: onAddCurrency) {
                    Image(systemName: "plus")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background {
                            Color.clear
                                .glassEffect(.regular.interactive(), in: .circle)
                        }
                        .overlay(
                            Circle()
                                .stroke(Color.white.opacity(0.16), lineWidth: 0.5)
                        )
                }
                .buttonStyle(.plain)
                .disabled(!canAddCurrency)
                .opacity(canAddCurrency ? 1 : 0.35)
                .accessibilityLabel("Add currency")
                .accessibilityHint(isPro ? "Opens currency picker" : "Requires Tilo Pro")
                .transition(reduceMotion ? .opacity : .scale(scale: 0.85).combined(with: .opacity))
            }
        }
        .frame(minHeight: 44)
    }
}

struct ConverterModePill: View {
    @Binding var mode: ConverterMode
    var namespace: Namespace.ID

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        HStack(spacing: 2) {
            ForEach(ConverterMode.allCases, id: \.self) { option in
                Button {
                    guard mode != option else { return }
                    let generator = UISelectionFeedbackGenerator()
                    generator.selectionChanged()
                    withAnimation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0)) {
                        mode = option
                    }
                } label: {
                    Text(option.rawValue)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(mode == option ? Color.white : Color.white.opacity(0.62))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 6)
                        .background {
                            if mode == option {
                                Capsule()
                                    .fill(Color.white.opacity(0.16))
                                    .overlay(
                                        Capsule()
                                            .stroke(Color.white.opacity(0.24), lineWidth: 0.5)
                                    )
                                    .matchedGeometryEffect(id: "activeMode", in: namespace)
                            }
                        }
                }
                .buttonStyle(.plain)
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .accessibilityLabel("\(option.rawValue) mode")
                .accessibilityAddTraits(mode == option ? .isSelected : [])
            }
        }
        .padding(3)
        .frame(minHeight: 34)
        .background {
            if reduceTransparency {
                Capsule()
                    .fill(PaywallPalette.offerFill.opacity(0.92))
            } else {
                Color.clear
                    .glassEffect(.regular.interactive(), in: .capsule)
            }
        }
        .overlay(
            Capsule()
                .stroke(Color.white.opacity(0.14), lineWidth: 0.5)
        )
        .frame(minHeight: 44)
        .contentShape(Rectangle())
    }
}
