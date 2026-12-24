//
//  AppIconOption.swift
//  Tilo
//
//  Curated alternate Home Screen icons for Tilo Pro.
//

import UIKit

enum AppIconOption: String, CaseIterable, Identifiable {
    case `default` = "Default"
    case obsidian = "Obsidian"
    case silverGlass = "Silver Glass"
    case midnight = "Midnight"
    case passportGold = "Passport Gold"

    var id: String { rawValue }

    /// `nil` restores the primary AppIcon.
    var alternateIconName: String? {
        switch self {
        case .default: return nil
        case .obsidian: return "AppIcon-Obsidian"
        case .silverGlass: return "AppIcon-SilverGlass"
        case .midnight: return "AppIcon-Midnight"
        case .passportGold: return "AppIcon-PassportGold"
        }
    }

    var previewImageName: String {
        switch self {
        case .default: return "IconPreviewDefault"
        case .obsidian: return "IconPreviewObsidian"
        case .silverGlass: return "IconPreviewSilverGlass"
        case .midnight: return "IconPreviewMidnight"
        case .passportGold: return "IconPreviewPassportGold"
        }
    }

    static var current: AppIconOption {
        let name = UIApplication.shared.alternateIconName
        return AppIconOption.allCases.first { $0.alternateIconName == name } ?? .default
    }
}

@MainActor
enum AppIconSwitcher {
    static var supportsAlternateIcons: Bool {
        UIApplication.shared.supportsAlternateIcons
    }

    static func apply(_ option: AppIconOption) async throws {
        guard UIApplication.shared.supportsAlternateIcons else { return }
        guard UIApplication.shared.alternateIconName != option.alternateIconName else { return }
        try await UIApplication.shared.setAlternateIconName(option.alternateIconName)
    }
}
