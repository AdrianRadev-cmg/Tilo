//
//  ReviewPromptManager.swift
//  Tilo
//
//  Eligibility, cooldown, and persistence for the satisfaction / review prompt.
//

import Foundation

/// Decides when the satisfaction prompt may appear and records the outcome.
final class ReviewPromptManager {
    static let shared = ReviewPromptManager()

    static let minimumConversions = 3
    static let minimumSessions = 2
    static let minimumSessionsWithConversions = 2
    static let deferralCooldown: TimeInterval = 7 * 24 * 60 * 60
    static let maximumDeferrals = 2

    private let defaults = UserDefaults.standard
    private let usage = AppUsageTracker.shared

    private enum Keys {
        static let hasPromptedForReview = "hasPromptedForReview"
        static let deferralCount = "reviewPromptDeferralCount"
        static let lastDeferredAt = "reviewPromptLastDeferredAt"
        static let sessionCountAtDeferral = "reviewPromptSessionCountAtDeferral"
    }

    private init() {}

    var hasCompletedPrompt: Bool {
        defaults.bool(forKey: Keys.hasPromptedForReview)
    }

    var deferralCount: Int {
        defaults.integer(forKey: Keys.deferralCount)
    }

    /// Genuine usage: at least 3 completed conversions spanning at least 2 sessions.
    var isEligible: Bool {
        guard !hasCompletedPrompt else { return false }
        guard deferralCount < Self.maximumDeferrals else { return false }
        guard usage.completedConversionCount >= Self.minimumConversions else { return false }
        guard usage.distinctSessionCount >= Self.minimumSessions else { return false }
        guard usage.sessionsWithConversions >= Self.minimumSessionsWithConversions else { return false }

        if deferralCount > 0 {
            guard let lastDeferredAt = defaults.object(forKey: Keys.lastDeferredAt) as? Date else {
                return false
            }
            guard Date().timeIntervalSince(lastDeferredAt) >= Self.deferralCooldown else {
                return false
            }

            let sessionCountAtDeferral = defaults.integer(forKey: Keys.sessionCountAtDeferral)
            guard usage.distinctSessionCount > sessionCountAtDeferral else {
                return false
            }
        }

        return true
    }

    /// Explicit Yes / Not really — never show the prompt again.
    func markCompleted() {
        defaults.set(true, forKey: Keys.hasPromptedForReview)
    }

    /// Neutral dismissal (Maybe later or backdrop). Does not burn `hasPromptedForReview`.
    func recordNeutralDismissal() {
        defaults.set(deferralCount + 1, forKey: Keys.deferralCount)
        defaults.set(Date(), forKey: Keys.lastDeferredAt)
        defaults.set(usage.distinctSessionCount, forKey: Keys.sessionCountAtDeferral)
    }
}
