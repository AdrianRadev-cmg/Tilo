import SwiftUI
import UIKit
import FacebookCore

@main
struct TiloApp: App {
    init() {
        // Set solid tab bar background color
        let appearance = UITabBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.backgroundColor = UIColor(named: "grey700")
        UITabBar.appearance().standardAppearance = appearance
        if #available(iOS 15.0, *) {
            UITabBar.appearance().scrollEdgeAppearance = appearance
        }
        
        // MARK: - Initialize Facebook SDK
        ApplicationDelegate.shared.application(
            UIApplication.shared,
            didFinishLaunchingWithOptions: nil
        )
        
        // MARK: - Initialize Analytics
        Analytics.shared.initialize()
        
        // Capture upgrade markers before first-launch flags change.
        // New v1.5 installs must not be marked as early adopters automatically.
        ProEntitlementManager.captureUpgradeMarkers()
        
        if !UserDefaults.standard.bool(forKey: "hasLaunchedBefore") {
            UserDefaults.standard.set(Date(), forKey: "firstLaunchDate")
            UserDefaults.standard.set(true, forKey: "hasLaunchedBefore")
            UserDefaults.standard.set(false, forKey: "isEarlyAdopter")
        }
        
        // MARK: - App Open Count
        let currentOpenCount = UserDefaults.standard.integer(forKey: "appOpenCount")
        UserDefaults.standard.set(currentOpenCount + 1, forKey: "appOpenCount")
        
        // Record a distinct session for review-prompt eligibility
        AppUsageTracker.shared.recordSessionStart()
    }
    
    var body: some Scene {
        WindowGroup {
            AppContentView()
        }
    }
}

struct AppContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var entitlements = ProEntitlementManager.shared
    @State private var paywall = PaywallPresenter.shared
    @State private var navigation = AppNavigationRouter.shared
    @State private var didTrackAppOpened = false
    
    var body: some View {
            HomeView()
                .preferredColorScheme(.dark)
            .onOpenURL { url in
                handleOpenURL(url)
            }
            .onChange(of: scenePhase) { oldPhase, newPhase in
                if newPhase == .active {
                    // Flush widget events written while the app was backgrounded
                    Analytics.shared.flushPendingWidgetEvents()
                    LandingModeManager.shared.handleAppBecameActive()
                    navigation.ingestPendingRouteIfNeeded()
                }
                if newPhase == .background {
                    // Track session end when app goes to background
                    Analytics.shared.trackSessionEnd()
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
                Analytics.shared.flushPendingWidgetEvents()
            }
            .task {
                navigation.ingestPendingRouteIfNeeded()
                await entitlements.bootstrap()
                guard !didTrackAppOpened else { return }
                didTrackAppOpened = true
                Analytics.shared.trackAppOpened(
                    openCount: UserDefaults.standard.integer(forKey: "appOpenCount"),
                    isEarlyAdopter: entitlements.isGrandfathered,
                    isPro: entitlements.isPro
                )
            }
            .sheet(isPresented: Binding(
                get: { paywall.isPresented },
                set: { paywall.isPresented = $0 }
            )) {
                TiloProPaywallView(source: paywall.source)
                    .presentationDetents([.large])
                    .presentationDragIndicator(.visible)
                    .accessibilityAddTraits(.isModal)
            }
    }

    private func handleOpenURL(_ url: URL) {
        guard let link = TiloDeepLink.parse(url) else { return }

        switch link {
        case .convert:
            // Keep PR 8 Live Activity behaviour: Convert tab + dismiss Landing Mode.
            LandingModeManager.shared.requestConvertFromLiveActivity()
            navigation.open(.convert)
        case .scan, .landing, .markup:
            navigation.open(link)
        case .widgetTap:
            Analytics.shared.track(Analytics.Event.widgetTapped, with: [
                "source": "home_screen_widget"
            ])
            if !entitlements.isPro {
                navigation.open(.pro)
            } else {
                navigation.open(.convert)
            }
        case .pro:
            navigation.open(.pro)
        }
    }
}
