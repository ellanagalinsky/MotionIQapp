import SwiftUI

enum MIQColors {
    // MARK: - Primary Palette (adaptive light/dark)
    
    /// Primary text color
    static let primaryText = Color.primary
    
    /// Secondary text color - muted gray
    static let secondaryText = Color.secondary
    
    /// Tertiary text color
    static let tertiaryText = Color.secondary.opacity(0.6)
    
    // MARK: - Accent Colors
    
    /// Sage green - primary accent for CTAs, active states
    static let accent = Color(light: .init(red: 0.42, green: 0.60, blue: 0.48),
                              dark: .init(red: 0.52, green: 0.72, blue: 0.56))
    
    /// Steel blue - secondary accent for selections, info
    static let accentBlue = Color(light: .init(red: 0.38, green: 0.52, blue: 0.65),
                                  dark: .init(red: 0.48, green: 0.64, blue: 0.78))
    
    // MARK: - Surfaces
    
    /// Main background
    static let background = Color(light: .white, dark: .black)
    
    /// Grouped background
    static let groupedBackground = Color(light: .init(red: 0.95, green: 0.95, blue: 0.97),
                                          dark: .init(red: 0.07, green: 0.07, blue: 0.07))
    
    /// Card / elevated surface background
    static let cardBackground = Color(light: .white,
                                      dark: .init(red: 0.14, green: 0.14, blue: 0.16))
    
    /// Subtle surface for sections
    static let surface = Color(light: .init(red: 0.96, green: 0.96, blue: 0.97),
                               dark: .init(red: 0.11, green: 0.11, blue: 0.12))
    
    // MARK: - Semantic Colors
    
    static let success = Color(light: .init(red: 0.30, green: 0.69, blue: 0.31),
                               dark: .init(red: 0.40, green: 0.78, blue: 0.42))
    
    static let warning = Color(light: .init(red: 0.93, green: 0.65, blue: 0.20),
                               dark: .init(red: 1.0, green: 0.76, blue: 0.30))
    
    static let error = Color(light: .init(red: 0.85, green: 0.26, blue: 0.22),
                             dark: .init(red: 0.94, green: 0.36, blue: 0.32))
    
    // MARK: - Injury Severity Colors
    
    static let severityMild = Color(light: .init(red: 0.96, green: 0.82, blue: 0.25),
                                    dark: .init(red: 1.0, green: 0.88, blue: 0.35))
    
    static let severityModerate = Color(light: .init(red: 0.95, green: 0.55, blue: 0.20),
                                        dark: .init(red: 1.0, green: 0.65, blue: 0.30))
    
    static let severitySevere = Color(light: .init(red: 0.85, green: 0.26, blue: 0.22),
                                      dark: .init(red: 0.94, green: 0.36, blue: 0.32))
    
    // MARK: - Body Map Colors
    
    static let bodyRegionDefault = Color(light: .init(red: 0.88, green: 0.89, blue: 0.90),
                                         dark: .init(red: 0.25, green: 0.26, blue: 0.28))
    
    static let bodyRegionSelected = Color(light: .init(red: 0.38, green: 0.52, blue: 0.65).opacity(0.4),
                                          dark: .init(red: 0.48, green: 0.64, blue: 0.78).opacity(0.4))
    
    // MARK: - Misc
    
    static let separator = Color.secondary.opacity(0.2)
    static let border = Color.secondary.opacity(0.3)
}

// MARK: - Adaptive Color Helper

extension Color {
    /// Creates an adaptive color that switches between light and dark variants.
    /// Uses the system trait collection to determine which color to use.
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
