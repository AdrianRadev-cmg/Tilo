//
//  MultiCurrencyModelTests.swift
//  TiloTests
//
//  Pair sync, basket limits, free-tier gating, and unit-rate precision.
//

import XCTest
@testable import Tilo

@MainActor
final class MultiCurrencyModelTests: XCTestCase {
    func testSyncFromPairPreservesActiveCurrencyAndAmountWithoutDuplicates() {
        let model = MultiCurrencyModel(defaults: freshDefaults())
        model.currencies = ["USD", "EUR", "GBP", "JPY"].compactMap { MultiCurrencyModel.currency(for: $0) }
        model.persist()

        model.syncFromPair(baseCode: "GBP", targetCode: "JPY", amount: 250, isPro: true)

        XCTAssertEqual(model.activeCode, "GBP")
        XCTAssertEqual(model.activeAmount, 250)
        XCTAssertEqual(Set(model.currencies.map(\.code)).count, model.currencies.count)
        XCTAssertTrue(model.currencies.contains { $0.code == "GBP" })
        XCTAssertTrue(model.currencies.contains { $0.code == "JPY" })
        XCTAssertLessThanOrEqual(model.currencies.count, MultiCurrencyModel.maxCurrencies)
    }

    func testBasketPersistenceEnforcesMinimumAndMaximum() {
        let store = freshDefaults()
        let model = MultiCurrencyModel(defaults: store)
        model.currencies = ["USD", "EUR", "GBP", "JPY", "THB", "AUD", "CAD"].compactMap { MultiCurrencyModel.currency(for: $0) }
        model.persist()

        let loaded = MultiCurrencyModel.loadPersistedCurrencies(from: store)
        XCTAssertEqual(loaded?.count, MultiCurrencyModel.maxCurrencies)
        XCTAssertGreaterThanOrEqual(loaded?.count ?? 0, MultiCurrencyModel.minCurrencies)

        store.set(try? JSONEncoder().encode(["USD"]), forKey: MultiCurrencyModel.storageKey)
        XCTAssertNil(MultiCurrencyModel.loadPersistedCurrencies(from: store))
    }

    func testFreeTierAddRoutesToPaywall() {
        let model = MultiCurrencyModel(defaults: freshDefaults())
        model.syncFromPair(baseCode: "GBP", targetCode: "EUR", amount: 100, isPro: false)
        PaywallPresenter.shared.dismiss()

        let openedPicker = model.beginAddCurrency(isPro: false)

        XCTAssertFalse(openedPicker)
        XCTAssertEqual(model.visibleCurrencies(isPro: false, baseCode: "GBP", targetCode: "EUR").count, 2)
        XCTAssertTrue(PaywallPresenter.shared.isPresented)
        XCTAssertEqual(PaywallPresenter.shared.source, "multi_currency")
    }

    func testMakeActiveClearsAmountWhenConvertedValueIsMissing() {
        let model = MultiCurrencyModel(defaults: freshDefaults())
        model.syncFromPair(baseCode: "GBP", targetCode: "EUR", amount: 100, isPro: false)
        model.currencies = ["GBP", "JPY"].compactMap { MultiCurrencyModel.currency(for: $0) }
        model.applyRates(["GBP": 1.0])

        model.makeActive(MultiCurrencyModel.currency(for: "JPY")!)

        XCTAssertEqual(model.activeCode, "JPY")
        XCTAssertEqual(model.activeAmount, 0)
        XCTAssertEqual(model.amountText, "")
    }

    func testMagnitudeAwareRateFormatting() {
        XCTAssertEqual(MultiCurrencyModel.formatUnitRate(194.2), "194.20")
        XCTAssertEqual(MultiCurrencyModel.formatUnitRate(1.2745), "1.2745")
        XCTAssertEqual(MultiCurrencyModel.formatUnitRate(0.000038), "0.000038")
    }

    private func freshDefaults() -> UserDefaults {
        let name = "tilo.tests.\(UUID().uuidString)"
        let store = UserDefaults(suiteName: name)!
        store.removePersistentDomain(forName: name)
        return store
    }
}
