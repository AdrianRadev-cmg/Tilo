//
//  Analytics.swift
//  Tilo
//
//  Aptabase analytics integration for tracking app usage
//  Native implementation - no external SDK required
//

import Foundation
import UIKit

/// Analytics wrapper for Aptabase
/// Usage: Analytics.shared.track("event_name", with: ["key": "value"])
final class Analytics {
    static let shared = Analytics()
    
    private let appKey = "A-EU-7589395908"
    private let baseURL = "https://eu.aptabase.com"  // EU region based on app key prefix
    private var sessionId: String
    private let isDebug: Bool
    private var sessionStartTime: Date?
    private let widgetFlushLock = NSLock()
    
    private init() {
        // Generate a unique session ID
        self.sessionId = UUID().uuidString
        
        #if DEBUG
        self.isDebug = true
        #else
        self.isDebug = false
        #endif
    }
    
    /// Initialize analytics - call this once on app launch
    func initialize() {
        // Generate new session ID on each app launch
        sessionId = UUID().uuidString
        sessionStartTime = Date()
        debugLog("📊 Analytics initialized (session: \(sessionId.prefix(8))...)")
        
        // Flush any pending widget events
        flushPendingWidgetEvents()
        
        // Track session start
        track(Event.sessionStarted)
    }
    
    /// Call when app goes to background
    func trackSessionEnd() {
        guard let startTime = sessionStartTime else { return }
        
        let duration = Int(Date().timeIntervalSince(startTime))
        track(Event.sessionEnded, with: [
            "duration_seconds": duration
        ])
    }
    
    /// Send any widget events stored in the App Group, including `widget_installed`.
    /// Safe to call on cold launch and whenever the app returns to the foreground.
    func flushPendingWidgetEvents() {
        widgetFlushLock.lock()
        let widgetEvents = SharedCurrencyDataManager.shared.flushWidgetEvents()
        widgetFlushLock.unlock()
        
        if !widgetEvents.isEmpty {
            debugLog("📊 Flushing \(widgetEvents.count) widget events")
            
            for event in widgetEvents {
                // Send each widget event with its original timestamp
                var props = event.properties
                props["event_source"] = "widget"
                props["original_timestamp"] = ISO8601DateFormatter().string(from: event.timestamp)
                track(event.eventName, with: props)
            }
        }
    }
    
    /// Track an event with optional properties
    func track(_ event: String, with properties: [String: Any]? = nil) {
        // Build the event payload
        var payload: [String: Any] = [
            "timestamp": ISO8601DateFormatter().string(from: Date()),
            "sessionId": sessionId,
            "eventName": event,
            "systemProps": [
                "isDebug": isDebug,
                "osName": "iOS",
                "osVersion": UIDevice.current.systemVersion,
                "appVersion": Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "unknown",
                "appBuildNumber": Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "unknown",
                "deviceModel": UIDevice.current.model,
                "locale": Locale.current.identifier,
                "sdkVersion": "aptabase-swift@0.3.0"
            ]
        ]
        
        if let properties = properties {
            // Convert all values to strings for consistency
            var stringProps: [String: String] = [:]
            for (key, value) in properties {
                stringProps[key] = String(describing: value)
            }
            payload["props"] = stringProps
        }
        
        // Send event asynchronously
        sendEvent(payload)
        
        debugLog("📊 Event: \(event)" + (properties != nil ? " \(properties!)" : ""))
    }
    
    private func sendEvent(_ payload: [String: Any]) {
        // Skip analytics in debug builds (Xcode development)
        #if DEBUG
        debugLog("📊 [SKIPPED - DEBUG BUILD] Event: \(payload["eventName"] ?? "unknown")")
        return
        #endif
        
        // Skip analytics on simulator
        #if targetEnvironment(simulator)
        debugLog("📊 [SKIPPED - SIMULATOR] Event: \(payload["eventName"] ?? "unknown")")
        return
        #endif
        
        guard let url = URL(string: "\(baseURL)/api/v0/event") else { return }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(appKey, forHTTPHeaderField: "App-Key")
        
        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        } catch {
            debugLog("📊 Analytics error: \(error)")
            return
        }
        
        URLSession.shared.dataTask(with: request) { data, response, error in
            if let error = error {
                debugLog("📊 Analytics send error: \(error.localizedDescription)")
                return
            }
            
            // Debug: Log response status
            if let httpResponse = response as? HTTPURLResponse {
                if httpResponse.statusCode != 200 && httpResponse.statusCode != 204 {
                    debugLog("📊 Analytics response: \(httpResponse.statusCode)")
                    if let data = data, let body = String(data: data, encoding: .utf8) {
                        debugLog("📊 Response body: \(body)")
                    }
                }
            }
        }.resume()
    }
}

// MARK: - Event Names (for consistency)
extension Analytics {
    enum Event {
        // App lifecycle & sessions
        static let appOpened = "app_opened"
        static let appBackgrounded = "app_backgrounded"
        static let sessionStarted = "session_started"
        static let sessionEnded = "session_ended"
        
        // Tab navigation
        static let tabChanged = "tab_changed"
        
        // Conversions
        static let conversionPerformed = "conversion_performed"
        static let manualAmountEntered = "manual_amount_entered"
        static let swapButtonTapped = "swap_button_tapped"
        
        // Quick conversion chips
        static let quickChipTapped = "quick_chip_tapped"
        
        // Currency selector
        static let currencySelectorOpened = "currency_selector_opened"
        static let currencySearched = "currency_searched"
        static let currencySelected = "currency_selected"
        
        // Chart
        static let chartInteraction = "chart_interaction"
        
        // Price guide
        static let priceGuideViewed = "price_guide_viewed"
        static let priceGuideScrolled = "price_guide_scrolled"
        static let widgetGuideOpened = "widget_guide_opened"
        
        // Review flow - Satisfaction prompt
        static let satisfactionPromptShown = "satisfaction_prompt_shown"
        static let satisfactionYesTapped = "satisfaction_yes_tapped"
        static let satisfactionNoTapped = "satisfaction_no_tapped"
        static let satisfactionPromptDismissed = "satisfaction_prompt_dismissed"
        
        // Review flow - Native iOS prompt (Note: Apple doesn't allow tracking user actions inside the native prompt)
        static let nativeReviewPromptShown = "native_review_prompt_shown"
        
        // Widget
        static let widgetDisplayed = "widget_displayed"
        static let widgetInstalled = "widget_installed"  // First display per size
        static let widgetTapped = "widget_tapped"
        static let widgetNudgeShown = "widget_nudge_shown"
        static let widgetNudgeTapped = "widget_nudge_tapped"
        
        // Paywall & purchases (v1.5 funnel)
        static let paywallShown = "paywall_shown"
        static let purchaseStarted = "purchase_started"
        static let purchaseCompleted = "purchase_completed"
        static let paywallDismissed = "paywall_dismissed"
        static let purchaseFailed = "purchase_failed"
        static let restoreCompleted = "restore_completed"
        
        // Errors
        static let errorShown = "error_shown"
        static let offlineModeEntered = "offline_mode_entered"
        static let offlineModeExited = "offline_mode_exited"

        // Camera scanner — counts only; never the scanned text or image
        static let cameraScannerOpened = "camera_scanner_opened"
        static let cameraPriceApplied = "camera_price_applied"

        // Pocket banknotes and Wallet cheat-sheet
        static let banknoteStackOpened = "banknote_stack_opened"
        static let banknoteTotalApplied = "banknote_total_applied"
        static let walletPassRequested = "wallet_pass_requested"

        // Markup Shield / Terminal Check
        static let terminalCheckEvaluated = "terminal_check_evaluated"
        static let cardFeePresetChanged = "card_fee_preset_changed"

        // Landing Mode Live Activity
        static let landingModeStarted = "landing_mode_started"
        static let landingModeEnded = "landing_mode_ended"
    }
}

// MARK: - Entitlement helpers
extension Analytics {
    /// Reads the shared App Group flag written by `ProEntitlementManager`.
    static var currentIsPro: Bool {
        UserDefaults.shared.bool(forKey: "isPro")
    }
}

// MARK: - Tracking helpers
extension Analytics {
    func trackAppOpened(openCount: Int, isEarlyAdopter: Bool, isPro: Bool = Analytics.currentIsPro) {
        track(Event.appOpened, with: [
            "open_count": openCount,
            "is_early_adopter": isEarlyAdopter,
            "is_pro": isPro
        ])
    }
    
    func trackSatisfactionPromptShown(conversionCount: Int, sessionCount: Int) {
        track(Event.satisfactionPromptShown, with: [
            "conversion_count": conversionCount,
            "session_count": sessionCount
        ])
    }
    
    func trackSatisfactionYesTapped() {
        track(Event.satisfactionYesTapped, with: [
            "dismiss_method": "yes_button"
        ])
    }
    
    func trackSatisfactionNoTapped() {
        track(Event.satisfactionNoTapped, with: [
            "dismiss_method": "no_button"
        ])
    }
    
    func trackSatisfactionPromptDismissed(method: String) {
        track(Event.satisfactionPromptDismissed, with: [
            "dismiss_method": method
        ])
    }
    
    func trackWidgetNudgeShown() {
        track(Event.widgetNudgeShown)
    }
    
    func trackWidgetNudgeTapped(action: String) {
        track(Event.widgetNudgeTapped, with: [
            "action": action
        ])
    }
    
    func trackPaywallShown(source: String? = nil, isPro: Bool = Analytics.currentIsPro) {
        var props: [String: Any] = ["is_pro": isPro]
        if let source {
            props["source"] = source
        }
        track(Event.paywallShown, with: props)
    }
    
    func trackPurchaseStarted(productId: String? = nil, isPro: Bool = Analytics.currentIsPro) {
        var props: [String: Any] = ["is_pro": isPro]
        if let productId {
            props["product_id"] = productId
        }
        track(Event.purchaseStarted, with: props)
    }
    
    func trackPurchaseCompleted(productId: String? = nil, isPro: Bool = Analytics.currentIsPro) {
        var props: [String: Any] = ["is_pro": isPro]
        if let productId {
            props["product_id"] = productId
        }
        track(Event.purchaseCompleted, with: props)
    }
    
    func trackPaywallDismissed(source: String? = nil, isPro: Bool = Analytics.currentIsPro) {
        var props: [String: Any] = ["is_pro": isPro]
        if let source {
            props["source"] = source
        }
        track(Event.paywallDismissed, with: props)
    }
    
    func trackPurchaseFailed(reason: String? = nil, productId: String? = nil, isPro: Bool = Analytics.currentIsPro) {
        var props: [String: Any] = ["is_pro": isPro]
        if let reason {
            props["reason"] = reason
        }
        if let productId {
            props["product_id"] = productId
        }
        track(Event.purchaseFailed, with: props)
    }
    
    func trackRestoreCompleted(isPro: Bool = Analytics.currentIsPro) {
        track(Event.restoreCompleted, with: [
            "is_pro": isPro
        ])
    }

    func trackCameraScannerOpened(fromCurrency: String, toCurrency: String) {
        track(Event.cameraScannerOpened, with: [
            "from_currency": fromCurrency,
            "to_currency": toCurrency
        ])
    }

    func trackCameraPriceApplied(fromCurrency: String, toCurrency: String) {
        track(Event.cameraPriceApplied, with: [
            "from_currency": fromCurrency,
            "to_currency": toCurrency
        ])
    }

    func trackBanknoteStackOpened(fromCurrency: String, toCurrency: String) {
        track(Event.banknoteStackOpened, with: [
            "from_currency": fromCurrency,
            "to_currency": toCurrency
        ])
    }

    func trackBanknoteTotalApplied(fromCurrency: String, toCurrency: String) {
        track(Event.banknoteTotalApplied, with: [
            "from_currency": fromCurrency,
            "to_currency": toCurrency
        ])
    }

    func trackWalletPassRequested(fromCurrency: String, toCurrency: String) {
        track(Event.walletPassRequested, with: [
            "from_currency": fromCurrency,
            "to_currency": toCurrency
        ])
    }

    func trackTerminalCheckEvaluated(
        localCurrency: String,
        homeCurrency: String,
        feePercent: Double,
        verdict: String
    ) {
        track(Event.terminalCheckEvaluated, with: [
            "local_currency": localCurrency,
            "home_currency": homeCurrency,
            "fee_percent": feePercent,
            "verdict": verdict
        ])
    }

    func trackCardFeePresetChanged(preset: String, feePercent: Double) {
        track(Event.cardFeePresetChanged, with: [
            "preset": preset,
            "fee_percent": feePercent
        ])
    }

    func trackLandingModeStarted(sourceCurrency: String, targetCurrency: String, cardFeePercent: Double) {
        track(Event.landingModeStarted, with: [
            "from_currency": sourceCurrency,
            "to_currency": targetCurrency,
            "fee_percent": cardFeePercent
        ])
    }

    func trackLandingModeEnded(sourceCurrency: String, targetCurrency: String) {
        track(Event.landingModeEnded, with: [
            "from_currency": sourceCurrency,
            "to_currency": targetCurrency
        ])
    }
}
