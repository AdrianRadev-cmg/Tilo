//
//  TiloControlWidgets.swift
//  TiloWidget
//
//  iOS 26 Control Centre, Lock Screen, and Action Button controls.
//

import AppIntents
import SwiftUI
import WidgetKit

@available(iOS 18.0, *)
struct QuickScanControlWidget: ControlWidget {
    static let kind = "com.adriyanradev.Tilo.QuickScanControl"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind) {
            ControlWidgetButton(action: OpenPriceScannerIntent()) {
                Label("Scan Price", systemImage: "camera.viewfinder")
            }
        }
        .displayName("Scan Price")
        .description("Open Tilo and scan a price tag or menu.")
    }
}

@available(iOS 18.0, *)
struct QuickConvertControlWidget: ControlWidget {
    static let kind = "com.adriyanradev.Tilo.QuickConvertControl"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind) {
            ControlWidgetButton(action: OpenTiloConverterIntent()) {
                Label("Tilo Convert", systemImage: "arrow.left.arrow.right")
            }
        }
        .displayName("Tilo Convert")
        .description("Open Tilo on the Convert tab.")
    }
}
