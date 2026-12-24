//
//  PaywallPalette.swift
//  Tilo
//
//  Obsidian paywall colour tokens and the luminous white CTA press style.
//

import SwiftUI

enum PaywallPalette {
    static let obsidian = Color.black
    static let ink = Color(hex: "#050508")
    static let offerFill = Color(hex: "#0D0D14")
    static let champagne = Color(hex: "#E8C67A")
    static let titanium = Color(hex: "#D4D8E2")
    static let emerald = Color(hex: "#34D399")
    static let cobalt = Color(hex: "#60A5FA")
    static let error = Color(hex: "#FCA5A5")
    static let amber = Color(hex: "#F59E0B")
    static let rose = Color(hex: "#EC4899")
    static let indigo = Color(hex: "#6366F1")
    static let teal = Color(hex: "#14B8A6")
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        let red = Double((value >> 16) & 0xFF) / 255
        let green = Double((value >> 8) & 0xFF) / 255
        let blue = Double(value & 0xFF) / 255
        self.init(red: red, green: green, blue: blue)
    }
}

struct PaywallWhiteCTAStyle: ButtonStyle {
    var isEnabled: Bool
    var reduceMotion: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && isEnabled && !reduceMotion ? 0.96 : 1)
            .opacity(isEnabled ? 1 : 0.75)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: configuration.isPressed)
    }
}
