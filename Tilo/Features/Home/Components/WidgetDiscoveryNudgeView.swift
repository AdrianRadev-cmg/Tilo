//
//  WidgetDiscoveryNudgeView.swift
//  Tilo
//
//  Compact Liquid Glass banner inviting the user to add a Home Screen widget.
//

import SwiftUI

struct WidgetDiscoveryNudgeView: View {
    let state: WidgetNudgeState
    let onShowMeHow: () -> Void
    let onNotNow: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "plus.rectangle.on.rectangle")
                    .font(.body.weight(.semibold))
                    .foregroundColor(Color("primary100"))
                    .frame(width: 32, height: 32)
                    .background(
                        Circle()
                            .fill(Color.white.opacity(0.08))
                    )
                    .overlay(
                        Circle()
                            .stroke(Color.white.opacity(0.15), lineWidth: 0.5)
                    )
                    .clipShape(Circle())
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.white)
                            .fixedSize(horizontal: false, vertical: true)

                        if state == .proLocked {
                            ProBadge()
                        }
                    }

                    Text(message)
                        .font(.footnote)
                        .foregroundColor(.white.opacity(0.7))
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    primaryButton
                    secondaryButton
                }

                VStack(spacing: 12) {
                    primaryButton
                    secondaryButton
                }
            }
        }
        .padding(16)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .glassEffect(in: .rect(cornerRadius: 16))

                RoundedRectangle(cornerRadius: 16)
                    .fill(Color(red: 20/255, green: 8/255, blue: 58/255).opacity(0.75))
            }
            .shadow(color: Color.black.opacity(0.2), radius: 8, x: 0, y: 4)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .fill(
                    LinearGradient(
                        gradient: Gradient(colors: [
                            Color.white.opacity(0.08),
                            Color.white.opacity(0.02),
                            Color.clear
                        ]),
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .allowsHitTesting(false)
        )
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .contain)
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
            return "Unlock Tilo Pro"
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
                .foregroundColor(.white)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(
                    RoundedRectangle(cornerRadius: 10)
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
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.white.opacity(0.15), lineWidth: 0.5)
                )
        }
        .buttonStyle(TiloPressableButtonStyle())
        .accessibilityLabel(primaryButtonTitle)
        .accessibilityHint(state == .proLocked ? "Double tap to unlock Tilo Pro" : "Double tap to learn how to add the Tilo widget")
    }

    private var secondaryButton: some View {
        Button(action: {
            let generator = UIImpactFeedbackGenerator(style: .light)
            generator.impactOccurred()
            onNotNow()
        }) {
            Text("Not now")
                .font(.subheadline.weight(.medium))
                .foregroundColor(.white.opacity(0.75))
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color.white.opacity(0.08))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.white.opacity(0.12), lineWidth: 0.5)
                )
        }
        .buttonStyle(TiloPressableButtonStyle())
        .accessibilityLabel("Not now")
        .accessibilityHint("Double tap to dismiss the widget suggestion")
    }
}

#Preview("Free discovery") {
    nudgePreview(state: .freeDiscovery)
}

#Preview("Grandfathered") {
    nudgePreview(state: .grandfathered)
}

#Preview("Pro locked") {
    nudgePreview(state: .proLocked)
}

#Preview("Pro unlocked") {
    nudgePreview(state: .proUnlocked)
}

private func nudgePreview(state: WidgetNudgeState) -> some View {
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
            state: state,
            onShowMeHow: {},
            onNotNow: {}
        )
        .padding()
    }
    .preferredColorScheme(.dark)
}
