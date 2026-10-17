import SwiftUI

// MARK: - Brand & Semantic Colors

extension Color {

    // MARK: Brand

    /// Deep navy — primary brand color (used on dark/light surfaces alike).
    static let miqPrimary = Color(
        light: Color(hex: "0A1628"),
        dark:  Color(hex: "FFFFFF")
    )

    /// Electric teal — default accent (CTA, progress, active state).
    static let miqAccent = Color(
        light: Color(hex: "00D4AA"),
        dark:  Color(hex: "00D4AA")
    )

    /// Energized orange — secondary accent (alerts, warm focus).
    static let miqAccentWarm = Color(
        light: Color(hex: "FF6B35"),
        dark:  Color(hex: "FF8552")
    )

    // MARK: Semantic — these MEAN something

    static let miqSafe = Color(
        light: Color(hex: "22C55E"),
        dark:  Color(hex: "4ADE80")
    )
    static let miqCaution = Color(
        light: Color(hex: "F59E0B"),
        dark:  Color(hex: "FBBF24")
    )
    static let miqDanger = Color(
        light: Color(hex: "EF4444"),
        dark:  Color(hex: "F87171")
    )
    static let miqRehab = Color(
        light: Color(hex: "3B82F6"),
        dark:  Color(hex: "60A5FA")
    )

    // MARK: Rehab Phase Colors

    static let phaseAcute = Color(
        light: Color(hex: "EF4444"),
        dark:  Color(hex: "F87171")
    )
    static let phaseSubacute = Color(
        light: Color(hex: "F97316"),
        dark:  Color(hex: "FB923C")
    )
    static let phaseReturnFunc = Color(
        light: Color(hex: "EAB308"),
        dark:  Color(hex: "FACC15")
    )
    static let phaseReturnSport = Color(
        light: Color(hex: "22C55E"),
        dark:  Color(hex: "4ADE80")
    )

    // MARK: Backgrounds (light + dark adaptive)

    // Dark mode is the product: a near-black canvas, two clearly separated
    // surface steps, and soft white type so large headlines don't glare.
    static let miqBackground = Color(
        light: Color(hex: "FFFFFF"),
        dark:  Color(hex: "09090B")
    )
    static let miqSurface = Color(
        light: Color(hex: "F8F9FA"),
        dark:  Color(hex: "121216")
    )
    static let miqSurfaceElevated = Color(
        light: Color(hex: "FFFFFF"),
        dark:  Color(hex: "18181D")
    )
    static let miqSurfaceOverlay = Color(
        light: Color(hex: "F1F3F5"),
        dark:  Color(hex: "202027")
    )

    /// Accent at low opacity: selected states and quiet emphasis.
    static let miqAccentSoft = Color(
        light: Color(hex: "00D4AA").opacity(0.12),
        dark:  Color(hex: "00D4AA").opacity(0.14)
    )

    // MARK: Text

    static let miqTextPrimary = Color(
        light: Color(hex: "0A1628"),
        dark:  Color(hex: "F4F5F7")
    )
    static let miqTextSecondary = Color(
        light: Color(hex: "6B7280"),
        dark:  Color(hex: "A1A6B0")
    )
    static let miqTextTertiary = Color(
        light: Color(hex: "9CA3AF"),
        dark:  Color(hex: "646A76")
    )
    static let miqTextInverse = Color(
        light: Color(hex: "FFFFFF"),
        dark:  Color(hex: "0A1628")
    )

    // MARK: Borders

    static let miqBorder = Color(
        light: Color(hex: "E5E7EB"),
        dark:  Color(hex: "12FFFFFF")
    )
    static let miqBorderStrong = Color(
        light: Color(hex: "D1D5DB"),
        dark:  Color(hex: "21FFFFFF")
    )
}

// MARK: - Legacy MIQColors namespace (kept so existing views compile)

enum MIQColors {
    // Text
    static let primaryText      = Color.miqTextPrimary
    static let secondaryText    = Color.miqTextSecondary
    static let tertiaryText     = Color.miqTextTertiary

    // Accent
    static let accent           = Color.miqAccent
    static let accentBlue       = Color.miqAccent

    // Surfaces
    static let background       = Color.miqBackground
    static let groupedBackground = Color.miqSurface
    static let cardBackground   = Color.miqSurfaceElevated
    static let surface          = Color.miqSurface

    // Semantic
    static let success          = Color.miqSafe
    static let warning          = Color.miqCaution
    static let error            = Color.miqDanger

    // Injury Severity — uses the new phase colors which align with severity
    static let severityMild     = Color.phaseReturnFunc   // amber/yellow
    static let severityModerate = Color.phaseSubacute     // orange
    static let severitySevere   = Color.phaseAcute        // red

    // Body Map
    static let bodyRegionDefault  = Color.white.opacity(0.04)
    static let bodyRegionSelected = Color.miqAccent.opacity(0.25)

    // Misc
    static let separator        = Color.miqBorder
    static let border           = Color.miqBorder
}

// MARK: - Adaptive Color Helper

// (Color(hex:) is defined in Utilities/Extensions/Color+Hex.swift)

extension Color {
    /// Selects between light and dark color based on the current appearance.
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
