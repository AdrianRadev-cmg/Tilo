//
//  WidgetNudgeStore.swift
//  Tilo
//
//  Persistence for the Convert-tab widget discovery nudge.
//

import Foundation

enum WidgetNudgeStore {
    private static let defaults = UserDefaults.standard

    private enum Keys {
        static let hasCompleted = "widgetNudgeHasCompleted"
    }

    static var hasCompleted: Bool {
        defaults.bool(forKey: Keys.hasCompleted)
    }

    static var hasInstalledWidget: Bool {
        SharedCurrencyDataManager.shared.hasInstalledWidget
    }

    static var isEligible: Bool {
        AppUsageTracker.shared.completedConversionCount >= 3
            && !hasInstalledWidget
            && !hasCompleted
    }

    static func markCompleted() {
        defaults.set(true, forKey: Keys.hasCompleted)
    }
}
