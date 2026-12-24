//
//  ReviewPromptManager.swift
//  Tilo
//
//  Eligibility, cooldown, and persistence for the native review request
//  and the later App Store fallback sheet.
//

import Foundation

/// Decides when Tilo may ask for a review and records the outcome.
final class ReviewPromptManager {
    static let shared = ReviewPromptManager()

    static let minimumConversions = 3
    static let minimumSessions = 2
    static let minimumSessionsWithConversions = 2
    static let deferralCooldown: TimeInterval = 7 * 24 * 60 * 60
    static let maximumDeferrals = 2
    /// Apple’s typical native-prompt cooldown before a write-review fallback is useful.
    static let nativeReviewCooldown: TimeInterval = 122 * 24 * 60 * 60
    static let writeReviewURL = URL(string: "https://apps.apple.com/app/id6757310918?action=write-review")

    private let defaults = UserDefaults.standard
    private let usage = AppUsageTracker.shared

    private enum Keys {
        static let hasPromptedForReview = "hasPromptedForReview"
        static let deferralCount = "reviewPromptDeferralCount"
        static let lastDeferredAt = "reviewPromptLastDeferredAt"
        static let sessionCountAtDeferral = "reviewPromptSessionCountAtDeferral"
        static let lastNativeReviewRequestAt = "lastNativeReviewRequestAt"
    }

    private init() {}

    var hasCompletedPrompt: Bool {
        defaults.bool(forKey: Keys.hasPromptedForReview)
    }

    var deferralCount: Int {
        defaults.integer(forKey: Keys.deferralCount)
    }

    var lastNativeReviewRequestAt: Date? {
        defaults.object(forKey: Keys.lastNativeReviewRequestAt) as? Date
    }

    /// Genuine usage: at least 3 completed conversions spanning at least 2 sessions.
    var hasGenuineUsage: Bool {
        usage.completedConversionCount >= Self.minimumConversions
            && usage.distinctSessionCount >= Self.minimumSessions
            && usage.sessionsWithConversions >= Self.minimumSessionsWithConversions
    }

    /// First ask: call `requestReview()` directly. Never gated on sentiment.
    var shouldRequestNativeReview: Bool {
        !hasCompletedPrompt && hasGenuineUsage && lastNativeReviewRequestAt == nil
    }

    /// Custom sheet after the native request is older than 122 days.
    var shouldShowFallbackSheet: Bool {
        guard !hasCompletedPrompt else { return false }
        guard hasGenuineUsage else { return false }
        guard deferralCount < Self.maximumDeferrals else { return false }
        guard let lastNativeReviewRequestAt else { return false }
        guard Date().timeIntervalSince(lastNativeReviewRequestAt) >= Self.nativeReviewCooldown else {
            return false
        }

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

    /// True while a native request or fallback sheet still needs to run.
    var isReviewFlowPending: Bool {
        shouldRequestNativeReview || shouldShowFallbackSheet
    }

    func recordNativeReviewRequest() {
        defaults.set(Date(), forKey: Keys.lastNativeReviewRequestAt)
    }

    /// Rate Tilo / completed feedback — never show the fallback sheet again.
    func markCompleted() {
        defaults.set(true, forKey: Keys.hasPromptedForReview)
    }

    /// Neutral dismissal (Not now, Close, or swipe). Does not burn `hasPromptedForReview`.
    func recordNeutralDismissal() {
        defaults.set(deferralCount + 1, forKey: Keys.deferralCount)
        defaults.set(Date(), forKey: Keys.lastDeferredAt)
        defaults.set(usage.distinctSessionCount, forKey: Keys.sessionCountAtDeferral)
    }
}
