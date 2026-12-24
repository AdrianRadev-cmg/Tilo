//
//  SatisfactionPromptView.swift
//  Tilo
//
//  App Store fallback sheet shown after the native review request cooldown.
//  Rate Tilo opens the write-review page; it never calls requestReview().
//

import SwiftUI
import UIKit

struct SatisfactionPromptView: View {
    let onYes: () -> Void
    let onNo: () -> Void
    let onMaybeLater: (String) -> Void
    let onBackdropDismiss: () -> Void

    /// Set later if a support inbox is configured. Nil keeps the copy-to-clipboard path.
    static let feedbackEmail: String? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.openURL) private var openURL

    @State private var step: Step = .prompt
    @State private var feedbackText = ""
    @State private var contentHeight: CGFloat = 520
    @State private var heroVisible = false
    @State private var textVisible = false
    @State private var buttonsVisible = false
    @State private var rateHaptic = 0
    @State private var selectionHaptic = 0
    @State private var successHaptic = 0
    @State private var lightHaptic = 0

    @FocusState private var isFeedbackFocused: Bool
    @AccessibilityFocusState private var isTitleFocused: Bool

    private enum Step {
        case prompt
        case feedback
        case confirmation
    }

    private var usesAccessibilityLayout: Bool {
        dynamicTypeSize.isAccessibilitySize
    }

    private var trimmedFeedback: String {
        feedbackText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var feedbackPrimaryTitle: String {
        Self.feedbackEmail == nil ? "Copy feedback" : "Send feedback"
    }

    var body: some View {
        Group {
            if usesAccessibilityLayout {
                ScrollView {
                    sheetContent
                }
            } else {
                sheetContent
            }
        }
        .overlay(alignment: .topTrailing) {
            closeButton
        }
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.height
        } action: { newHeight in
            guard newHeight > 0 else { return }
            contentHeight = newHeight
        }
        .presentationDetents(usesAccessibilityLayout ? [.medium, .large] : [.height(contentHeight)])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(38)
        .presentationBackground(Color("grey800"))
        .presentationBackgroundInteraction(.disabled)
        .sensoryFeedback(.impact(weight: .medium), trigger: rateHaptic)
        .sensoryFeedback(.selection, trigger: selectionHaptic)
        .sensoryFeedback(.success, trigger: successHaptic)
        .sensoryFeedback(.impact(weight: .light), trigger: lightHaptic)
        .accessibilityAction(.escape) {
            onBackdropDismiss()
        }
        .onAppear {
            runEntrance()
            isTitleFocused = true
        }
        .onChange(of: step) { _, _ in
            isTitleFocused = true
        }
    }

    private var sheetContent: some View {
        VStack(spacing: 0) {
            hero
                .padding(.top, 28)
                .opacity(heroVisible ? 1 : 0)
                .offset(y: reduceMotion || heroVisible ? 0 : 8)
                .scaleEffect(reduceMotion || heroVisible ? 1 : 0.94)

            titleBlock
                .padding(.top, 20)
                .opacity(textVisible ? 1 : 0)
                .offset(y: reduceMotion || textVisible ? 0 : 8)

            Group {
                switch step {
                case .prompt:
                    promptActions
                case .feedback:
                    feedbackActions
                case .confirmation:
                    confirmationBlock
                }
            }
            .padding(.top, 24)
            .opacity(buttonsVisible ? 1 : 0)
            .offset(y: reduceMotion || buttonsVisible ? 0 : 8)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity)
        .animation(stepAnimation, value: step)
        .animation(stepAnimation, value: contentHeight)
    }

    private var titleBlock: some View {
        VStack(spacing: 8) {
            Text(title)
                .font(.title2.weight(.bold))
                .foregroundStyle(.white)
                .tracking(-0.3)
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($isTitleFocused)

            if step == .prompt {
                Text("If it's made your trips easier, a quick rating on the App Store helps other travellers find it.")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.72))
                    .multilineTextAlignment(.center)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var title: String {
        switch step {
        case .prompt:
            return "Thanks for using Tilo"
        case .feedback, .confirmation:
            return "What could be better?"
        }
    }

    private var promptActions: some View {
        VStack(spacing: 0) {
            primaryButton(title: "Rate Tilo") {
                rateHaptic += 1
                onYes()
            }
            .accessibilityHint("Opens the App Store review page")

            secondaryButton(title: "Send feedback") {
                selectionHaptic += 1
                withAnimation(stepAnimation) {
                    step = .feedback
                }
            }
            .padding(.top, 10)

            tertiaryButton(title: "Not now") {
                lightHaptic += 1
                onMaybeLater("not_now")
            }
            .padding(.top, 10)
        }
    }

    private var feedbackActions: some View {
        VStack(spacing: 0) {
            feedbackEditor
                .onAppear {
                    isFeedbackFocused = true
                }

            primaryButton(title: feedbackPrimaryTitle, isEnabled: !trimmedFeedback.isEmpty) {
                submitFeedback()
            }
            .padding(.top, 16)

            tertiaryButton(title: "Back") {
                selectionHaptic += 1
                isFeedbackFocused = false
                withAnimation(stepAnimation) {
                    step = .prompt
                }
            }
            .padding(.top, 10)
        }
    }

    private var confirmationBlock: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)

            Text("Thanks, that helps.")
                .font(.body.weight(.medium))
                .foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity, minHeight: 52)
        .accessibilityElement(children: .combine)
    }

    private var feedbackEditor: some View {
        ZStack(alignment: .topLeading) {
            if trimmedFeedback.isEmpty {
                Text("Tell us what would help")
                    .font(.body)
                    .foregroundStyle(.white.opacity(0.45))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 20)
                    .allowsHitTesting(false)
            }

            TextEditor(text: $feedbackText)
                .font(.body)
                .foregroundStyle(.white)
                .scrollContentBackground(.hidden)
                .focused($isFeedbackFocused)
                .padding(12)
                .frame(minHeight: 112)
        }
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.white.opacity(0.06))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.5)
        }
    }

    private var hero: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color(red: 0.50, green: 0.24, blue: 0.88).opacity(0.45),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: 0,
                        endRadius: 90
                    )
                )
                .frame(width: 180, height: 180)
                .blur(radius: 24)
                .allowsHitTesting(false)

            sparkle(offset: CGSize(width: -52, height: -46))
            sparkle(offset: CGSize(width: 54, height: -42))
            sparkle(offset: CGSize(width: 50, height: 48))

            Image("TiloMark")
                .resizable()
                .scaledToFill()
                .frame(width: 76, height: 76)
                .clipShape(RoundedRectangle(cornerRadius: 17, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 17, style: .continuous)
                        .strokeBorder(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(0.35),
                                    Color.white.opacity(0.06)
                                ],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1
                        )
                }
                .shadow(color: Color.black.opacity(0.35), radius: 16, x: 0, y: 8)
        }
        .frame(height: 132)
        .accessibilityHidden(true)
    }

    private func sparkle(offset: CGSize) -> some View {
        Image(systemName: "sparkle")
            .font(.system(size: 5, weight: .semibold))
            .foregroundStyle(.white.opacity(0.35))
            .offset(offset)
            .allowsHitTesting(false)
    }

    private var closeButton: some View {
        Button {
            lightHaptic += 1
            onMaybeLater("close")
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white.opacity(0.70))
                .frame(width: 30, height: 30)
                .background {
                    Circle()
                        .fill(Color.white.opacity(0.10))
                }
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.top, 16)
        .padding(.trailing, 16)
        .accessibilityLabel("Close")
        .accessibilityHint("Dismiss and decide later")
    }

    private func primaryButton(title: String, isEnabled: Bool = true, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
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
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.15), lineWidth: 0.5)
                }
        }
        .buttonStyle(TiloPressableButtonStyle())
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.4)
        .accessibilityLabel(title)
    }

    private func secondaryButton(title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.body.weight(.medium))
                .foregroundStyle(.white.opacity(0.90))
                .frame(maxWidth: .infinity, minHeight: 52)
                .background {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(Color.white.opacity(0.08))
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.12), lineWidth: 0.5)
                }
        }
        .buttonStyle(TiloPressableButtonStyle())
        .accessibilityLabel(title)
    }

    private func tertiaryButton(title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.white.opacity(0.72))
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(TiloPressableButtonStyle())
        .accessibilityLabel(title)
    }

    private var stepAnimation: Animation {
        reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.4, dampingFraction: 0.9)
    }

    private func runEntrance() {
        if reduceMotion {
            withAnimation(.easeOut(duration: 0.2)) {
                heroVisible = true
                textVisible = true
                buttonsVisible = true
            }
            return
        }

        let spring = Animation.spring(response: 0.45, dampingFraction: 0.9)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            withAnimation(spring) { heroVisible = true }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.23) {
            withAnimation(spring) { textVisible = true }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.31) {
            withAnimation(spring) { buttonsVisible = true }
        }
    }

    private func submitFeedback() {
        let text = trimmedFeedback
        guard !text.isEmpty else { return }

        if let email = Self.feedbackEmail,
           let url = mailtoURL(email: email, body: text) {
            openURL(url)
        } else {
            UIPasteboard.general.string = text
        }

        successHaptic += 1
        isFeedbackFocused = false
        withAnimation(stepAnimation) {
            step = .confirmation
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            onNo()
        }
    }

    private func mailtoURL(email: String, body: String) -> URL? {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = email
        components.queryItems = [
            URLQueryItem(name: "subject", value: "Tilo feedback"),
            URLQueryItem(name: "body", value: body)
        ]
        return components.url
    }
}

#Preview {
    Color.black
        .ignoresSafeArea()
        .sheet(isPresented: .constant(true)) {
            SatisfactionPromptView(
                onYes: {},
                onNo: {},
                onMaybeLater: { _ in },
                onBackdropDismiss: {}
            )
        }
        .preferredColorScheme(.dark)
}
