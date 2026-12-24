//
//  ProLockedOverlay.swift
//  Tilo
//
//  Quiet Liquid Glass lock overlay used to preview Pro features.
//

import SwiftUI

struct ProLockedOverlay: View {
    let title: String
    let detail: String
    var source: String
    var compact: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button {
            PaywallPresenter.shared.present(source: source)
        } label: {
            VStack(spacing: compact ? 8 : 12) {
                Image(systemName: "lock.fill")
                    .font(compact ? .body.weight(.semibold) : .title3.weight(.semibold))
                    .foregroundColor(.white)
                    .frame(width: 44, height: 44)
                    .background(
                        Circle()
                            .fill(Color.white.opacity(0.10))
                    )
                    .overlay(
                        Circle()
                            .stroke(Color.white.opacity(0.16), lineWidth: 0.5)
                    )
                    .accessibilityHidden(true)

                Text(title)
                    .font(compact ? .subheadline.weight(.semibold) : .headline)
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                Text(detail)
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.65))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                Text("Unlock Tilo Pro")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .background {
                        Color.clear
                            .glassEffect(.regular.interactive(), in: .capsule)
                    }
                    .overlay(
                        Capsule()
                            .stroke(PaywallPalette.champagne.opacity(0.55), lineWidth: 0.5)
                    )
            }
            .padding(compact ? 16 : 22)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(red: 12/255, green: 6/255, blue: 28/255).opacity(0.72))
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title). \(detail)")
        .accessibilityHint("Double tap to unlock Tilo Pro")
        .transaction { transaction in
            if reduceMotion {
                transaction.animation = nil
            }
        }
    }
}

struct ProBadge: View {
    var body: some View {
        Text("Pro")
            .font(.caption2.weight(.bold))
            .foregroundColor(.white)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background {
                Color.clear
                    .glassEffect(.regular.interactive(), in: .capsule)
            }
            .overlay(
                Capsule()
                    .stroke(PaywallPalette.champagne.opacity(0.55), lineWidth: 0.5)
            )
            .accessibilityLabel("Tilo Pro")
    }
}
