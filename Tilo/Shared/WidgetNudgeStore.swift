//
//  WidgetNudgeStore.swift
//  Tilo
//
//  Persistence and presentation state for the Convert-tab widget discovery nudge.
//

import Foundation

/// Presentation states for the widget nudge. PR 3 can swap CTAs without restructuring the view.
enum WidgetNudgeState: Equatable {
    /// Free user who has not installed a widget yet.
    case freeDiscovery
    /// Early adopter with complimentary access.
    case grandfathered
    /// Free user for whom widgets will sit behind Pro in a later PR.
    case proLocked
    /// Paid Pro user.
    case proUnlocked
}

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

    /// Current entitlement mapping. StoreKit 2 wiring lands in PR 3.
    static var currentState: WidgetNudgeState {
        if defaults.bool(forKey: "isEarlyAdopter") {
            return .grandfathered
        }
        if Analytics.currentIsPro {
            return .proUnlocked
        }
        // Widgets remain free in PR 1, so non-Pro users still see discovery.
        // PR 3 can return `.proLocked` here once widgets sit behind the paywall.
        return .freeDiscovery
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
