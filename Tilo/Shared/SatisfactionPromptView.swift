//
//  SatisfactionPromptView.swift
//  Tilo
//
//  A pre-review satisfaction check to filter unhappy users before showing the native review prompt
//

import SwiftUI

struct SatisfactionPromptView: View {
    let onYes: () -> Void
    let onNo: () -> Void
    let onMaybeLater: () -> Void
    let onBackdropDismiss: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.5)
                .ignoresSafeArea()
                .onTapGesture {
                    onBackdropDismiss()
                }
                .accessibilityLabel("Dismiss")
                .accessibilityHint("Double tap to dismiss and decide later")
                .accessibilityAddTraits(.isButton)

            VStack(spacing: 20) {
                Text("Enjoying Tilo?")
                    .font(.title3)
                    .fontWeight(.semibold)
                    .foregroundColor(.white)
                    .accessibilityAddTraits(.isHeader)

                Text("A quick rating helps other travellers find the app.")
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.7))
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)

                HStack(spacing: 12) {
                    Button(action: {
                        let generator = UIImpactFeedbackGenerator(style: .light)
                        generator.impactOccurred()
                        onNo()
                    }) {
                        Text("Not really")
                            .font(.body)
                            .fontWeight(.medium)
                            .foregroundColor(.white.opacity(0.8))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(Color.white.opacity(0.08))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12)
                                            .stroke(Color.white.opacity(0.12), lineWidth: 1)
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Not really")
                    .accessibilityHint("Double tap if you are not enjoying Tilo")

                    Button(action: {
                        let generator = UIImpactFeedbackGenerator(style: .medium)
                        generator.impactOccurred()
                        onYes()
                    }) {
                        Text("Yes, I like it")
                            .font(.body)
                            .fontWeight(.semibold)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(
                                RoundedRectangle(cornerRadius: 12)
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
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12)
                                            .stroke(Color.white.opacity(0.15), lineWidth: 1)
                                    )
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Yes, I like it")
                    .accessibilityHint("Double tap to rate Tilo")
                }
                .padding(.top, 4)

                Button(action: {
                    let generator = UIImpactFeedbackGenerator(style: .light)
                    generator.impactOccurred()
                    onMaybeLater()
                }) {
                    Text("Maybe later")
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(.white.opacity(0.55))
                        .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Maybe later")
                .accessibilityHint("Double tap to dismiss and decide later")
            }
            .padding(24)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 24)
                        .glassEffect(in: .rect(cornerRadius: 24))

                    RoundedRectangle(cornerRadius: 24)
                        .fill(.ultraThinMaterial)
                        .environment(\.colorScheme, .dark)

                    RoundedRectangle(cornerRadius: 24)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.28, green: 0.14, blue: 0.50).opacity(0.6),
                                    Color(red: 0.18, green: 0.08, blue: 0.35).opacity(0.7)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )

                    RoundedRectangle(cornerRadius: 24)
                        .stroke(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.25),
                                    Color.white.opacity(0.08)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                }
            )
            .shadow(color: .black.opacity(0.4), radius: 24, x: 0, y: 12)
            .padding(.horizontal, 40)
            .accessibilityElement(children: .contain)
        }
    }
}

#Preview {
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

        SatisfactionPromptView(
            onYes: { print("User is happy!") },
            onNo: { print("User is not happy") },
            onMaybeLater: { print("Maybe later") },
            onBackdropDismiss: { print("Backdrop dismissed") }
        )
    }
}
