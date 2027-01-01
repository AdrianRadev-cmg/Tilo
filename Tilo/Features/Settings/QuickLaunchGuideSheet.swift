//
//  QuickLaunchGuideSheet.swift
//  Tilo
//
//  Compact Settings entry and guide for Action Button, Control Centre, and StandBy.
//

import AppIntents
import SwiftUI

/// Compact Liquid Glass entry into the Quick Launch guide. Free for every user.
struct QuickLaunchEntryCard: View {
    var onOpen: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Button(action: onOpen) {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 8) {
                        entryTitleRow
                    }
                } else {
                    HStack(spacing: 12) {
                        entryTitleRow
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundColor(.white.opacity(0.45))
                            .accessibilityHidden(true)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(entryGlassBackground)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Quick Launch, Action Button, Control Centre, and StandBy")
        .accessibilityHint("Double tap to see how to open Tilo in one step")
    }

    private var entryTitleRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "button.horizontal.top.press")
                .font(.body.weight(.semibold))
                .foregroundColor(.white)
                .frame(width: 28, height: 28)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text("Quick Launch")
                    .font(.headline)
                    .foregroundColor(.white)
                Text("Action Button, Control Centre, and StandBy")
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.65))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// Matches Settings `glassCardBackground`. No outer clipShape, so the drop shadow is never sliced.
    private var entryGlassBackground: some View {
        Color.clear
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 16))
            .shadow(color: Color.black.opacity(0.2), radius: 8, x: 0, y: 4)
    }
}

/// Minimalist guide for Action Button, Control Centre, and StandBy.
struct QuickLaunchGuideSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var entitlements = ProEntitlementManager.shared

    var body: some View {
        NavigationStack {
            ZStack {
                canvas
                VStack(spacing: 16) {
                    topBar
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 16) {
                            introCopy
                            guideCard(
                                icon: "button.horizontal.top.press",
                                title: "Action Button",
                                detail: "Open Settings, tap Action Button, then choose Shortcut or Controls. Pick Scan a Price or Open Tilo."
                            )
                            guideCard(
                                icon: "switch.2",
                                title: "Control Centre",
                                detail: "Swipe down from the top-right corner, touch and hold, then add Scan Price or Tilo Convert. The same controls sit on the Lock Screen."
                            )
                            standByCard
                            shortcutsRow
                        }
                        .padding(.bottom, 12)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 16)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .preferredColorScheme(.dark)
        .environment(\.locale, Locale(identifier: "en_GB"))
        .accessibilityAddTraits(.isModal)
    }

    private var canvas: some View {
        LinearGradient(
            gradient: Gradient(stops: [
                Gradient.Stop(color: Color(red: 0.18, green: 0.09, blue: 0.38), location: 0.00),
                Gradient.Stop(color: Color(red: 0.21, green: 0.10, blue: 0.42), location: 0.06),
                Gradient.Stop(color: Color(red: 0.24, green: 0.11, blue: 0.48), location: 0.09),
                Gradient.Stop(color: Color(red: 0.13, green: 0.05, blue: 0.26), location: 0.38),
                Gradient.Stop(color: Color(red: 0.08, green: 0.03, blue: 0.15), location: 1.00)
            ]),
            startPoint: .topTrailing,
            endPoint: .bottomLeading
        )
        .overlay(Color.black.opacity(0.30))
        .ignoresSafeArea()
    }

    private var topBar: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text("TILO · QUICK LAUNCH")
                    .font(.caption2.weight(.semibold))
                    .tracking(1.1)
                    .foregroundColor(.white.opacity(0.55))
                    .accessibilityHidden(true)

                Text("Quick Launch")
                    .font(.title.bold())
                    .foregroundColor(.white)
                    .accessibilityAddTraits(.isHeader)
            }

            Spacer(minLength: 8)

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .foregroundColor(.white)
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
                    .background(
                        Color.clear
                            .glassEffect(
                                .regular.tint(Color.white.opacity(0.12)),
                                in: .circle
                            )
                    )
            }
            .buttonStyle(TiloPressableButtonStyle())
            .accessibilityLabel("Close Quick Launch")
            .accessibilityHint("Double tap to return to Settings")
        }
    }

    private var introCopy: some View {
        Text("Open Convert or the price scanner without hunting for the app.")
            .font(.subheadline)
            .foregroundColor(.white.opacity(0.72))
            .fixedSize(horizontal: false, vertical: true)
    }

    private var standByCard: some View {
        let detail = "Charge iPhone on its side, touch and hold the display, then add Tilo StandBy. A tap opens Convert."
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "moon.stars")
                    .font(.body.weight(.semibold))
                    .foregroundColor(.white)
                    .frame(width: 28, height: 28)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text("StandBy")
                            .font(.headline)
                            .foregroundColor(.white)
                        if !entitlements.isPro {
                            ProBadge()
                        }
                    }
                    Text(detail)
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.72))
                        .fixedSize(horizontal: false, vertical: true)
                    Text(entitlements.isPro ? "Included with Tilo Pro" : "StandBy rates are included with Tilo Pro")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.55))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color.clear
                .glassEffect(.regular, in: .rect(cornerRadius: 16))
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(entitlements.isPro
            ? "StandBy. \(detail) Included with Tilo Pro."
            : "StandBy. \(detail) Included with Tilo Pro.")
    }

    private func guideCard(icon: String, title: String, detail: String) -> some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 10) {
                    guideHeader(icon: icon, title: title)
                    Text(detail)
                        .font(.subheadline)
                        .foregroundColor(.white.opacity(0.72))
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: icon)
                        .font(.body.weight(.semibold))
                        .foregroundColor(.white)
                        .frame(width: 28, height: 28)
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(title)
                            .font(.headline)
                            .foregroundColor(.white)
                        Text(detail)
                            .font(.subheadline)
                            .foregroundColor(.white.opacity(0.72))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color.clear
                .glassEffect(.regular, in: .rect(cornerRadius: 16))
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title). \(detail)")
    }

    private func guideHeader(icon: String, title: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .foregroundColor(.white)
                .frame(width: 28, height: 28)
                .accessibilityHidden(true)
            Text(title)
                .font(.headline)
                .foregroundColor(.white)
        }
    }

    private var shortcutsRow: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Add a shortcut")
                .font(.headline)
                .foregroundColor(.white)
            Text("Use Shortcuts to place Scan a Price or Convert Currency on the Action Button.")
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)

            ShortcutsLink()
                .shortcutsLinkStyle(.dark)
                .frame(minHeight: 44)
                .accessibilityLabel("Open Tilo shortcuts")
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color.clear
                .glassEffect(.regular, in: .rect(cornerRadius: 16))
        )
    }
}

#Preview("Quick Launch card") {
    ZStack {
        Color("grey800").ignoresSafeArea()
        QuickLaunchEntryCard(onOpen: {})
            .padding()
    }
    .preferredColorScheme(.dark)
}

#Preview("Quick Launch guide") {
    QuickLaunchGuideSheet()
}
