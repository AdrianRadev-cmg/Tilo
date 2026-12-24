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

    var body: some View {
        Button {
            let generator = UIImpactFeedbackGenerator(style: .light)
            generator.impactOccurred()
            PaywallPresenter.shared.present(source: source)
        } label: {
            VStack(spacing: compact ? 8 : 12) {
                Image(systemName: "lock.fill")
                    .font(compact ? .body.weight(.semibold) : .title3.weight(.semibold))
                    .foregroundColor(.white)
                    .frame(width: compact ? 36 : 44, height: compact ? 36 : 44)
                    .glassEffect()
                    .overlay(
                        Circle()
                            .stroke(Color.white.opacity(0.16), lineWidth: 0.5)
                    )
                    .clipShape(Circle())
                    .accessibilityHidden(true)

                Text(title)
                    .font(compact ? .subheadline.weight(.semibold) : .headline)
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)

                Text(detail)
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.65))
                    .multilineTextAlignment(.center)

                Text("Unlock Tilo Pro")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        Capsule()
                            .fill(Color("primary500").opacity(0.75))
                    )
            }
            .padding(compact ? 16 : 22)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color(red: 12/255, green: 6/255, blue: 28/255).opacity(0.55))
            )
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .glassEffect(in: .rect(cornerRadius: 16))
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title). \(detail)")
        .accessibilityHint("Double tap to unlock Tilo Pro")
    }
}

struct ProBadge: View {
    var body: some View {
        Text("Pro")
            .font(.caption2.weight(.bold))
            .foregroundColor(.white)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(
                Capsule()
                    .fill(Color("primary500").opacity(0.85))
            )
            .overlay(
                Capsule()
                    .stroke(Color.white.opacity(0.16), lineWidth: 0.5)
            )
            .accessibilityLabel("Tilo Pro")
    }
}
