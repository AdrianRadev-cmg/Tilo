//
//  PaywallPresenter.swift
//  Tilo
//
//  Shared presentation state for the Tilo Pro paywall.
//

import Foundation

@MainActor
@Observable
final class PaywallPresenter {
    static let shared = PaywallPresenter()

    var isPresented = false
    var source = "unknown"

    private init() {}

    func present(source: String) {
        self.source = source
        isPresented = true
    }

    func dismiss() {
        isPresented = false
    }
}
