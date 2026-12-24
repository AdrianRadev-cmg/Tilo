//
//  TiloPurpleCTA.swift
//  Tilo
//
//  Fixed purple CTA fill. Avoids dark-mode primary500, which resolves to white.
//

import SwiftUI

enum TiloPurpleCTA {
    static let gradient = LinearGradient(
        colors: [
            Color(red: 0.50, green: 0.24, blue: 0.88),
            Color(red: 0.38, green: 0.16, blue: 0.72)
        ],
        startPoint: .top,
        endPoint: .bottom
    )

    static let solid = Color(red: 0.36, green: 0.22, blue: 0.75) // #5C39BF
}
