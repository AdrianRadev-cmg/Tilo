//
//  TiloControlIntents.swift
//  TiloWidget
//
//  Widget-side copies of the open-app intents used by Control Centre controls.
//  The matching types in the main app perform the actual navigation.
//

import AppIntents
import Foundation

struct OpenTiloConverterIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Tilo"
    static var description = IntentDescription("Opens Tilo on the Convert tab.")
    static var openAppWhenRun = true
    static var isDiscoverable = true

    func perform() async throws -> some IntentResult {
        TiloPendingRoute.store(.convert)
        return .result()
    }
}

struct OpenPriceScannerIntent: AppIntent {
    static var title: LocalizedStringResource = "Scan a Price"
    static var description = IntentDescription("Opens Tilo and starts the camera price-tag scanner.")
    static var openAppWhenRun = true
    static var isDiscoverable = true

    func perform() async throws -> some IntentResult {
        TiloPendingRoute.store(.scan)
        return .result()
    }
}
