//
//  AppNavigationRouter.swift
//  Tilo
//
//  Observable destination trigger for App Intents, widgets, and deep links.
//

import Foundation

extension Notification.Name {
    static let tiloDeepLink = Notification.Name("tiloDeepLink")
}

/// Shared navigation trigger so Shortcuts and Control Centre open the exact Tilo screen.
@MainActor
@Observable
final class AppNavigationRouter {
    static let shared = AppNavigationRouter()

    /// Latest destination waiting for `HomeView` to present.
    private(set) var pending: TiloDeepLink?

    /// Bumps whenever a destination is requested so SwiftUI `onChange` always fires.
    private(set) var generation = 0

    private init() {}

    func open(_ link: TiloDeepLink) {
        pending = link
        generation += 1
        TiloPendingRoute.store(link)
        NotificationCenter.default.post(name: .tiloDeepLink, object: link.host)
    }

    func consume() -> TiloDeepLink? {
        let link = pending ?? TiloPendingRoute.consume()
        pending = nil
        if link != nil {
            _ = TiloPendingRoute.consume()
        }
        return link
    }

    /// Reads a Control Centre / Action Button hand-off written while the app was closed.
    func ingestPendingRouteIfNeeded() {
        guard pending == nil, let stored = TiloPendingRoute.consume() else { return }
        pending = stored
        generation += 1
    }
}
