//
//  AppIconPickerView.swift
//  Tilo
//
//  Minimal Liquid Glass picker for Tilo's alternate Home Screen icons.
//

import SwiftUI

struct AppIconPickerView: View {
    @State private var entitlements = ProEntitlementManager.shared
    @State private var selected = AppIconOption.current
    @State private var errorMessage: String?

    private let columns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                Text("App icon")
                    .font(.headline)
                    .foregroundColor(.white)

                if !entitlements.isPro {
                    ProBadge()
                }

                Spacer()
            }

            Text("Choose a quieter mark for your Home Screen.")
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.62))

            LazyVGrid(columns: columns, spacing: 16) {
                ForEach(AppIconOption.allCases) { option in
                    iconCell(option)
                }
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundColor(.white.opacity(0.6))
            }
        }
        .padding(18)
        .background(glassCardBackground)
        .overlay(glassCardHighlight)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .onAppear {
            selected = AppIconOption.current
        }
    }

    private func iconCell(_ option: AppIconOption) -> some View {
        let isSelected = selected == option

        return Button {
            handleTap(option)
        } label: {
            VStack(spacing: 8) {
                Image(option.previewImageName)
                    .resizable()
                    .aspectRatio(1, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(isSelected ? Color.white.opacity(0.85) : Color.white.opacity(0.12), lineWidth: isSelected ? 2 : 0.5)
                    )
                    .shadow(color: Color.black.opacity(0.25), radius: 8, x: 0, y: 4)

                Text(option.rawValue)
                    .font(.caption.weight(isSelected ? .semibold : .medium))
                    .foregroundColor(isSelected ? .white : .white.opacity(0.65))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(option.rawValue)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint(entitlements.isPro ? "Double tap to use this app icon" : "Double tap to unlock Tilo Pro")
    }

    private func handleTap(_ option: AppIconOption) {
        if !entitlements.isPro {
            let generator = UIImpactFeedbackGenerator(style: .light)
            generator.impactOccurred()
            PaywallPresenter.shared.present(source: "app_icons")
            return
        }

        let generator = UISelectionFeedbackGenerator()
        generator.selectionChanged()

        Task {
            do {
                try await AppIconSwitcher.apply(option)
                selected = option
                errorMessage = nil
            } catch {
                errorMessage = "Couldn't change the app icon. Please try again."
            }
        }
    }

    private var glassCardBackground: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20)
                .glassEffect(in: .rect(cornerRadius: 20))
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(red: 20/255, green: 8/255, blue: 58/255).opacity(0.75))
        }
        .shadow(color: Color.black.opacity(0.2), radius: 8, x: 0, y: 4)
    }

    private var glassCardHighlight: some View {
        RoundedRectangle(cornerRadius: 20)
            .fill(
                LinearGradient(
                    colors: [
                        Color.white.opacity(0.08),
                        Color.white.opacity(0.02),
                        Color.clear
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .allowsHitTesting(false)
    }
}

#Preview {
    ZStack {
        Color(red: 0.08, green: 0.03, blue: 0.15).ignoresSafeArea()
        AppIconPickerView()
            .padding()
    }
    .preferredColorScheme(.dark)
}
