//
//  AppIconPickerView.swift
//  Tilo
//
//  Minimal 3×2 Liquid Glass picker for Tilo's alternate Home Screen icons.
//

import SwiftUI

struct AppIconPickerView: View {
    @State private var entitlements = ProEntitlementManager.shared
    @State private var selected = AppIconOption.current
    @State private var errorMessage: String?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let columns = [
        GridItem(.flexible(), spacing: 20),
        GridItem(.flexible(), spacing: 20),
        GridItem(.flexible(), spacing: 20)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("App icon")
                            .font(.headline)
                            .foregroundColor(.white)
                        if !entitlements.isPro {
                            ProBadge()
                        }
                    }
                } else {
                    HStack(spacing: 8) {
                        Text("App icon")
                            .font(.headline)
                            .foregroundColor(.white)

                        if !entitlements.isPro {
                            ProBadge()
                        }

                        Spacer()
                    }
                }
            }

            Text("Choose a quieter mark for your Home Screen.")
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.62))
                .fixedSize(horizontal: false, vertical: true)

            LazyVGrid(columns: columns, spacing: 20) {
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
        .padding(16)
        .background(glassCardBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .onAppear {
            selected = AppIconOption.current
        }
        .sensoryFeedback(.selection, trigger: selected)
        .transaction { transaction in
            if reduceMotion {
                transaction.animation = nil
            }
        }
    }

    private func iconCell(_ option: AppIconOption) -> some View {
        let isSelected = selected == option
        let isLocked = option.requiresPro && !entitlements.isPro

        return Button {
            handleTap(option)
        } label: {
            VStack(spacing: 8) {
                ZStack(alignment: .topTrailing) {
                    Image(option.previewImageName)
                        .resizable()
                        .aspectRatio(1, contentMode: .fit)
                        .frame(width: 64, height: 64)
                        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .stroke(Color.white.opacity(0.12), lineWidth: 0.5)
                        )
                        .frame(width: 72, height: 72)

                    if isSelected {
                        RoundedRectangle(cornerRadius: 19, style: .continuous)
                            .stroke(Color(red: 127/255, green: 61/255, blue: 224/255), lineWidth: 2)
                            .frame(width: 72, height: 72)
                            .allowsHitTesting(false)

                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(Color(red: 127/255, green: 61/255, blue: 224/255))
                            .background(Circle().fill(Color.white).padding(1))
                            .offset(x: 4, y: -4)
                            .accessibilityHidden(true)
                    }

                    if isLocked {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 18, height: 18)
                            .background(
                                Circle()
                                    .fill(TiloPurpleCTA.solid)
                            )
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                            .offset(x: 2, y: 2)
                            .accessibilityHidden(true)
                    }
                }
                .frame(width: 72, height: 72)

                Text(option.rawValue)
                    .font(.caption.weight(.medium))
                    .foregroundColor(isSelected ? .white : .white.opacity(0.7))
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                    .minimumScaleFactor(0.8)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel(for: option, locked: isLocked))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint(isLocked ? "Double tap to unlock Tilo Pro" : "Double tap to use this app icon")
    }

    private func accessibilityLabel(for option: AppIconOption, locked: Bool) -> String {
        if locked {
            return "\(option.rawValue), Tilo Pro"
        }
        if selected == option {
            return "\(option.rawValue), selected"
        }
        return option.rawValue
    }

    private func handleTap(_ option: AppIconOption) {
        if option.requiresPro && !entitlements.isPro {
            PaywallPresenter.shared.present(source: "app_icons")
            return
        }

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
        RoundedRectangle(cornerRadius: 16)
            .glassEffect(in: .rect(cornerRadius: 16))
            .shadow(color: Color.black.opacity(0.2), radius: 8, x: 0, y: 4)
    }
}

#Preview {
    ZStack {
        Color("grey800").ignoresSafeArea()
        AppIconPickerView()
            .padding()
    }
    .preferredColorScheme(.dark)
}
