//
//  CardFeeSettings.swift
//  Tilo
//
//  Persisted card FX-fee presets for Markup Shield. Default is 0% so
//  existing conversions stay untouched until the user opts in.
//

import Foundation
import Observation

enum CardFeePreset: String, CaseIterable, Identifiable, Sendable {
    case zeroPercent
    case bankStandard
    case custom

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .zeroPercent:
            return "0%"
        case .bankStandard:
            return "+3%"
        case .custom:
            return "Custom %"
        }
    }

    var detailLabel: String {
        switch self {
        case .zeroPercent:
            return "Monzo / Revolut"
        case .bankStandard:
            return "Bank card"
        case .custom:
            return "Custom fee"
        }
    }

    var selectorTitle: String {
        switch self {
        case .zeroPercent:
            return "0% Monzo / Revolut"
        case .bankStandard:
            return "+3% Bank"
        case .custom:
            return "Custom %"
        }
    }

    var builtInPercent: Double? {
        switch self {
        case .zeroPercent:
            return 0
        case .bankStandard:
            return 3
        case .custom:
            return nil
        }
    }
}

@MainActor
@Observable
final class CardFeeSettings {
    static let shared = CardFeeSettings()

    private(set) var preset: CardFeePreset
    private(set) var customPercent: Double
    var includeFeeInMainConverter: Bool {
        didSet { persist() }
    }

    private let defaults: UserDefaults

    private enum Keys {
        static let preset = "markupShield.cardFeePreset"
        static let customPercent = "markupShield.customFeePercent"
        static let includeFee = "markupShield.includeFeeInMainConverter"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        if let raw = defaults.string(forKey: Keys.preset),
           let stored = CardFeePreset(rawValue: raw) {
            preset = stored
        } else {
            preset = .zeroPercent
        }

        if defaults.object(forKey: Keys.customPercent) != nil {
            customPercent = MarkupShieldCalculator.clampFeePercent(
                defaults.double(forKey: Keys.customPercent)
            )
        } else {
            customPercent = 0
        }

        includeFeeInMainConverter = defaults.bool(forKey: Keys.includeFee)
    }

    var feePercent: Double {
        switch preset {
        case .zeroPercent:
            return 0
        case .bankStandard:
            return 3
        case .custom:
            return MarkupShieldCalculator.clampFeePercent(customPercent)
        }
    }

    var appliesFeeToMainConverter: Bool {
        includeFeeInMainConverter && feePercent > 0
    }

    var converterFeeMultiplier: Double {
        appliesFeeToMainConverter ? (1 + feePercent / 100) : 1
    }

    var presetSummary: String {
        switch preset {
        case .zeroPercent:
            return "0% Monzo / Revolut"
        case .bankStandard:
            return "+3% Bank card"
        case .custom:
            return "Custom \(MarkupShieldFormat.percent(feePercent))"
        }
    }

    var homePillLabel: String {
        "+\(MarkupShieldFormat.compactPercent(feePercent)) fee"
    }

    func selectPreset(_ newPreset: CardFeePreset) {
        guard preset != newPreset else { return }
        preset = newPreset
        persist()
    }

    func setCustomPercent(_ value: Double) {
        let clamped = MarkupShieldCalculator.clampFeePercent(value)
        customPercent = clamped
        if preset != .custom {
            preset = .custom
        }
        persist()
    }

    private func persist() {
        defaults.set(preset.rawValue, forKey: Keys.preset)
        defaults.set(customPercent, forKey: Keys.customPercent)
        defaults.set(includeFeeInMainConverter, forKey: Keys.includeFee)
    }
}
