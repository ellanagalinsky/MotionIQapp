import SwiftUI

enum MIQColors {
    // MARK: - Text
    static let primaryText = DesignSystem.Colors.textPrimary
    static let secondaryText = DesignSystem.Colors.textSecondary
    static let tertiaryText = DesignSystem.Colors.textTertiary

    // MARK: - Accent
    static let accent = DesignSystem.Colors.accent
    static let accentBlue = DesignSystem.Colors.accent

    // MARK: - Surfaces
    static let background = DesignSystem.Colors.background
    static let groupedBackground = DesignSystem.Colors.surface
    static let cardBackground = DesignSystem.Colors.card
    static let surface = DesignSystem.Colors.surface

    // MARK: - Semantic
    static let success = DesignSystem.Colors.success
    static let warning = DesignSystem.Colors.warning
    static let error = DesignSystem.Colors.error

    // MARK: - Injury Severity
    static let severityMild = DesignSystem.Colors.warning
    static let severityModerate = Color(red: 1.0, green: 0.55, blue: 0.20)
    static let severitySevere = DesignSystem.Colors.error

    // MARK: - Body Map
    static let bodyRegionDefault = Color.white.opacity(0.04)
    static let bodyRegionSelected = DesignSystem.Colors.accent.opacity(0.25)

    // MARK: - Misc
    static let separator = DesignSystem.Colors.separator
    static let border = DesignSystem.Colors.border
}

// MARK: - Adaptive Color Helper

extension Color {
    init(light lightColor: Color, dark darkColor: Color) {
        #if canImport(UIKit)
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(darkColor)
                : UIColor(lightColor)
        })
        #elseif canImport(AppKit)
        self.init(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? NSColor(darkColor)
                : NSColor(lightColor)
        })
        #else
        self = lightColor
        #endif
    }
}
