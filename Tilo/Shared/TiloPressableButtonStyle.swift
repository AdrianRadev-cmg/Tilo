//
//  TiloPressableButtonStyle.swift
//  Tilo
//
//  Subtle press feedback for plain CTAs, gated on Reduce Motion.
//

import SwiftUI

struct TiloPressableButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect((reduceMotion || !configuration.isPressed) ? 1 : 0.96)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.15), value: configuration.isPressed)
    }
}
