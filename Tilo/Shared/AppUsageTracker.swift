//
//  AppUsageTracker.swift
//  Tilo
//
//  Persists genuine usage signals used by the review prompt and widget nudge.
//

import Foundation

/// Tracks completed conversions and distinct sessions in `UserDefaults`.
final class AppUsageTracker {
    static let shared = AppUsageTracker()

    private let defaults = UserDefaults.standard

    private enum Keys {
        static let completedConversionCount = "completedConversionCount"
        static let distinctSessionCount = "distinctSessionCount"
        static let sessionsWithConversions = "sessionsWithConversions"
        static let currentSessionRecordedConversion = "currentSessionRecordedConversion"
        static let didSeedSessionCount = "didSeedDistinctSessionCount"
    }

    private init() {}

    var completedConversionCount: Int {
        defaults.integer(forKey: Keys.completedConversionCount)
    }

    var distinctSessionCount: Int {
        defaults.integer(forKey: Keys.distinctSessionCount)
    }

    var sessionsWithConversions: Int {
        defaults.integer(forKey: Keys.sessionsWithConversions)
    }

    /// Call once per cold launch, after `appOpenCount` has been incremented.
    func recordSessionStart() {
        seedSessionCountIfNeeded()

        defaults.set(false, forKey: Keys.currentSessionRecordedConversion)
        defaults.set(distinctSessionCount + 1, forKey: Keys.distinctSessionCount)
    }

    /// Records a successful, user-initiated conversion.
    func recordCompletedConversion() {
        defaults.set(completedConversionCount + 1, forKey: Keys.completedConversionCount)

        if !defaults.bool(forKey: Keys.currentSessionRecordedConversion) {
            defaults.set(true, forKey: Keys.currentSessionRecordedConversion)
            defaults.set(sessionsWithConversions + 1, forKey: Keys.sessionsWithConversions)
        }
    }

    /// Existing installs already have `appOpenCount`; seed session history once so
    /// returning users are not treated as being on session 1 after this update.
    private func seedSessionCountIfNeeded() {
        guard !defaults.bool(forKey: Keys.didSeedSessionCount) else { return }

        let existingOpens = defaults.integer(forKey: "appOpenCount")
        // `appOpenCount` is incremented before this method runs, so subtract the current launch.
        let priorSessions = max(0, existingOpens - 1)
        if distinctSessionCount == 0 && priorSessions > 0 {
            defaults.set(priorSessions, forKey: Keys.distinctSessionCount)
        }

        defaults.set(true, forKey: Keys.didSeedSessionCount)
    }
}
