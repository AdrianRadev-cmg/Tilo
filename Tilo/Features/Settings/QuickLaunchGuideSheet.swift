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
    var onClose: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
                                detail: "Open Settings, tap Action Button, then choose Shortcut. Pick Scan a Price or Open Tilo."
                            )
                            guideCard(
                                icon: "switch.2",
                                title: "Control Centre",
                                detail: "Swipe down from the top-right corner, touch and hold, then add Scan Price or Tilo Convert. The same controls sit on the Lock Screen."
                            )
                            guideCard(
                                icon: "moon.stars",
                                title: "StandBy",
                                detail: "Charge iPhone on its side, touch and hold the display, then add Tilo StandBy. A tap opens Convert."
                            )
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
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(1.1)
                    .foregroundColor(.white.opacity(0.55))
                    .accessibilityAddTraits(.isHeader)

                Text("Quick Launch")
                    .font(.title.bold())
                    .foregroundColor(.white)
                    .accessibilityAddTraits(.isHeader)
            }

            Spacer(minLength: 8)

            Button {
                close()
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
                .shortcutsLinkStyle(.automatic)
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

    private func close() {
        onClose()
        dismiss()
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
    QuickLaunchGuideSheet(onClose: {})
}
