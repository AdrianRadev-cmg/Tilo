//
//  TiloAppIntents.swift
//  Tilo
//
//  Action Button, Siri, and Shortcuts intents for Convert, Scan, Landing Mode,
//  and offline quick conversion.
//

import AppIntents
import Foundation

// MARK: - Open Convert

struct OpenTiloConverterIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Tilo"
    static var description = IntentDescription("Opens Tilo on the Convert tab.")
    static var openAppWhenRun = true
    static var isDiscoverable = true

    @MainActor
    func perform() async throws -> some IntentResult {
        AppNavigationRouter.shared.open(.convert)
        return .result()
    }
}

// MARK: - Open Price Scanner

struct OpenPriceScannerIntent: AppIntent {
    static var title: LocalizedStringResource = "Scan a Price"
    static var description = IntentDescription("Opens Tilo and starts the camera price-tag scanner.")
    static var openAppWhenRun = true
    static var isDiscoverable = true

    @MainActor
    func perform() async throws -> some IntentResult {
        AppNavigationRouter.shared.open(.scan)
        return .result()
    }
}

// MARK: - Open Landing Mode

struct OpenLandingModeIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Landing Mode"
    static var description = IntentDescription("Opens Tilo Landing Mode.")
    static var openAppWhenRun = true
    static var isDiscoverable = true

    @MainActor
    func perform() async throws -> some IntentResult {
        AppNavigationRouter.shared.open(.landing)
        return .result()
    }
}

// MARK: - Quick Convert

struct QuickConvertAmountIntent: AppIntent {
    static var title: LocalizedStringResource = "Convert Currency"
    static var description = IntentDescription("Converts an amount using Tilo's cached offline rates.")
    static var openAppWhenRun = false
    static var isDiscoverable = true

    @Parameter(title: "Amount", requestValueDialog: "How much would you like to convert?")
    var amount: Double

    @Parameter(title: "From currency")
    var fromCode: String?

    @Parameter(title: "To currency")
    var toCode: String?

    static var parameterSummary: some ParameterSummary {
        Summary("Convert \(\.$amount) from \(\.$fromCode) to \(\.$toCode)")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        guard amount.isFinite, amount > 0 else {
            let message = "Enter an amount greater than zero."
            return .result(value: message, dialog: IntentDialog(stringLiteral: message))
        }

        guard let result = TiloQuickConvert.perform(
            amount: amount,
            fromCode: fromCode,
            toCode: toCode
        ) else {
            let message = "Open Tilo to refresh rates, then try again."
            return .result(value: message, dialog: IntentDialog(stringLiteral: message))
        }

        return .result(
            value: result.dialog,
            dialog: IntentDialog(stringLiteral: result.dialog)
        )
    }
}

// MARK: - Shortcuts

struct TiloShortcutsProvider: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: OpenPriceScannerIntent(),
            phrases: [
                "Scan a price with \(.applicationName)",
                "Scan a price tag with \(.applicationName)",
                "Open the price scanner in \(.applicationName)"
            ],
            shortTitle: "Scan Price",
            systemImageName: "camera.viewfinder"
        )
        AppShortcut(
            intent: OpenTiloConverterIntent(),
            phrases: [
                "Open \(.applicationName)",
                "Open Convert in \(.applicationName)",
                "Show the converter in \(.applicationName)"
            ],
            shortTitle: "Open Tilo",
            systemImageName: "arrow.left.arrow.right"
        )
        AppShortcut(
            intent: QuickConvertAmountIntent(),
            phrases: [
                "Convert currency with \(.applicationName)",
                "Convert an amount with \(.applicationName)",
                "Quick convert with \(.applicationName)"
            ],
            shortTitle: "Convert Currency",
            systemImageName: "arrow.left.arrow.right.circle"
        )
        AppShortcut(
            intent: OpenLandingModeIntent(),
            phrases: [
                "Open Landing Mode with \(.applicationName)",
                "Show Landing Mode in \(.applicationName)",
                "Start Landing Mode with \(.applicationName)"
            ],
            shortTitle: "Landing Mode",
            systemImageName: "lock.iphone"
        )
    }
}
