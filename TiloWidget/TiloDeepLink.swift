//
//  TiloDeepLink.swift
//  TiloWidget
//
//  Typed tilo:// destinations shared by the app, widgets, and App Intents.
//  Keep this file identical to Tilo/Shared/TiloDeepLink.swift.
//

import Foundation

/// Destinations reachable from widgets, Control Centre, Shortcuts, and the Action Button.
enum TiloDeepLink: String, Equatable, Sendable, CaseIterable {
    case convert
    case scan
    case landing
    case markup
    case pro
    case widgetTap = "widget-tap"

    static let scheme = "tilo"
    static let pendingRouteKey = "pendingTiloDeepLink"

    var host: String { rawValue }

    var url: URL {
        URL(string: "\(Self.scheme)://\(host)")!
    }

    /// Parses `tilo://convert`, `tilo://scan`, `tilo://landing`, `tilo://markup`, `tilo://pro`, and `tilo://widget-tap`.
    static func parse(_ url: URL) -> TiloDeepLink? {
        guard url.scheme?.lowercased() == scheme else { return nil }

        if let host = url.host?.lowercased(), let link = TiloDeepLink(rawValue: host) {
            return link
        }

        let path = url.path
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            .lowercased()
        guard !path.isEmpty else { return nil }
        return TiloDeepLink(rawValue: path)
    }

    static func parse(_ string: String) -> TiloDeepLink? {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed) else { return nil }
        return parse(url)
    }
}

/// App Group hand-off so Control Centre and Lock Screen launches open the right screen.
enum TiloPendingRoute {
    static func store(_ link: TiloDeepLink) {
        UserDefaults.shared.set(link.host, forKey: TiloDeepLink.pendingRouteKey)
    }

    static func consume() -> TiloDeepLink? {
        guard let host = UserDefaults.shared.string(forKey: TiloDeepLink.pendingRouteKey) else {
            return nil
        }
        UserDefaults.shared.removeObject(forKey: TiloDeepLink.pendingRouteKey)
        return TiloDeepLink(rawValue: host)
    }
}
