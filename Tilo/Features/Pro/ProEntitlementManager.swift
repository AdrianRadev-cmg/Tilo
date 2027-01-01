//
//  ProEntitlementManager.swift
//  Tilo
//
//  StoreKit 2 lifetime unlock, grandfathering, and shared Pro status.
//

import Foundation
import StoreKit
import WidgetKit

/// Lifetime Tilo Pro entitlement, including StoreKit 2 purchase/restore and early-adopter grandfathering.
@MainActor
@Observable
final class ProEntitlementManager {
    static let shared = ProEntitlementManager()

    static let productID = "com.adriyanradev.Tilo.pro.lifetime"
    static let fallbackDisplayPrice = "£4.99"
    static let sharedProKey = "isPro"

    private enum Keys {
        static let isPurchased = "tiloPro.isPurchased"
        static let isGrandfathered = "tiloPro.isGrandfathered"
        static let grandfatheringResolved = "tiloPro.grandfatheringResolved"
        static let legacyEarlyAdopterMarker = "tiloPro.legacyEarlyAdopterMarker"
        static let hadLaunchedBeforeUpgrade = "tiloPro.hadLaunchedBeforeUpgrade"
        static let isEarlyAdopter = "isEarlyAdopter"
    }

    private(set) var isPro = false
    private(set) var isPurchased = false
    private(set) var isGrandfathered = false
    private(set) var product: Product?
    private(set) var isLoadingProduct = false
    private(set) var isPurchasing = false
    private(set) var isRestoring = false
    private(set) var lastErrorMessage: String?
    private(set) var hasBootstrapped = false

    var displayPrice: String {
        product?.displayPrice ?? Self.fallbackDisplayPrice
    }

    private var updatesTask: Task<Void, Never>?
    private let defaults = UserDefaults.standard

    private init() {
        isPurchased = defaults.bool(forKey: Keys.isPurchased)
        isGrandfathered = defaults.bool(forKey: Keys.isGrandfathered)
        isPro = isPurchased || isGrandfathered
        persistSharedProFlag()
    }

    /// Capture upgrade markers before first-launch flags are rewritten.
    nonisolated static func captureUpgradeMarkers() {
        let defaults = UserDefaults.standard
        // Record this once, on the first launch of the Pro build, so later launches
        // cannot rewrite a fresh install into an "upgrade".
        guard !defaults.bool(forKey: "tiloPro.upgradeMarkersCaptured") else { return }

        let hadLaunchedBefore = defaults.bool(forKey: "hasLaunchedBefore")
        let hadEarlyAdopterMarker = defaults.bool(forKey: "isEarlyAdopter")

        defaults.set(hadLaunchedBefore, forKey: "tiloPro.hadLaunchedBeforeUpgrade")

        // Honour a pre-1.5 persisted marker from an earlier install / upgrade.
        if hadLaunchedBefore && hadEarlyAdopterMarker {
            defaults.set(true, forKey: "tiloPro.legacyEarlyAdopterMarker")
        }

        defaults.set(true, forKey: "tiloPro.upgradeMarkersCaptured")
    }

    func bootstrap() async {
        startTransactionListenerIfNeeded()
        await resolveGrandfathering()
        await loadProduct()
        await refreshPurchasedEntitlement()
        recomputeProStatus()
        hasBootstrapped = true
    }

    func loadProduct() async {
        isLoadingProduct = true
        defer { isLoadingProduct = false }

        do {
            let products = try await Product.products(for: [Self.productID])
            product = products.first
            if product == nil {
                debugLog("🛒 StoreKit product missing for \(Self.productID)")
            }
        } catch {
            debugLog("🛒 Failed to load StoreKit product: \(error.localizedDescription)")
        }
    }

    @discardableResult
    func purchase() async -> Bool {
        lastErrorMessage = nil

        if product == nil {
            await loadProduct()
        }

        guard let product else {
            lastErrorMessage = "Tilo Pro isn't available right now. Please try again."
            Analytics.shared.trackPurchaseFailed(reason: "product_unavailable", productId: Self.productID)
            return false
        }

        isPurchasing = true
        defer { isPurchasing = false }

        Analytics.shared.trackPurchaseStarted(productId: product.id)

        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                let transaction = try checkVerified(verification)
                await transaction.finish()
                await refreshPurchasedEntitlement()
                recomputeProStatus()
                if isPurchased {
                    Analytics.shared.trackPurchaseCompleted(productId: product.id, isPro: isPro)
                    return true
                }
                lastErrorMessage = "The purchase couldn't be verified. Please try Restore purchase."
                Analytics.shared.trackPurchaseFailed(reason: "unverified_after_purchase", productId: product.id)
                return false

            case .userCancelled:
                Analytics.shared.trackPurchaseFailed(reason: "cancelled", productId: product.id)
                return false

            case .pending:
                lastErrorMessage = "The purchase is pending approval."
                Analytics.shared.trackPurchaseFailed(reason: "pending", productId: product.id)
                return false

            @unknown default:
                lastErrorMessage = "The purchase couldn't be completed. Please try again."
                Analytics.shared.trackPurchaseFailed(reason: "unknown", productId: product.id)
                return false
            }
        } catch {
            lastErrorMessage = "The purchase couldn't be completed. Please try again."
            Analytics.shared.trackPurchaseFailed(reason: error.localizedDescription, productId: product.id)
            return false
        }
    }

    @discardableResult
    func restorePurchases() async -> Bool {
        lastErrorMessage = nil
        isRestoring = true
        defer { isRestoring = false }

        do {
            try await AppStore.sync()
            await refreshPurchasedEntitlement()
            recomputeProStatus()
            Analytics.shared.trackRestoreCompleted(isPro: isPro)
            if !isPro {
                lastErrorMessage = "No previous Tilo Pro purchase was found."
            }
            return isPro
        } catch {
            lastErrorMessage = "Couldn't restore purchases. Please try again."
            Analytics.shared.trackRestoreCompleted(isPro: isPro)
            return false
        }
    }

    // MARK: - Grandfathering

    private func resolveGrandfathering() async {
        if defaults.bool(forKey: Keys.grandfatheringResolved) {
            isGrandfathered = defaults.bool(forKey: Keys.isGrandfathered)
            return
        }

        var grandfathered = defaults.bool(forKey: Keys.legacyEarlyAdopterMarker)

        do {
            let result = try await AppTransaction.shared
            let transaction = try checkVerified(result)
            let originalVersion = transaction.originalAppVersion
            debugLog("🛒 AppTransaction originalAppVersion: \(originalVersion) env: \(String(describing: transaction.environment))")

            if AppVersionParser.isOriginallyBeforePro(originalVersion) {
                switch transaction.environment {
                case .production:
                    grandfathered = true
                case .sandbox:
                    // TestFlight upgrades keep Pro when the original version is pre-1.5
                    // and this install existed before the Pro build.
                    if defaults.bool(forKey: Keys.legacyEarlyAdopterMarker)
                        || defaults.bool(forKey: Keys.hadLaunchedBeforeUpgrade) {
                        grandfathered = true
                    }
                case .xcode:
                    // Xcode StoreKit reports originalAppVersion 1.0. Fresh local installs stay Free
                    // so purchase and restore can be tested. An existing pre-1.5 marker still counts.
                    if defaults.bool(forKey: Keys.legacyEarlyAdopterMarker) {
                        grandfathered = true
                    }
                default:
                    grandfathered = true
                }
            }
        } catch {
            debugLog("🛒 AppTransaction unavailable: \(error.localizedDescription)")
            // Offline upgrade path: a previous launch plus the legacy marker still counts.
            if defaults.bool(forKey: Keys.legacyEarlyAdopterMarker) {
                grandfathered = true
            } else if defaults.bool(forKey: Keys.hadLaunchedBeforeUpgrade) {
                // Retry on a later launch rather than locking in a Free result.
                isGrandfathered = defaults.bool(forKey: Keys.isGrandfathered)
                return
            }
        }

        isGrandfathered = grandfathered
        defaults.set(grandfathered, forKey: Keys.isGrandfathered)
        defaults.set(true, forKey: Keys.grandfatheringResolved)
        defaults.set(grandfathered, forKey: Keys.isEarlyAdopter)
    }

    // MARK: - StoreKit

    private func startTransactionListenerIfNeeded() {
        guard updatesTask == nil else { return }
        updatesTask = Task { [weak self] in
            for await update in Transaction.updates {
                await self?.handle(transactionUpdate: update)
            }
        }
    }

    private func handle(transactionUpdate: VerificationResult<Transaction>) async {
        do {
            let transaction = try checkVerified(transactionUpdate)
            if transaction.productID == Self.productID {
                await refreshPurchasedEntitlement()
                recomputeProStatus()
            }
            await transaction.finish()
        } catch {
            debugLog("🛒 Unverified transaction update: \(error.localizedDescription)")
        }
    }

    private func refreshPurchasedEntitlement() async {
        var purchased = false

        for await result in Transaction.currentEntitlements {
            guard case .verified(let transaction) = result else { continue }
            guard transaction.productID == Self.productID else { continue }
            guard transaction.revocationDate == nil else { continue }
            purchased = true
            break
        }

        isPurchased = purchased
        defaults.set(purchased, forKey: Keys.isPurchased)
    }

    private func recomputeProStatus() {
        isPro = isPurchased || isGrandfathered
        persistSharedProFlag()
        WidgetCenter.shared.reloadTimelines(ofKind: "TiloWidget")
        WidgetCenter.shared.reloadTimelines(ofKind: "TiloStandByWidget")
    }

    private func persistSharedProFlag() {
        UserDefaults.shared.set(isPro, forKey: Self.sharedProKey)
        SharedCurrencyDataManager.shared.isPro = isPro
    }

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .unverified:
            throw ProEntitlementError.failedVerification
        case .verified(let value):
            return value
        }
    }
}

enum ProEntitlementError: Error {
    case failedVerification
}

/// Parses App Store original version strings, including dotted marketing versions and bare build numbers.
enum AppVersionParser {
    static let proMarketingMajor = 1
    static let proMarketingMinor = 5

    /// `true` when the original App Store version is earlier than 1.5.
    static func isOriginallyBeforePro(_ raw: String) -> Bool {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }

        let numericParts = trimmed
            .split(separator: ".")
            .map { component -> Int in
                let digits = component.prefix { $0.isNumber }
                return Int(digits) ?? 0
            }

        guard let first = numericParts.first else { return false }

        // Dotted marketing versions such as 1.0, 1.4.1 and 1.5.
        if trimmed.contains(".") {
            let minor = numericParts.count > 1 ? numericParts[1] : 0
            if first != proMarketingMajor {
                return first < proMarketingMajor
            }
            return minor < proMarketingMinor
        }

        // A bare "1" is treated as 1.0, which is before 1.5. "2" and above are later majors.
        return first <= proMarketingMajor
    }
}
