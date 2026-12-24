//
//  HomeView.swift
//  Tilo
//
//  Created by Adrian Radev on 12/04/2025.
//

import SwiftUI
import Charts
import WidgetKit
import StoreKit
import UIKit

// Helper extension to dismiss keyboard
extension View {
    func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

// MARK: - Locale-based Currency Defaults
struct LocaleCurrencyDefaults {
    /// Returns the default "from" currency based on user's region
    static func getHomeCurrency() -> (code: String, name: String, flag: String) {
        let regionCode = Locale.current.region?.identifier ?? "US"
        
        switch regionCode {
        // Americas
        case "US": return ("USD", "US Dollar", "🇺🇸")
        case "CA": return ("CAD", "Canadian Dollar", "🇨🇦")
        case "MX": return ("MXN", "Mexican Peso", "🇲🇽")
        case "BR": return ("BRL", "Brazilian Real", "🇧🇷")
        case "AR": return ("ARS", "Argentine Peso", "🇦🇷")
        case "CO": return ("COP", "Colombian Peso", "🇨🇴")
        case "CL": return ("CLP", "Chilean Peso", "🇨🇱")
        case "PE": return ("PEN", "Peruvian Sol", "🇵🇪")
            
        // Europe
        case "GB": return ("GBP", "British Pound", "🇬🇧")
        case "DE", "FR", "IT", "ES", "NL", "BE", "AT", "IE", "PT", "FI", "GR": return ("EUR", "Euro", "🇪🇺")
        case "CH": return ("CHF", "Swiss Franc", "🇨🇭")
        case "SE": return ("SEK", "Swedish Krona", "🇸🇪")
        case "NO": return ("NOK", "Norwegian Krone", "🇳🇴")
        case "DK": return ("DKK", "Danish Krone", "🇩🇰")
        case "PL": return ("PLN", "Polish Zloty", "🇵🇱")
        case "CZ": return ("CZK", "Czech Koruna", "🇨🇿")
        case "HU": return ("HUF", "Hungarian Forint", "🇭🇺")
        case "RO": return ("RON", "Romanian Leu", "🇷🇴")
        case "RU": return ("RUB", "Russian Ruble", "🇷🇺")
        case "UA": return ("UAH", "Ukrainian Hryvnia", "🇺🇦")
        case "TR": return ("TRY", "Turkish Lira", "🇹🇷")
            
        // Asia Pacific
        case "AU": return ("AUD", "Australian Dollar", "🇦🇺")
        case "NZ": return ("NZD", "New Zealand Dollar", "🇳🇿")
        case "JP": return ("JPY", "Japanese Yen", "🇯🇵")
        case "KR": return ("KRW", "South Korean Won", "🇰🇷")
        case "CN": return ("CNY", "Chinese Yuan", "🇨🇳")
        case "HK": return ("HKD", "Hong Kong Dollar", "🇭🇰")
        case "TW": return ("TWD", "Taiwan Dollar", "🇹🇼")
        case "SG": return ("SGD", "Singapore Dollar", "🇸🇬")
        case "MY": return ("MYR", "Malaysian Ringgit", "🇲🇾")
        case "TH": return ("THB", "Thai Baht", "🇹🇭")
        case "ID": return ("IDR", "Indonesian Rupiah", "🇮🇩")
        case "PH": return ("PHP", "Philippine Peso", "🇵🇭")
        case "VN": return ("VND", "Vietnamese Dong", "🇻🇳")
        case "IN": return ("INR", "Indian Rupee", "🇮🇳")
        case "PK": return ("PKR", "Pakistani Rupee", "🇵🇰")
            
        // Middle East
        case "AE": return ("AED", "UAE Dirham", "🇦🇪")
        case "SA": return ("SAR", "Saudi Riyal", "🇸🇦")
        case "IL": return ("ILS", "Israeli Shekel", "🇮🇱")
        case "EG": return ("EGP", "Egyptian Pound", "🇪🇬")
            
        // Africa
        case "ZA": return ("ZAR", "South African Rand", "🇿🇦")
        case "NG": return ("NGN", "Nigerian Naira", "🇳🇬")
        case "KE": return ("KES", "Kenyan Shilling", "🇰🇪")
            
        default: return ("USD", "US Dollar", "🇺🇸")
        }
    }
    
    /// Returns popular travel destination currency based on user's region
    static func getTravelDestinationCurrency() -> (code: String, name: String, flag: String) {
        let regionCode = Locale.current.region?.identifier ?? "US"
        
        // Based on most popular international travel destinations for each country
        switch regionCode {
        // Americas
        case "US": return ("MXN", "Mexican Peso", "🇲🇽")           // Mexico is #1 destination for Americans
        case "CA": return ("USD", "US Dollar", "🇺🇸")              // US is #1 for Canadians
        case "MX": return ("USD", "US Dollar", "🇺🇸")              // US is #1 for Mexicans
        case "BR": return ("USD", "US Dollar", "🇺🇸")              // US popular for Brazilians
        case "AR": return ("BRL", "Brazilian Real", "🇧🇷")         // Brazil popular for Argentinians
        case "CO": return ("USD", "US Dollar", "🇺🇸")              // US popular for Colombians
            
        // UK & Europe
        case "GB": return ("EUR", "Euro", "🇪🇺")                   // Europe is #1 for Brits
        case "DE": return ("EUR", "Euro", "🇪🇺")                   // Spain/Italy for Germans (still EUR)
        case "FR": return ("EUR", "Euro", "🇪🇺")                   // Spain/Italy for French
        case "IT": return ("EUR", "Euro", "🇪🇺")                   // Spain/France for Italians
        case "ES": return ("EUR", "Euro", "🇪🇺")                   // France/Portugal for Spanish
        case "NL": return ("EUR", "Euro", "🇪🇺")                   // Germany/Spain for Dutch
        case "CH": return ("EUR", "Euro", "🇪🇺")                   // Europe for Swiss
        case "SE", "NO", "DK": return ("EUR", "Euro", "🇪🇺")       // Southern Europe for Nordics
        case "PL": return ("EUR", "Euro", "🇪🇺")                   // Western Europe for Poles
        case "RU": return ("TRY", "Turkish Lira", "🇹🇷")           // Turkey popular for Russians
        case "TR": return ("EUR", "Euro", "🇪🇺")                   // Europe for Turks
            
        // Asia Pacific
        case "AU": return ("IDR", "Indonesian Rupiah", "🇮🇩")      // Bali is #1 for Australians
        case "NZ": return ("AUD", "Australian Dollar", "🇦🇺")      // Australia is #1 for Kiwis
        case "JP": return ("USD", "US Dollar", "🇺🇸")              // Hawaii/US popular for Japanese
        case "KR": return ("JPY", "Japanese Yen", "🇯🇵")           // Japan is #1 for Koreans
        case "CN": return ("THB", "Thai Baht", "🇹🇭")              // Thailand popular for Chinese
        case "HK": return ("JPY", "Japanese Yen", "🇯🇵")           // Japan popular for Hong Kongers
        case "TW": return ("JPY", "Japanese Yen", "🇯🇵")           // Japan popular for Taiwanese
        case "SG": return ("MYR", "Malaysian Ringgit", "🇲🇾")      // Malaysia popular for Singaporeans
        case "MY": return ("THB", "Thai Baht", "🇹🇭")              // Thailand popular for Malaysians
        case "TH": return ("JPY", "Japanese Yen", "🇯🇵")           // Japan popular for Thais
        case "ID": return ("SGD", "Singapore Dollar", "🇸🇬")       // Singapore popular for Indonesians
        case "IN": return ("AED", "UAE Dirham", "🇦🇪")             // Dubai popular for Indians
            
        // Middle East
        case "AE", "SA": return ("GBP", "British Pound", "🇬🇧")    // UK popular for Gulf residents
        case "IL": return ("EUR", "Euro", "🇪🇺")                   // Europe popular for Israelis
            
        // Africa
        case "ZA": return ("EUR", "Euro", "🇪🇺")                   // Europe popular for South Africans
        case "NG": return ("GBP", "British Pound", "🇬🇧")          // UK popular for Nigerians
            
        default: return ("EUR", "Euro", "🇪🇺")
        }
    }
}

struct HomeView: View {
    @State private var selectedTab = 0
    
    // Use locale-based defaults for first-time users
    @State private var fromCurrencyName = UserDefaults.standard.string(forKey: "fromCurrencyName") ?? LocaleCurrencyDefaults.getHomeCurrency().name
    @State private var fromFlagEmoji = UserDefaults.standard.string(forKey: "fromFlagEmoji") ?? LocaleCurrencyDefaults.getHomeCurrency().flag
    @State private var fromCurrencyCode = UserDefaults.standard.string(forKey: "fromCurrencyCode") ?? LocaleCurrencyDefaults.getHomeCurrency().code
    @State private var fromAmount: Double = UserDefaults.standard.double(forKey: "fromAmount") != 0 ? UserDefaults.standard.double(forKey: "fromAmount") : 100.00
    
    @State private var toCurrencyName = UserDefaults.standard.string(forKey: "toCurrencyName") ?? LocaleCurrencyDefaults.getTravelDestinationCurrency().name
    @State private var toFlagEmoji = UserDefaults.standard.string(forKey: "toFlagEmoji") ?? LocaleCurrencyDefaults.getTravelDestinationCurrency().flag
    @State private var toCurrencyCode = UserDefaults.standard.string(forKey: "toCurrencyCode") ?? LocaleCurrencyDefaults.getTravelDestinationCurrency().code
    @State private var toAmount: Double = UserDefaults.standard.double(forKey: "toAmount") != 0 ? UserDefaults.standard.double(forKey: "toAmount") : 100.00
    
    @State private var exchangeRate: Double = 0.0
    @State private var rateLastFetched: Date = Date() // Track when rate was actually fetched from API
    @State private var isLoadingRate: Bool = false
    @State private var isEditingTopCard: Bool = false
    @State private var isEditingBottomCard: Bool = false
    @State private var activeEditingCard: String? = nil // Track which card is actively being edited
    @State private var swapOffset: CGFloat = 0 // For swap animation
    @State private var isSwapping: Bool = false
    @State private var showError: Bool = false
    @State private var errorMessage: String = ""
    @State private var showSatisfactionPrompt: Bool = false
    @State private var isReviewPromptScheduled: Bool = false
    @State private var showWidgetNudge: Bool = false
    @State private var showWidgetGuide: Bool = false
    @State private var hasTrackedWidgetNudgeShown: Bool = false
    @State private var showCameraScanner: Bool = false
    @State private var showBanknoteStack: Bool = false
    @State private var showTerminalCheck: Bool = false
    @State private var passport = CurrencyPassportStore.shared
    @State private var cardFeeSettings = CardFeeSettings.shared
    @State private var landingMode = LandingModeManager.shared
    @State private var navigation = AppNavigationRouter.shared
    @State private var showLandingMode = false
    @State private var stampToastCode: String?
    @State private var stampToastGeneration = 0
    
    @StateObject private var exchangeService = ExchangeRateService.shared
    @StateObject private var networkMonitor = NetworkMonitor.shared
    @Environment(\.requestReview) private var requestReview
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    
    // Preview-only debug controls
    var tintOpacity: Double = 0.6
    var tintBlendMode: BlendMode = .normal
    var gradientColor1: Color = Color(red: 0.18, green: 0.09, blue: 0.38)
    var gradientColor2: Color = Color(red: 0.21, green: 0.10, blue: 0.42)
    var gradientColor3: Color = Color(red: 0.24, green: 0.11, blue: 0.48)
    var gradientColor4: Color = Color(red: 0.13, green: 0.05, blue: 0.26)
    var gradientColor5: Color = Color(red: 0.08, green: 0.03, blue: 0.15)
    
    // Save currency state to UserDefaults (both standard and shared for widget)
    private func saveCurrencyState() {
        // Save to standard UserDefaults (for app persistence)
        UserDefaults.standard.set(fromCurrencyName, forKey: "fromCurrencyName")
        UserDefaults.standard.set(fromFlagEmoji, forKey: "fromFlagEmoji")
        UserDefaults.standard.set(fromCurrencyCode, forKey: "fromCurrencyCode")
        UserDefaults.standard.set(fromAmount, forKey: "fromAmount")
        
        UserDefaults.standard.set(toCurrencyName, forKey: "toCurrencyName")
        UserDefaults.standard.set(toFlagEmoji, forKey: "toFlagEmoji")
        UserDefaults.standard.set(toCurrencyCode, forKey: "toCurrencyCode")
        UserDefaults.standard.set(toAmount, forKey: "toAmount")
        
        // Save to shared UserDefaults for widget
        updateWidgetData()
    }
    
    // Update widget with current currency pair and rate
    private func updateWidgetData() {
        let currencyPair = CurrencyPair(
            fromCode: fromCurrencyCode,
            fromName: fromCurrencyName,
            fromFlag: fromFlagEmoji,
            toCode: toCurrencyCode,
            toName: toCurrencyName,
            toFlag: toFlagEmoji,
            exchangeRate: exchangeRate > 0 ? exchangeRate : nil,
            lastUpdated: rateLastFetched // Use actual API fetch time, not current time
        )
        
        SharedCurrencyDataManager.shared.currentCurrencyPair = currencyPair
        
        // Reload widget timelines
        WidgetCenter.shared.reloadTimelines(ofKind: "TiloWidget")
        WidgetCenter.shared.reloadTimelines(ofKind: "TiloStandByWidget")

        refreshLandingModeIfNeeded()
    }

    private func refreshLandingModeIfNeeded() {
        Task {
            await landingMode.refreshIfActive(
                sourceCode: fromCurrencyCode,
                targetCode: toCurrencyCode,
                sourceSymbol: getCurrencySymbol(for: fromCurrencyCode),
                targetSymbol: getCurrencySymbol(for: toCurrencyCode),
                destinationLabel: landingDestinationLabel,
                rate: exchangeRate,
                isOffline: !networkMonitor.isConnected,
                cardFeePercent: cardFeeSettings.feePercent
            )
        }
    }

    /// Prefer a detected country name so the banner stays `TILO · JAPAN`
    /// instead of being overwritten by the currency name on rate refresh.
    private var landingDestinationLabel: String {
        if let country = landingMode.lastDetectedCountryCode,
           CountryCurrencyMapper.currencyCode(forCountry: country) == toCurrencyCode,
           let name = CountryCurrencyMapper.countryName(forCountry: country) {
            return name
        }
        return toCurrencyName
    }

    private func applyDetectedLandingCurrency(_ code: String) {
        guard let currency = Currency.mockData.first(where: { $0.code == code }) else { return }
        selectedTab = 0
        showLandingMode = false

        if code == toCurrencyCode {
            return
        }

        if code == fromCurrencyCode {
            let previousToCode = toCurrencyCode
            let previousToName = toCurrencyName
            let previousToFlag = toFlagEmoji
            toCurrencyCode = fromCurrencyCode
            toCurrencyName = fromCurrencyName
            toFlagEmoji = fromFlagEmoji
            fromCurrencyCode = previousToCode
            fromCurrencyName = previousToName
            fromFlagEmoji = previousToFlag
        } else {
            toCurrencyCode = currency.code
            toCurrencyName = currency.name
            toFlagEmoji = currency.flag
        }

        saveCurrencyState()
        Task {
            await updateConversion()
        }
    }

    private func handleConvertDeepLink() {
        selectedTab = 0
        showLandingMode = false
    }
    
    // MARK: - App Store Review Prompt
    /// Shows the satisfaction prompt only after genuine usage.
    private func checkForReviewPrompt() {
        guard ReviewPromptManager.shared.isEligible else { return }
        guard !showSatisfactionPrompt && !isReviewPromptScheduled else { return }
        
        isReviewPromptScheduled = true
        
        // Short delay so the converter is usable before the prompt appears
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            guard ReviewPromptManager.shared.isEligible else {
                isReviewPromptScheduled = false
                return
            }
            
            Analytics.shared.trackSatisfactionPromptShown(
                conversionCount: AppUsageTracker.shared.completedConversionCount,
                sessionCount: AppUsageTracker.shared.distinctSessionCount
            )
            
            withAnimation(promptAnimation) {
                showSatisfactionPrompt = true
                showWidgetNudge = false
            }
            isReviewPromptScheduled = false
        }
    }
    
    /// Called when user taps "Yes, I like it"
    private func handleSatisfactionYes() {
        Analytics.shared.trackSatisfactionYesTapped()
        ReviewPromptManager.shared.markCompleted()
        
        withAnimation(promptAnimation) {
            showSatisfactionPrompt = false
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            Analytics.shared.track(Analytics.Event.nativeReviewPromptShown)
            requestReview()
        }
    }
    
    /// Called when user taps "Not really"
    private func handleSatisfactionNo() {
        Analytics.shared.trackSatisfactionNoTapped()
        ReviewPromptManager.shared.markCompleted()
        
        withAnimation(promptAnimation) {
            showSatisfactionPrompt = false
        }
        
        refreshWidgetNudgeVisibility()
    }
    
    /// Neutral dismissal: Maybe later or the dimmed backdrop. Does not burn the prompt.
    private func handleSatisfactionNeutralDismiss(method: String) {
        Analytics.shared.trackSatisfactionPromptDismissed(method: method)
        ReviewPromptManager.shared.recordNeutralDismissal()
        
        withAnimation(promptAnimation) {
            showSatisfactionPrompt = false
        }
        
        refreshWidgetNudgeVisibility()
    }
    
    // MARK: - Widget discovery nudge
    private func refreshWidgetNudgeVisibility() {
        let reviewPromptBlocking = showSatisfactionPrompt
            || isReviewPromptScheduled
            || ReviewPromptManager.shared.isEligible
        let shouldShow = selectedTab == 0
            && !reviewPromptBlocking
            && WidgetNudgeStore.isEligible
        
        withAnimation(nudgeAnimation) {
            showWidgetNudge = shouldShow
        }
    }
    
    private func handleWidgetNudgeShowMeHow() {
        Analytics.shared.trackWidgetNudgeTapped(action: "show_me_how")
        
        if WidgetNudgeStore.currentState == .proLocked {
            PaywallPresenter.shared.present(source: "widget_nudge")
            return
        }
        
        Analytics.shared.track(Analytics.Event.widgetGuideOpened)
        WidgetNudgeStore.markCompleted()
        
        withAnimation(nudgeAnimation) {
            showWidgetNudge = false
        }
        
        showWidgetGuide = true
    }
    
    private func handleWidgetNudgeNotNow() {
        Analytics.shared.trackWidgetNudgeTapped(action: "not_now")
        WidgetNudgeStore.markCompleted()
        
        withAnimation(nudgeAnimation) {
            showWidgetNudge = false
        }
    }
    
    private func tabName(_ tab: Int) -> String {
        switch tab {
        case 0: return "convert"
        case 1: return "compare"
        case 2: return "price_guide"
        case 3: return "settings"
        default: return "unknown"
        }
    }
    
    private var promptAnimation: Animation {
        reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.38, dampingFraction: 0.86)
    }
    
    private var nudgeAnimation: Animation {
        reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.4, dampingFraction: 0.86)
    }
    
    private var widgetNudgeTransition: AnyTransition {
        reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity)
    }
    
    private func recordUserConversionIfNeeded(_ didConvert: Bool, destinationIsSourceCard: Bool = false) {
        guard didConvert else { return }
        AppUsageTracker.shared.recordCompletedConversion()
        stampPassportIfNeeded(destinationIsSourceCard: destinationIsSourceCard)
        checkForReviewPrompt()
        refreshWidgetNudgeVisibility()
    }

    /// Same explicit-conversion seam as `recordCompletedConversion()`. Auto-refresh never stamps.
    private func stampPassportIfNeeded(destinationIsSourceCard: Bool) {
        let destinationCode = destinationIsSourceCard ? fromCurrencyCode : toCurrencyCode
        let destinationName = destinationIsSourceCard ? fromCurrencyName : toCurrencyName
        let quoteCode = destinationIsSourceCard ? toCurrencyCode : fromCurrencyCode
        let rate = destinationIsSourceCard
            ? (exchangeRate > 0 ? 1.0 / exchangeRate : 0)
            : exchangeRate

        let unlock = passport.recordCompletedConversion(
            fromCode: quoteCode,
            toCode: destinationCode,
            toName: destinationName,
            rate: rate
        )
        guard let unlock else { return }

        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
        presentStampToast(code: unlock.currencyCode)
    }

    private func presentStampToast(code: String) {
        stampToastGeneration += 1
        let generation = stampToastGeneration
        stampToastCode = code
        UIAccessibility.post(notification: .announcement, argument: "Stamped · \(code)")

        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            guard generation == stampToastGeneration else { return }
            stampToastCode = nil
        }
    }

    private func applyPassportConvertRequest() {
        guard let code = passport.consumeConvertRequest() else { return }
        guard let currency = Currency.mockData.first(where: { $0.code == code }) else { return }
        if fromCurrencyCode == currency.code {
            fromCurrencyCode = toCurrencyCode
            fromCurrencyName = toCurrencyName
            fromFlagEmoji = toFlagEmoji
        }
        toCurrencyCode = currency.code
        toCurrencyName = currency.name
        toFlagEmoji = currency.flag
        selectedTab = 0
        saveCurrencyState()
        Task {
            await updateConversion()
        }
    }
    
    private func swapCurrencies() {
        // Prevent multiple swaps during animation
        guard !isSwapping else { return }
        isSwapping = true
        
        // Track swap
        Analytics.shared.track(Analytics.Event.swapButtonTapped, with: [
            "from_currency": fromCurrencyCode,
            "to_currency": toCurrencyCode
        ])
        
        // Add haptic feedback
        let generator = UIImpactFeedbackGenerator(style: .medium)
        generator.impactOccurred()
        
        // Animate cards moving towards each other
        withAnimation(.easeIn(duration: 0.15)) {
            swapOffset = 80 // Cards move towards center
        }
        
        // At midpoint, swap the data
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
        // Swap the currency values
        let tempName = fromCurrencyName
        let tempFlag = fromFlagEmoji
        let tempCode = fromCurrencyCode
            let tempAmount = fromAmount
        
        fromCurrencyName = toCurrencyName
        fromFlagEmoji = toFlagEmoji
        fromCurrencyCode = toCurrencyCode
            fromAmount = toAmount
        
        toCurrencyName = tempName
        toFlagEmoji = tempFlag
        toCurrencyCode = tempCode
            toAmount = tempAmount
            
            // Animate cards moving back to original positions
            withAnimation(.easeOut(duration: 0.15)) {
                swapOffset = 0
            }
            
            // Reset swapping state after animation completes
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                isSwapping = false
            }
        }
        
        // Save state
        saveCurrencyState()
        
        // Update conversion after swap
        Task {
            let didConvert = await updateConversion()
            recordUserConversionIfNeeded(didConvert)
        }
    }
    
    @discardableResult
    private func updateConversion(trackAnalytics: Bool = true) async -> Bool {
        // Don't update if bottom card is being edited
        guard !isEditingBottomCard else { return false }
        
        isLoadingRate = true
        showError = false
        var didConvert = false
        
        // Get exchange rate
        if let rate = await exchangeService.getRate(from: fromCurrencyCode, to: toCurrencyCode) {
            exchangeRate = rate
            rateLastFetched = Date() // Track when rate was actually fetched
            
            // Convert amount from top card to bottom card
            if let converted = await exchangeService.convert(amount: fromAmount, from: fromCurrencyCode, to: toCurrencyCode) {
                toAmount = feeAdjustedConvertedAmount(converted, destinationCode: toCurrencyCode)
                didConvert = true
                
                if trackAnalytics {
                    Analytics.shared.track(Analytics.Event.conversionPerformed, with: [
                        "from_currency": fromCurrencyCode,
                        "to_currency": toCurrencyCode,
                        "amount": fromAmount
                    ])
                }
            }
            
            // Update widget with new rate
            updateWidgetData()
        } else {
            // Show error if rate couldn't be fetched
            if let serviceError = exchangeService.errorMessage {
                errorMessage = serviceError
            } else {
                errorMessage = "Unable to fetch exchange rates. Please check your connection."
            }
            showError = true
        }
        
        isLoadingRate = false
        return didConvert
    }
    
    @discardableResult
    private func updateConversionReverse() async -> Bool {
        // Don't update if top card is being edited
        guard !isEditingTopCard else { return false }
        
        isLoadingRate = true
        showError = false
        var didConvert = false
        
        // Get exchange rate
        if let rate = await exchangeService.getRate(from: fromCurrencyCode, to: toCurrencyCode) {
            exchangeRate = rate
            rateLastFetched = Date() // Track when rate was actually fetched
            
            // Convert amount from bottom card to top card (reverse)
            if let converted = await exchangeService.convert(
                amount: midMarketAmount(fromDisplayed: toAmount, displayedCode: toCurrencyCode),
                from: toCurrencyCode,
                to: fromCurrencyCode
            ) {
                fromAmount = converted
                didConvert = true
            }
            
            // Update widget with new rate
            updateWidgetData()
        } else {
            // Show error if rate couldn't be fetched
            if let serviceError = exchangeService.errorMessage {
                errorMessage = serviceError
            } else {
                errorMessage = "Unable to fetch exchange rates. Please check your connection."
            }
            showError = true
        }
        
        isLoadingRate = false
        return didConvert
    }
    
    private func formatAmount(_ amount: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2
        formatter.usesGroupingSeparator = true
        return formatter.string(from: NSNumber(value: amount)) ?? String(format: "%.2f", amount)
    }
    
    private func getCurrencySymbol(for code: String) -> String {
        switch code {
        case "USD", "CAD", "AUD", "NZD", "SGD", "HKD", "MXN", "ARS", "CLP", "COP": return "$"
        case "EUR": return "€"
        case "GBP": return "£"
        case "JPY", "CNY": return "¥"
        case "KRW": return "₩"
        case "INR": return "₹"
        case "RUB": return "₽"
        case "THB": return "฿"
        case "CHF": return "Fr"
        case "SEK", "NOK", "DKK", "ISK": return "kr"
        case "PLN": return "zł"
        case "CZK": return "Kč"
        case "HUF": return "Ft"
        case "TRY": return "₺"
        case "ZAR": return "R"
        case "BRL": return "R$"
        case "ILS": return "₪"
        case "AED", "SAR", "QAR": return "﷼"
        case "PHP": return "₱"
        case "MYR": return "RM"
        case "IDR": return "Rp"
        case "VND": return "₫"
        case "EGP": return "E£"
        case "NGN": return "₦"
        case "KES", "UGX", "TZS": return "Sh"
        case "PKR", "LKR", "NPR": return "Rs"
        default: return code
        }
    }
    
    private func formatExchangeRate(_ rate: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 4
        formatter.maximumFractionDigits = 4
        return formatter.string(from: NSNumber(value: rate)) ?? String(format: "%.4f", rate)
    }
    
    // Get appropriate chip amounts based on currency value category
    private func getChipAmounts(for currencyCode: String) -> [Double] {
        // Very high-value currencies - [10, 50, 100, 200, 500, 1000]
        let veryHighValue: Set<String> = ["KWD", "BHD", "OMR", "JOD", "GBP"]
        if veryHighValue.contains(currencyCode) {
            return [10, 50, 100, 200, 500, 1000]
        }
        
        // High-value currencies - [10, 50, 100, 200, 500, 1000]
        let highValue: Set<String> = [
            "EUR", "USD", "CHF", "CAD", "AUD", "NZD", "SGD", "AED", "SAR", "QAR",
            "ILS", "BND", "BSD", "PAB", "FJD", "BWP", "AZN", "RON", "BGN", "GEL",
            "PEN", "BOB", "GTQ", "UAH", "RSD", "JMD", "BBD", "TTD", "MUR", "MVR"
        ]
        if highValue.contains(currencyCode) {
            return [10, 50, 100, 200, 500, 1000]
        }
        
        // Medium-value currencies - [100, 500, 1000, 2000, 5000, 10000]
        let mediumValue: Set<String> = [
            "CNY", "HKD", "TWD", "SEK", "NOK", "DKK", "PLN", "CZK", "MXN", "ZAR",
            "BRL", "INR", "THB", "MYR", "PHP", "TRY", "EGP", "RUB", "MDL", "MKD",
            "DOP", "HNL", "NIO", "MAD", "TND", "KES", "UGX", "TZS", "GHS", "NAD"
        ]
        if mediumValue.contains(currencyCode) {
            return [100, 500, 1000, 2000, 5000, 10000]
        }
        
        // Low-value currencies - [1000, 5000, 10000, 20000, 50000, 100000]
        let lowValue: Set<String> = [
            "JPY", "KRW", "HUF", "ISK", "CLP", "ARS", "COP", "PKR", "LKR", "BDT",
            "MMK", "NGN", "AMD", "KZT", "KGS", "ALL", "RWF", "BIF", "DJF", "GNF",
            "KMF", "MGA", "PYG", "KHR", "MNT"
        ]
        if lowValue.contains(currencyCode) {
            return [1000, 5000, 10000, 20000, 50000, 100000]
        }
        
        // Very low-value currencies - [10000, 50000, 100000, 200000, 500000, 1000000]
        let veryLowValue: Set<String> = [
            "VND", "IDR", "IRR", "LAK", "UZS", "SLL", "LBP", "SYP", "STN", "VES"
        ]
        if veryLowValue.contains(currencyCode) {
            return [10000, 50000, 100000, 200000, 500000, 1000000]
        }
        
        // Default to high-value for any unlisted currencies
        return [10, 50, 100, 200, 500, 1000]
    }

    /// Applies a scanned source amount and currency pair to the converter.
    private func applyScannedAmount(_ scanned: ScannerAppliedAmount) {
        fromCurrencyCode = scanned.sourceCode
        fromCurrencyName = scanned.sourceName
        fromFlagEmoji = scanned.sourceFlag
        toCurrencyCode = scanned.targetCode
        toCurrencyName = scanned.targetName
        toFlagEmoji = scanned.targetFlag
        fromAmount = scanned.amount
        saveCurrencyState()
        Task {
            let didConvert = await updateConversion()
            recordUserConversionIfNeeded(didConvert)
        }
    }

    /// Applies a pocket cash total to the converter, switching the source currency if needed.
    private func applyBanknoteTotal(_ total: Double, currency: Currency) {
        fromCurrencyCode = currency.code
        fromCurrencyName = currency.name
        fromFlagEmoji = currency.flag
        fromAmount = total
        saveCurrencyState()
        Task {
            let didConvert = await updateConversion()
            recordUserConversionIfNeeded(didConvert)
        }
    }

    private var cameraScannerButton: some View {
        Button {
            showCameraScanner = true
        } label: {
            Image(systemName: "camera.viewfinder")
                .font(.body.weight(.semibold))
                .foregroundColor(.white)
                .frame(width: 44, height: 44)
                .contentShape(Circle())
                .background(headerGlassCircle)
        }
        .buttonStyle(TiloPressableButtonStyle())
        .accessibilityLabel("Scan a price")
        .accessibilityHint("Double tap to scan a price tag or menu with the camera")
    }

    private var banknoteButton: some View {
        Button {
            showBanknoteStack = true
        } label: {
            Image(systemName: "banknote")
                .font(.body.weight(.semibold))
                .foregroundColor(.white)
                .frame(width: 44, height: 44)
                .contentShape(Circle())
                .background(headerGlassCircle)
        }
        .buttonStyle(TiloPressableButtonStyle())
        .accessibilityLabel("Pocket notes")
        .accessibilityHint("Double tap to view banknotes for the current currency")
    }

    private var headerGlassCircle: some View {
        Color.clear
            .glassEffect(
                .regular.tint(Color.white.opacity(0.12)),
                in: .circle
            )
    }

    private var markupShieldButton: some View {
        Button {
            showTerminalCheck = true
        } label: {
            Image(systemName: "shield.lefthalf.filled")
                .font(.body.weight(.semibold))
                .foregroundColor(.white)
                .frame(width: 44, height: 44)
                .contentShape(Circle())
                .background(headerGlassCircle)
        }
        .buttonStyle(TiloPressableButtonStyle())
        .accessibilityLabel("Markup Shield")
        .accessibilityHint("Double tap to check an ATM or card terminal quote")
    }

    private var cardFeePill: some View {
        Button {
            showTerminalCheck = true
        } label: {
            Text(cardFeeSettings.homePillLabel)
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundColor(.white)
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .contentShape(Capsule())
                .background(
                    Color.clear
                        .glassEffect(
                            .regular.tint(Color.white.opacity(0.10)),
                            in: .capsule
                        )
                )
        }
        .buttonStyle(TiloPressableButtonStyle())
        .accessibilityLabel(cardFeeSettings.homePillLabel)
        .accessibilityHint("Double tap to open Markup Shield")
    }

    private var markupTrip: MarkupShieldTrip {
        MarkupShieldTrip.resolve(
            fromCode: fromCurrencyCode,
            toCode: toCurrencyCode,
            fromAmount: fromAmount,
            toAmount: displayedLocalAmountForTrip,
            fromToRate: exchangeRate,
            localeHomeCode: LocaleCurrencyDefaults.getHomeCurrency().code
        )
    }

    /// Local amount for Terminal Check, undoing any converter fee so the
    /// sheet starts from the mid-market local total.
    private var displayedLocalAmountForTrip: Double {
        let localeHome = LocaleCurrencyDefaults.getHomeCurrency().code
        if fromCurrencyCode != localeHome && toCurrencyCode == localeHome {
            return fromAmount
        }
        return midMarketAmount(fromDisplayed: toAmount, displayedCode: toCurrencyCode)
    }

    private var converterFeePercent: Double {
        cardFeeSettings.appliesFeeToMainConverter ? cardFeeSettings.feePercent : 0
    }

    private func feeAdjustedConvertedAmount(_ midMarketAmount: Double, destinationCode: String) -> Double {
        MarkupShieldCalculator.applyConverterFee(
            midMarketConverted: midMarketAmount,
            feePercent: converterFeePercent,
            destinationIsHome: destinationCode == LocaleCurrencyDefaults.getHomeCurrency().code
        )
    }

    private func midMarketAmount(fromDisplayed displayed: Double, displayedCode: String) -> Double {
        MarkupShieldCalculator.midMarketAmountBeforeFee(
            displayed: displayed,
            feePercent: converterFeePercent,
            displayedIsHomeCost: displayedCode == LocaleCurrencyDefaults.getHomeCurrency().code
        )
    }

    private func refreshConversionForFeeChange() {
        Task {
            _ = await updateConversion(trackAnalytics: false)
        }
    }
    
    var body: some View {
        TabView(selection: $selectedTab) {
            // Home Tab
            ZStack(alignment: .top) {
                // Base purple gradient
                LinearGradient(
                    gradient: Gradient(stops: [
                        Gradient.Stop(color: Color(red: 0.18, green: 0.09, blue: 0.38), location: 0.00),
                        Gradient.Stop(color: Color(red: 0.21, green: 0.10, blue: 0.42), location: 0.06),
                        Gradient.Stop(color: Color(red: 0.24, green: 0.11, blue: 0.48), location: 0.09),
                        Gradient.Stop(color: Color(red: 0.13, green: 0.05, blue: 0.26), location: 0.38),
                        Gradient.Stop(color: Color(red: 0.08, green: 0.03, blue: 0.15), location: 1.00)
                    ]),
                    startPoint: .topTrailing,
                    endPoint: .bottomLeading
                )
                .overlay(Color.black.opacity(0.30))
                .ignoresSafeArea()
                
                GeometryReader { geometry in
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 0) {
                        HStack(alignment: .center, spacing: 12) {
                            VStack(alignment: .leading, spacing: 8) {
                                if !networkMonitor.isConnected {
                                    OfflineIndicatorChip(lastUpdated: exchangeService.lastUpdated)
                                }
                                if cardFeeSettings.appliesFeeToMainConverter {
                                    cardFeePill
                                }
                            }
                            Spacer(minLength: 8)
                            GlassEffectContainer(spacing: 8) {
                                HStack(spacing: 8) {
                                    markupShieldButton
                                    banknoteButton
                                    cameraScannerButton
                                }
                            }
                        }
                        .padding(.horizontal, max(16, geometry.size.width * 0.04))
                        .padding(.top, 8)
                        .padding(.bottom, 12)

                        if landingMode.isActive {
                            landingModeLivePill
                                .padding(.horizontal, max(16, geometry.size.width * 0.04))
                                .padding(.bottom, 12)
                                .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                        }
                        
                        // Purple section with currency cards
                        ZStack {
                            VStack(alignment: .leading, spacing: 12) {
                                CurrencyCard(
                                    currencyName: $fromCurrencyName,
                                    flagEmoji: $fromFlagEmoji,
                                    currencyCode: $fromCurrencyCode,
                                        amount: formatAmount(fromAmount),
                                        exchangeRateInfo: exchangeRate > 0 ? "1 \(fromCurrencyCode) = \(formatExchangeRate(exchangeRate)) \(toCurrencyCode)" : "Loading rate...",
                                        currencySymbol: getCurrencySymbol(for: fromCurrencyCode),
                                        onAmountChange: { newAmount in
                                            fromAmount = newAmount
                                            saveCurrencyState()
                                            Task {
                                                let didConvert = await updateConversion()
                                                recordUserConversionIfNeeded(didConvert)
                                            }
                                        },
                                        onEditingChanged: { isEditing in
                                            isEditingTopCard = isEditing
                                            if isEditing {
                                                activeEditingCard = "top"
                                                isEditingBottomCard = false
                                            } else {
                                                activeEditingCard = nil
                                                // Track manual amount entry when user finishes typing
                                                if fromAmount > 0 {
                                                    Analytics.shared.track(Analytics.Event.manualAmountEntered, with: [
                                                        "card": "from",
                                                        "currency": fromCurrencyCode,
                                                        "amount": fromAmount
                                                    ])
                                                }
                                            }
                                        },
                                        isEditable: true,
                                        isCurrentlyActive: activeEditingCard == "top" || activeEditingCard == nil,
                                        tintOpacity: tintOpacity,
                                        tintBlendMode: tintBlendMode,
                                        gradientColor1: gradientColor1,
                                        gradientColor2: gradientColor2,
                                        gradientColor3: gradientColor3,
                                        gradientColor4: gradientColor4,
                                        gradientColor5: gradientColor5
                                    )
                                    .padding(.horizontal, max(16, geometry.size.width * 0.04))
                                    .offset(y: swapOffset) // Animate down during swap
                                    .onChange(of: fromCurrencyCode) { oldValue, newValue in
                                        saveCurrencyState()
                                        Task {
                                            let didConvert = await updateConversion()
                                            recordUserConversionIfNeeded(didConvert)
                                        }
                                    }
                                
                                CurrencyCard(
                                    currencyName: $toCurrencyName,
                                    flagEmoji: $toFlagEmoji,
                                    currencyCode: $toCurrencyCode,
                                        amount: formatAmount(toAmount),
                                        exchangeRateInfo: exchangeRate > 0 ? "1 \(toCurrencyCode) = \(formatExchangeRate(1.0 / exchangeRate)) \(fromCurrencyCode)" : "Loading rate...",
                                        currencySymbol: getCurrencySymbol(for: toCurrencyCode),
                                        onAmountChange: { newAmount in
                                            toAmount = newAmount
                                            saveCurrencyState()
                                            Task {
                                                let didConvert = await updateConversionReverse()
                                                recordUserConversionIfNeeded(didConvert, destinationIsSourceCard: true)
                                            }
                                        },
                                        onEditingChanged: { isEditing in
                                            isEditingBottomCard = isEditing
                                            if isEditing {
                                                activeEditingCard = "bottom"
                                                isEditingTopCard = false
                                            } else {
                                                activeEditingCard = nil
                                                // Track manual amount entry when user finishes typing
                                                if toAmount > 0 {
                                                    Analytics.shared.track(Analytics.Event.manualAmountEntered, with: [
                                                        "card": "to",
                                                        "currency": toCurrencyCode,
                                                        "amount": toAmount
                                                    ])
                                                }
                                            }
                                        },
                                        isEditable: true,
                                        isCurrentlyActive: activeEditingCard == "bottom" || activeEditingCard == nil,
                                        tintOpacity: tintOpacity,
                                        tintBlendMode: tintBlendMode,
                                        gradientColor1: gradientColor1,
                                        gradientColor2: gradientColor2,
                                        gradientColor3: gradientColor3,
                                        gradientColor4: gradientColor4,
                                        gradientColor5: gradientColor5
                                    )
                                    .padding(.horizontal, max(16, geometry.size.width * 0.04))
                                    .offset(y: -swapOffset) // Animate up during swap
                                    .onChange(of: toCurrencyCode) { oldValue, newValue in
                                        saveCurrencyState()
                                        Task {
                                            let didConvert = await updateConversion()
                                            recordUserConversionIfNeeded(didConvert)
                                        }
                                    }
                            }
                            
                            // SwapButton centered and always on top
                                SwapButton(action: swapCurrencies)
                        }
                        
                        if showWidgetNudge {
                            WidgetDiscoveryNudgeView(
                                state: WidgetNudgeStore.currentState,
                                onShowMeHow: handleWidgetNudgeShowMeHow,
                                onNotNow: handleWidgetNudgeNotNow
                            )
                            .padding(.horizontal, max(16, geometry.size.width * 0.04))
                            .padding(.top, 16)
                            .transition(widgetNudgeTransition)
                            .onAppear {
                                guard !hasTrackedWidgetNudgeShown else { return }
                                hasTrackedWidgetNudgeShown = true
                                Analytics.shared.trackWidgetNudgeShown()
                            }
                        }
                        
                        // Error banner (if any)
                        if showError {
                            ErrorBanner(
                                message: errorMessage,
                                onDismiss: {
                                    withAnimation(.easeOut(duration: 0.2)) {
                                        showError = false
                                    }
                                }
                            )
                            .padding(.horizontal, max(16, geometry.size.width * 0.04))
                            .padding(.top, 8)
                            .transition(.move(edge: .top).combined(with: .opacity))
                        }
                        
                        // Quick conversions section
                        VStack(alignment: .leading, spacing: 20) {
                            Text("Quick conversions")
                                .font(.title2)
                                .foregroundColor(.white)
                                .padding(.horizontal, max(16, geometry.size.width * 0.04))
                            
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(getChipAmounts(for: fromCurrencyCode), id: \.self) { amount in
                                    QuickAmountChip(
                                            symbol: getCurrencySymbol(for: fromCurrencyCode),
                                        amount: amount,
                                        selectedAmount: .constant(0),
                                            onSelect: { selectedAmount in
                                                // Track quick chip tap
                                                Analytics.shared.track(Analytics.Event.quickChipTapped, with: [
                                                    "amount": selectedAmount,
                                                    "currency": fromCurrencyCode
                                                ])
                                                
                                                // Fill top card with selected amount
                                                fromAmount = selectedAmount
                                                saveCurrencyState()
                                                // Trigger conversion
                                                Task {
                                                    let didConvert = await updateConversion()
                                                    recordUserConversionIfNeeded(didConvert)
                                                }
                                            }
                                        )
                                    }
                                }
                                .padding(.horizontal, max(16, geometry.size.width * 0.04))
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        .padding(.top, 32)
                        
                        // Rate history section
                        VStack(alignment: .leading, spacing: 20) {
                            Text("Rate history")
                                .font(.title2)
                                .foregroundColor(.white)
                            
                        CurrencyChartView(fromCurrency: fromCurrencyCode, toCurrency: toCurrencyCode)
                                .id("\(fromCurrencyCode)-\(toCurrencyCode)")
                        }
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        .padding(.top, 32)
                        .padding(.horizontal, max(16, geometry.size.width * 0.04))
                        .padding(.bottom, min(40, geometry.size.height * 0.05))
                    }
                    }
                    .simultaneousGesture(
                        DragGesture().onChanged { _ in
                            hideKeyboard()
                        }
                    )
                    .scrollDismissesKeyboard(.interactively)
                }
                .ignoresSafeArea(.keyboard) // Prevent layout jump when keyboard opens/closes
            }
            .overlay(alignment: .top) {
                if let stampToastCode {
                    stampToastPill(code: stampToastCode)
                        .padding(.top, 60)
                        .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                        .allowsHitTesting(false)
                }
            }
            .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.34, dampingFraction: 0.86), value: stampToastCode)
            .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.34, dampingFraction: 0.86), value: landingMode.isActive)
            .tabItem {
                Image(systemName: "arrow.left.arrow.right.circle.fill")
                Text("Convert")
            }
            .tag(0)
            .task {
                // Fetch rates when view appears — automatic refresh, not a user conversion
                await updateConversion()
            }
            .onAppear {
                checkForReviewPrompt()
                refreshWidgetNudgeVisibility()
                landingMode.handleAppBecameActive()
                applyPendingNavigation()
            }
            .sheet(isPresented: $showWidgetGuide) {
                WidgetGuideView()
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
            }
            .fullScreenCover(isPresented: $showCameraScanner) {
                CameraScannerView(
                    sourceCode: fromCurrencyCode,
                    sourceName: fromCurrencyName,
                    sourceFlag: fromFlagEmoji,
                    targetCode: toCurrencyCode,
                    targetName: toCurrencyName,
                    targetFlag: toFlagEmoji,
                    onApply: applyScannedAmount,
                    onClose: { showCameraScanner = false }
                )
            }
            .sheet(isPresented: $showBanknoteStack) {
                BanknoteStackView(
                    sourceCode: fromCurrencyCode,
                    sourceName: fromCurrencyName,
                    sourceFlag: fromFlagEmoji,
                    targetCode: toCurrencyCode,
                    targetName: toCurrencyName,
                    targetFlag: toFlagEmoji,
                    initialRate: exchangeRate,
                    onUseTotal: applyBanknoteTotal,
                    onClose: { showBanknoteStack = false }
                )
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .accessibilityAddTraits(.isModal)
            }
            .sheet(isPresented: $showTerminalCheck, onDismiss: refreshConversionForFeeChange) {
                TerminalCheckSheet(
                    homeCode: markupTrip.homeCode,
                    localCode: markupTrip.localCode,
                    initialLocalAmount: markupTrip.localAmount,
                    initialMidMarketRate: markupTrip.midMarketRateLocalToHome,
                    onClose: { showTerminalCheck = false }
                )
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .accessibilityAddTraits(.isModal)
            }
            .sheet(isPresented: $showLandingMode) {
                LandingModeSheet(
                    sourceCode: fromCurrencyCode,
                    targetCode: toCurrencyCode,
                    sourceSymbol: getCurrencySymbol(for: fromCurrencyCode),
                    targetSymbol: getCurrencySymbol(for: toCurrencyCode),
                    destinationLabel: landingDestinationLabel,
                    rate: exchangeRate,
                    isOffline: !networkMonitor.isConnected,
                    cardFeePercent: cardFeeSettings.feePercent,
                    onClose: { showLandingMode = false },
                    onDetectedCurrency: { code in
                        showLandingMode = false
                        applyDetectedLandingCurrency(code)
                    }
                )
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
                .accessibilityAddTraits(.isModal)
            }
            .onChange(of: landingMode.convertDeepLinkTick) { _, _ in
                handleConvertDeepLink()
            }
            .onChange(of: cardFeeSettings.includeFeeInMainConverter) { _, _ in
                refreshConversionForFeeChange()
            }
            .onChange(of: cardFeeSettings.preset) { _, _ in
                if cardFeeSettings.includeFeeInMainConverter {
                    refreshConversionForFeeChange()
                }
            }
            .onChange(of: cardFeeSettings.customPercent) { _, _ in
                if cardFeeSettings.includeFeeInMainConverter {
                    refreshConversionForFeeChange()
                }
            }
            .onChange(of: cardFeeSettings.feePercent) { _, _ in
                refreshLandingModeIfNeeded()
            }
            .onChange(of: networkMonitor.isConnected) { _, _ in
                refreshLandingModeIfNeeded()
            }
            
            MultiCurrencyView()
                .tabItem {
                    Image(systemName: "square.stack.3d.up.fill")
                    Text("Compare")
                }
                .tag(1)
            
            // Price guide Tab
            TravelView(
                fromCurrencyCode: $fromCurrencyCode,
                fromCurrencyName: $fromCurrencyName,
                fromFlagEmoji: $fromFlagEmoji,
                toCurrencyCode: $toCurrencyCode,
                toCurrencyName: $toCurrencyName,
                toFlagEmoji: $toFlagEmoji
            )
                .tabItem {
                Image(systemName: "tablecells.fill")
                Text("Price guide")
                }
                .tag(2)
            
            SettingsView(
                onOpenConvert: { selectedTab = 0 },
                onConvertCurrency: { code in
                    passport.requestConvert(to: code)
                    applyPassportConvertRequest()
                },
                landingSourceCode: fromCurrencyCode,
                landingTargetCode: toCurrencyCode,
                landingSourceSymbol: getCurrencySymbol(for: fromCurrencyCode),
                landingTargetSymbol: getCurrencySymbol(for: toCurrencyCode),
                landingDestinationLabel: landingDestinationLabel,
                landingRate: exchangeRate,
                landingIsOffline: !networkMonitor.isConnected,
                landingCardFeePercent: cardFeeSettings.feePercent,
                onLandingDetectedCurrency: applyDetectedLandingCurrency
            )
                .tabItem {
                    Image(systemName: "gearshape.fill")
                    Text("Settings")
                }
                .tag(3)
        }
        .tint(Color("primary100"))
        .onChange(of: selectedTab) { oldValue, newValue in
            // Track tab changes
            Analytics.shared.track(Analytics.Event.tabChanged, with: [
                "tab": tabName(newValue),
                "from_tab": tabName(oldValue)
            ])
            refreshWidgetNudgeVisibility()
        }
        .overlay {
            if showSatisfactionPrompt {
                SatisfactionPromptView(
                    onYes: handleSatisfactionYes,
                    onNo: handleSatisfactionNo,
                    onMaybeLater: { handleSatisfactionNeutralDismiss(method: "maybe_later") },
                    onBackdropDismiss: { handleSatisfactionNeutralDismiss(method: "backdrop") }
                )
                .transition(.opacity)
            }
        }
        .onChange(of: passport.requestedConvertCode) { _, newValue in
            if newValue != nil {
                applyPassportConvertRequest()
            }
        }
        .onChange(of: navigation.generation) { _, _ in
            applyPendingNavigation()
        }
    }

    /// Opens Convert, the price scanner, Landing Mode, or Markup Shield from Shortcuts, controls, and deep links.
    private func applyPendingNavigation() {
        let requestedGeneration = navigation.generation
        guard let link = navigation.consume() else { return }

        Task { @MainActor in
            let hadModal = dismissConflictingPresentations(except: link) || selectedTab == 3
            if hadModal {
                try? await Task.sleep(for: .milliseconds(350))
            }
            guard navigation.generation == requestedGeneration else { return }
            presentDeepLink(link)
        }
    }

    @discardableResult
    private func dismissConflictingPresentations(except link: TiloDeepLink) -> Bool {
        let paywallOpen = PaywallPresenter.shared.isPresented
        let hadModal = showCameraScanner
            || showBanknoteStack
            || showTerminalCheck
            || showLandingMode
            || showWidgetGuide
            || showSatisfactionPrompt
            || paywallOpen

        showCameraScanner = false
        showBanknoteStack = false
        showTerminalCheck = false
        showLandingMode = false
        showWidgetGuide = false
        showSatisfactionPrompt = false
        if link != .pro {
            PaywallPresenter.shared.dismiss()
        }
        return hadModal
    }

    private func presentDeepLink(_ link: TiloDeepLink) {
        switch link {
        case .convert, .widgetTap:
            handleConvertDeepLink()
        case .scan:
            selectedTab = 0
            showLandingMode = false
            showCameraScanner = true
        case .landing:
            selectedTab = 0
            showLandingMode = true
        case .markup:
            selectedTab = 0
            showLandingMode = false
            showTerminalCheck = true
        case .pro:
            PaywallPresenter.shared.present(source: "widget")
        }
    }

    private func stampToastPill(code: String) -> some View {
        Text("Stamped · \(code)")
            .font(.subheadline.weight(.semibold))
            .foregroundColor(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(
                Color.clear
                    .glassEffect(in: .capsule)
            )
            .accessibilityAddTraits(.isStaticText)
            .accessibilityLabel("Stamped · \(code)")
    }

    private var landingModeLivePill: some View {
        Button {
            showLandingMode = true
        } label: {
            Text("Live · Landing Mode")
                .font(.caption.weight(.semibold))
                .foregroundColor(.white)
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .contentShape(Capsule())
                .background(
                    Color.clear
                        .glassEffect(
                            .regular.interactive().tint(Color.white.opacity(0.10)),
                            in: .capsule
                        )
                )
        }
        .buttonStyle(TiloPressableButtonStyle())
        .accessibilityLabel("Live, Landing Mode, \(landingMode.activePairLabel)")
        .accessibilityHint("Double tap to inspect or end Landing Mode")
    }
}

#Preview("Default") {
    HomeView()
        .preferredColorScheme(.dark)
}

#Preview("Debug Controls") {
    DebugHomeViewWrapper()
        .preferredColorScheme(.dark)
}

#Preview("Design Backdrop") {
    DesignBackdropWrapper()
        .preferredColorScheme(.dark)
}

// MARK: - Preview Debug Helpers

struct DebugHomeViewWrapper: View {
    @State private var tintOpacity: Double = 0.6
    @State private var blendMode: BlendMode = .normal
    @State private var showControls: Bool = true
    @State private var showColorPickers: Bool = false
    
    // Gradient colors
    @State private var gradientColor1: Color = Color(red: 0.18, green: 0.09, blue: 0.38)
    @State private var gradientColor2: Color = Color(red: 0.21, green: 0.10, blue: 0.42)
    @State private var gradientColor3: Color = Color(red: 0.24, green: 0.11, blue: 0.48)
    @State private var gradientColor4: Color = Color(red: 0.13, green: 0.05, blue: 0.26)
    @State private var gradientColor5: Color = Color(red: 0.08, green: 0.03, blue: 0.15)
    
    // API mode control
    @StateObject private var exchangeService = ExchangeRateService.shared
    
    var body: some View {
        ZStack {
            HomeView(
                tintOpacity: tintOpacity,
                tintBlendMode: blendMode,
                gradientColor1: gradientColor1,
                gradientColor2: gradientColor2,
                gradientColor3: gradientColor3,
                gradientColor4: gradientColor4,
                gradientColor5: gradientColor5
            )
            
            if showControls {
                VStack {
                    Spacer()
                    
                    VStack(spacing: 16) {
                        HStack {
                            Text("Debug Controls")
                                .font(.headline)
                                .foregroundColor(.white)
                            Spacer()
                            Button(action: { showControls.toggle() }) {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(.white.opacity(0.7))
                            }
                        }
                        
                        // API Mode Toggle
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("API Mode:")
                                    .font(.subheadline)
                                    .foregroundColor(.white.opacity(0.8))
                                Spacer()
                                Button(action: {
                                    exchangeService.toggleMockMode()
                                }) {
                                    Text(exchangeService.isMockMode ? "🧪 Mock" : "🌐 Live")
                                        .font(.caption)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(exchangeService.isMockMode ? Color.orange.opacity(0.8) : Color.green.opacity(0.8))
                                        .cornerRadius(6)
                                }
                            }
                        }
                        
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Tint Opacity: \(String(format: "%.2f", tintOpacity))")
                                .font(.subheadline)
                                .foregroundColor(.white.opacity(0.8))
                            Slider(value: $tintOpacity, in: 0...1, step: 0.05)
                                .tint(.purple)
                        }
                        
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Blend Mode")
                                .font(.subheadline)
                                .foregroundColor(.white.opacity(0.8))
                            HStack(spacing: 12) {
                                Button("Normal") {
                                    blendMode = .normal
                                }
                                .buttonStyle(DebugButtonStyle(isSelected: blendMode == .normal))
                                
                                Button("Multiply") {
                                    blendMode = .multiply
                                }
                                .buttonStyle(DebugButtonStyle(isSelected: blendMode == .multiply))
                                
                                Button("Overlay") {
                                    blendMode = .overlay
                                }
                                .buttonStyle(DebugButtonStyle(isSelected: blendMode == .overlay))
                            }
                        }
                        
                        Button(action: { showColorPickers.toggle() }) {
                            HStack {
                                Text(showColorPickers ? "Hide Gradient Colors" : "Show Gradient Colors")
                                    .font(.subheadline)
                                    .foregroundColor(.white)
                                Spacer()
                                Image(systemName: showColorPickers ? "chevron.up" : "chevron.down")
                                    .foregroundColor(.white.opacity(0.7))
                            }
                        }
                        
                        if showColorPickers {
                            ScrollView {
                                VStack(alignment: .leading, spacing: 12) {
                                    ColorPickerRow(title: "Color 1 (Top)", color: $gradientColor1)
                                    ColorPickerRow(title: "Color 2", color: $gradientColor2)
                                    ColorPickerRow(title: "Color 3", color: $gradientColor3)
                                    ColorPickerRow(title: "Color 4", color: $gradientColor4)
                                    ColorPickerRow(title: "Color 5 (Bottom)", color: $gradientColor5)
                                    
                                    Button("Reset to Default") {
                                        gradientColor1 = Color(red: 0.18, green: 0.09, blue: 0.38)
                                        gradientColor2 = Color(red: 0.21, green: 0.10, blue: 0.42)
                                        gradientColor3 = Color(red: 0.24, green: 0.11, blue: 0.48)
                                        gradientColor4 = Color(red: 0.13, green: 0.05, blue: 0.26)
                                        gradientColor5 = Color(red: 0.08, green: 0.03, blue: 0.15)
                                    }
                                    .font(.subheadline)
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8)
                                            .fill(Color.red.opacity(0.6))
                                    )
                                }
                                .frame(maxHeight: 200)
                            }
                        }
                    }
                    .padding()
                    .background(
                        RoundedRectangle(cornerRadius: 16)
                            .fill(Color.black.opacity(0.8))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16)
                                    .stroke(Color.white.opacity(0.2), lineWidth: 1)
                            )
                    )
                    .padding()
                }
            } else {
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        Button(action: { showControls.toggle() }) {
                            Image(systemName: "slider.horizontal.3")
                                .foregroundColor(.white)
                                .padding()
                                .background(Circle().fill(Color.black.opacity(0.6)))
                        }
                        .padding()
                    }
                }
            }
        }
    }
}

struct DesignBackdropWrapper: View {
    var body: some View {
        ZStack {
            // Calmer background for judging contrast
            LinearGradient(
                gradient: Gradient(colors: [
                    Color(red: 0.15, green: 0.15, blue: 0.15),
                    Color(red: 0.1, green: 0.1, blue: 0.1)
                ]),
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            
            HomeView(tintOpacity: 0.6, tintBlendMode: .normal)
        }
    }
}

struct DebugButtonStyle: ButtonStyle {
    let isSelected: Bool
    
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline)
            .foregroundColor(isSelected ? .white : .white.opacity(0.6))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(isSelected ? Color.purple : Color.white.opacity(0.1))
            )
    }
}

struct ColorPickerRow: View {
    let title: String
    @Binding var color: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundColor(.white.opacity(0.8))
            ColorPicker("", selection: $color, supportsOpacity: false)
                .labelsHidden()
                .frame(height: 30)
        }
    }
}
