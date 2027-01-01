//
//  AppIconOption.swift
//  Tilo
//
//  Tilo Design's 6-icon alternate Home Screen set.
//

import UIKit

enum AppIconOption: String, CaseIterable, Identifiable {
    case `default` = "Default"
    case obsidian = "Obsidian"
    case liquidGlass = "Liquid Glass"
    case ultraviolet = "Ultraviolet"
    case porcelain = "Porcelain"
    case titanium = "Titanium"

    var id: String { rawValue }

    /// `nil` restores the primary AppIcon. Default is free; the rest are Pro.
    var alternateIconName: String? {
        switch self {
        case .default: return nil
        case .obsidian: return "AppIcon-Obsidian"
        case .liquidGlass: return "AppIcon-LiquidGlass"
        case .ultraviolet: return "AppIcon-Ultraviolet"
        case .porcelain: return "AppIcon-Porcelain"
        case .titanium: return "AppIcon-Titanium"
        }
    }

    var previewImageName: String {
        switch self {
        case .default: return "IconPreviewDefault"
        case .obsidian: return "IconPreviewObsidian"
        case .liquidGlass: return "IconPreviewLiquidGlass"
        case .ultraviolet: return "IconPreviewUltraviolet"
        case .porcelain: return "IconPreviewPorcelain"
        case .titanium: return "IconPreviewTitanium"
        }
    }

    var requiresPro: Bool {
        self != .default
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
