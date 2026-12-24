//
//  LandingModeManager.swift
//  Tilo
//
//  Starts, updates, and ends the Landing Mode Live Activity, and persists
//  whether a Lock Screen pin is currently running.
//

import ActivityKit
import Foundation
import Observation

@MainActor
@Observable
final class LandingModeManager {
    static let shared = LandingModeManager()

    private(set) var isActive = false
    private(set) var sourceCode = "GBP"
    private(set) var targetCode = "JPY"
    private(set) var sourceSymbol = "£"
    private(set) var targetSymbol = "¥"
    private(set) var destinationLabel = "Japan"
    private(set) var rate: Double = 0
    private(set) var isOffline = false
    private(set) var cardFeePercent: Double = 0
    private(set) var autoDetectOnArrival = false
    private(set) var lastDetectedCountryCode: String?
    private(set) var statusMessage: String?
    var pendingDetectedCurrencyCode: String?
    private(set) var convertDeepLinkTick = 0

    private var activity: Activity<TiloLiveActivityAttributes>?
    private let defaults: UserDefaults
    private let arrivalDetector = LandingArrivalDetector()

    private enum Keys {
        static let isActive = "landingMode.isActive"
        static let sourceCode = "landingMode.sourceCode"
        static let targetCode = "landingMode.targetCode"
        static let sourceSymbol = "landingMode.sourceSymbol"
        static let targetSymbol = "landingMode.targetSymbol"
        static let destinationLabel = "landingMode.destinationLabel"
        static let rate = "landingMode.rate"
        static let isOffline = "landingMode.isOffline"
        static let cardFeePercent = "landingMode.cardFeePercent"
        static let autoDetect = "landingMode.autoDetectOnArrival"
        static let lastCountry = "landingMode.lastDetectedCountryCode"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        restorePersistedState()
        arrivalDetector.onCountryDetected = { [weak self] country in
            self?.handleDetectedCountry(country)
        }
        arrivalDetector.onAuthorizationChange = { [weak self] in
            self?.refreshLocationDeniedMessage()
        }
        reattachExistingActivity()
        if autoDetectOnArrival {
            arrivalDetector.start()
        }
    }

    var areActivitiesEnabled: Bool {
        ActivityAuthorizationInfo().areActivitiesEnabled
    }

    var liveActivitiesNeedSettings: Bool {
        !isSimulator && !areActivitiesEnabled
    }

    var locationNeedsSettings: Bool {
        switch arrivalDetector.authorizationStatus {
        case .denied, .restricted:
            return autoDetectOnArrival
        default:
            return false
        }
    }

    var showsOpenSettingsButton: Bool {
        liveActivitiesNeedSettings || locationNeedsSettings
    }

    func requestConvertFromLiveActivity() {
        convertDeepLinkTick += 1
    }

    var isSimulator: Bool {
        #if targetEnvironment(simulator)
        true
        #else
        false
        #endif
    }

    var activePairLabel: String {
        "\(sourceCode) → \(targetCode)"
    }

    var previewAttributes: TiloLiveActivityAttributes {
        TiloLiveActivityAttributes(
            sourceCode: sourceCode,
            targetCode: targetCode,
            sourceSymbol: sourceSymbol,
            targetSymbol: targetSymbol,
            destinationLabel: destinationLabel
        )
    }

    var previewState: TiloLiveActivityAttributes.ContentState {
        TiloLiveActivityCheatSheet.makeContentState(
            rate: max(rate, 0.0001),
            localCurrency: targetCode,
            isOffline: isOffline,
            cardFeePercent: cardFeePercent
        )
    }

    func configurePreview(
        sourceCode: String,
        targetCode: String,
        sourceSymbol: String,
        targetSymbol: String,
        destinationLabel: String,
        rate: Double,
        isOffline: Bool,
        cardFeePercent: Double
    ) {
        guard !isActive else { return }
        self.sourceCode = sourceCode
        self.targetCode = targetCode
        self.sourceSymbol = sourceSymbol
        self.targetSymbol = targetSymbol
        self.destinationLabel = destinationLabel
        self.rate = rate
        self.isOffline = isOffline
        self.cardFeePercent = cardFeePercent
    }

    @discardableResult
    func start(
        sourceCode: String,
        targetCode: String,
        sourceSymbol: String,
        targetSymbol: String,
        destinationLabel: String,
        rate: Double,
        isOffline: Bool,
        cardFeePercent: Double
    ) async -> Bool {
        statusMessage = nil

        guard rate.isFinite, rate > 0 else {
            statusMessage = "Tilo needs a live rate before Landing Mode can pin this pair."
            return false
        }

        applySnapshot(
            sourceCode: sourceCode,
            targetCode: targetCode,
            sourceSymbol: sourceSymbol,
            targetSymbol: targetSymbol,
            destinationLabel: destinationLabel,
            rate: rate,
            isOffline: isOffline,
            cardFeePercent: cardFeePercent
        )

        if isSimulator {
            isActive = true
            persist()
            statusMessage = "Live Activities can be previewed here. Pinning to the Lock Screen works on a physical iPhone."
            Analytics.shared.trackLandingModeStarted(
                sourceCurrency: sourceCode,
                targetCurrency: targetCode,
                cardFeePercent: cardFeePercent
            )
            return true
        }

        guard areActivitiesEnabled else {
            statusMessage = "Live Activities are off for Tilo. Open Settings to allow them, then pin Landing Mode again."
            return false
        }

        await endExistingActivities(except: nil)

        let attributes = previewAttributes
        let state = previewState

        do {
            let requested = try Activity.request(
                attributes: attributes,
                content: .init(state: state, staleDate: nil),
                pushType: nil
            )
            activity = requested
            isActive = true
            persist()
            Analytics.shared.trackLandingModeStarted(
                sourceCurrency: sourceCode,
                targetCurrency: targetCode,
                cardFeePercent: cardFeePercent
            )
            return true
        } catch {
            isActive = false
            persist()
            statusMessage = "Tilo could not pin Landing Mode just now. Please try again in a moment."
            return false
        }
    }

    func refreshIfActive(
        sourceCode: String,
        targetCode: String,
        sourceSymbol: String,
        targetSymbol: String,
        destinationLabel: String? = nil,
        rate: Double,
        isOffline: Bool,
        cardFeePercent: Double
    ) async {
        guard isActive else { return }
        guard rate.isFinite, rate > 0 else { return }

        let pairChanged = self.sourceCode != sourceCode || self.targetCode != targetCode
        applySnapshot(
            sourceCode: sourceCode,
            targetCode: targetCode,
            sourceSymbol: sourceSymbol,
            targetSymbol: targetSymbol,
            destinationLabel: destinationLabel ?? self.destinationLabel,
            rate: rate,
            isOffline: isOffline,
            cardFeePercent: cardFeePercent
        )
        persist()

        if pairChanged && !isSimulator && areActivitiesEnabled {
            await restartActivityForPairChange()
            return
        }

        guard let activity else { return }
        let state = previewState
        await activity.update(.init(state: state, staleDate: nil))
    }

    func end() async {
        let wasActive = isActive
        if let activity {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
        await endExistingActivities(except: nil)
        activity = nil
        isActive = false
        persist()
        statusMessage = nil
        if wasActive {
            Analytics.shared.trackLandingModeEnded(
                sourceCurrency: sourceCode,
                targetCurrency: targetCode
            )
        }
    }

    func setAutoDetectOnArrival(_ enabled: Bool) {
        autoDetectOnArrival = enabled
        persist()
        if enabled {
            arrivalDetector.start()
            refreshLocationDeniedMessage()
        } else {
            arrivalDetector.stop()
            lastDetectedCountryCode = nil
            pendingDetectedCurrencyCode = nil
            if statusMessage?.contains("Location is off") == true {
                statusMessage = nil
            }
            persist()
        }
    }

    func handleAppBecameActive() {
        reattachExistingActivity()
        if autoDetectOnArrival {
            arrivalDetector.refreshIfAuthorised()
            refreshLocationDeniedMessage()
        }
    }

    func refreshLocationDeniedMessage() {
        guard autoDetectOnArrival else { return }
        switch arrivalDetector.authorizationStatus {
        case .denied, .restricted:
            // The auto-detect card already shows the denied note and Open Settings.
            if statusMessage?.contains("Location is off") == true {
                statusMessage = nil
            }
        case .authorizedWhenInUse, .authorizedAlways:
            if statusMessage?.contains("Location is off") == true {
                statusMessage = nil
            }
        default:
            break
        }
    }

    func consumeDetectedCurrency() -> String? {
        let code = pendingDetectedCurrencyCode
        pendingDetectedCurrencyCode = nil
        return code
    }

    /// Activity attributes are immutable, so a pair change ends the current
    /// Live Activity and requests a fresh one without logging a second start.
    private func restartActivityForPairChange() async {
        await endExistingActivities(except: nil)
        activity = nil
        do {
            let requested = try Activity.request(
                attributes: previewAttributes,
                content: .init(state: previewState, staleDate: nil),
                pushType: nil
            )
            activity = requested
            isActive = true
            persist()
        } catch {
            isActive = false
            persist()
            statusMessage = "Tilo could not update Landing Mode just now. Please pin it again."
        }
    }

    private func handleDetectedCountry(_ countryCode: String) {
        lastDetectedCountryCode = countryCode
        persist()
        guard let currency = CountryCurrencyMapper.currencyCode(forCountry: countryCode) else { return }
        pendingDetectedCurrencyCode = currency
        if let name = CountryCurrencyMapper.countryName(forCountry: countryCode) {
            destinationLabel = name
            persist()
        }
    }

    private func applySnapshot(
        sourceCode: String,
        targetCode: String,
        sourceSymbol: String,
        targetSymbol: String,
        destinationLabel: String,
        rate: Double,
        isOffline: Bool,
        cardFeePercent: Double
    ) {
        self.sourceCode = sourceCode
        self.targetCode = targetCode
        self.sourceSymbol = sourceSymbol
        self.targetSymbol = targetSymbol
        self.destinationLabel = destinationLabel
        self.rate = rate
        self.isOffline = isOffline
        self.cardFeePercent = cardFeePercent
    }

    private func restorePersistedState() {
        isActive = defaults.bool(forKey: Keys.isActive)
        sourceCode = defaults.string(forKey: Keys.sourceCode) ?? sourceCode
        targetCode = defaults.string(forKey: Keys.targetCode) ?? targetCode
        sourceSymbol = defaults.string(forKey: Keys.sourceSymbol) ?? sourceSymbol
        targetSymbol = defaults.string(forKey: Keys.targetSymbol) ?? targetSymbol
        destinationLabel = defaults.string(forKey: Keys.destinationLabel) ?? destinationLabel
        rate = defaults.double(forKey: Keys.rate)
        isOffline = defaults.bool(forKey: Keys.isOffline)
        cardFeePercent = defaults.double(forKey: Keys.cardFeePercent)
        autoDetectOnArrival = defaults.bool(forKey: Keys.autoDetect)
        lastDetectedCountryCode = defaults.string(forKey: Keys.lastCountry)
    }

    private func persist() {
        defaults.set(isActive, forKey: Keys.isActive)
        defaults.set(sourceCode, forKey: Keys.sourceCode)
        defaults.set(targetCode, forKey: Keys.targetCode)
        defaults.set(sourceSymbol, forKey: Keys.sourceSymbol)
        defaults.set(targetSymbol, forKey: Keys.targetSymbol)
        defaults.set(destinationLabel, forKey: Keys.destinationLabel)
        defaults.set(rate, forKey: Keys.rate)
        defaults.set(isOffline, forKey: Keys.isOffline)
        defaults.set(cardFeePercent, forKey: Keys.cardFeePercent)
        defaults.set(autoDetectOnArrival, forKey: Keys.autoDetect)
        defaults.set(lastDetectedCountryCode, forKey: Keys.lastCountry)
    }

    private func reattachExistingActivity() {
        if let existing = Activity<TiloLiveActivityAttributes>.activities.first {
            activity = existing
            isActive = true
            persist()
        } else if isActive && !isSimulator {
            isActive = false
            persist()
        }
    }

    private func endExistingActivities(except keepID: String?) async {
        for existing in Activity<TiloLiveActivityAttributes>.activities where existing.id != keepID {
            await existing.end(nil, dismissalPolicy: .immediate)
        }
    }
}
