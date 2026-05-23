import SwiftUI

/// Central design system for MotionIQ.
/// Nike Training Club inspired — bold, dark, high-contrast.
/// Palette: black, dark gray, white, volt green.
enum DesignSystem {

    // MARK: - Colors

    struct Colors {
        // Backgrounds — pure black
        static let background = Color(red: 0.04, green: 0.04, blue: 0.04)       // near black
        static let surface = Color(red: 0.11, green: 0.11, blue: 0.11)           // dark gray
        static let card = Color(red: 0.13, green: 0.13, blue: 0.13)              // card gray
        static let cardElevated = Color(red: 0.17, green: 0.17, blue: 0.17)      // elevated card

        // Text — white to gray
        static let textPrimary = Color.white
        static let textSecondary = Color(red: 0.65, green: 0.65, blue: 0.65)     // medium gray
        static let textTertiary = Color(red: 0.42, green: 0.42, blue: 0.42)      // dark gray

        // Accent — NTC volt green
        static let accent = Color(red: 0.78, green: 1.0, blue: 0.0)              // volt / neon green
        static let accentMuted = Color(red: 0.78, green: 1.0, blue: 0.0).opacity(0.12)

        // Semantic
        static let success = Color(red: 0.20, green: 0.84, blue: 0.44)
        static let warning = Color(red: 1.0, green: 0.72, blue: 0.20)
        static let error = Color(red: 1.0, green: 0.30, blue: 0.26)

        // Borders + separators — subtle
        static let border = Color.white.opacity(0.08)
        static let separator = Color.white.opacity(0.06)
    }

    // MARK: - Typography (NTC: bold, condensed, uppercase headers)

    struct Typography {
        // Tier 1 — Title: screen headers, hero text
        static let largeTitle = Font.system(size: 32, weight: .black, design: .default)
        static let title = Font.system(size: 24, weight: .bold, design: .default)

        // Tier 2 — Section: card titles, sub-headers
        static let headline = Font.system(size: 16, weight: .bold, design: .default)
        static let subheadline = Font.system(size: 14, weight: .semibold, design: .default)

        // Tier 3 — Body: main content text
        static let body = Font.system(size: 15, weight: .regular, design: .default)
        static let callout = Font.system(size: 14, weight: .regular, design: .default)

        // Tier 4 — Caption: labels, tags, timestamps
        static let caption = Font.system(size: 12, weight: .semibold, design: .default)
        static let caption2 = Font.system(size: 11, weight: .medium, design: .default)

        // Specialized — metrics, timers
        static let metric = Font.system(size: 32, weight: .black, design: .rounded).monospacedDigit()
        static let metricSmall = Font.system(size: 22, weight: .bold, design: .rounded).monospacedDigit()
        static let timer = Font.system(size: 56, weight: .ultraLight, design: .rounded).monospacedDigit()
    }

    // MARK: - Spacing

    struct Spacing {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 4
        static let small: CGFloat = 8
        static let compact: CGFloat = 12
        static let medium: CGFloat = 16
        static let large: CGFloat = 24
        static let xl: CGFloat = 32
        static let xxl: CGFloat = 48
    }

    // MARK: - Radius

    struct Radius {
        static let small: CGFloat = 8
        static let medium: CGFloat = 12
        static let card: CGFloat = 16
        static let large: CGFloat = 20
    }

    // MARK: - Animation

    struct Animation {
        static let smooth = SwiftUI.Animation.spring(response: 0.35, dampingFraction: 0.82)
        static let quick = SwiftUI.Animation.spring(response: 0.25, dampingFraction: 0.78)
        static let gentle = SwiftUI.Animation.easeInOut(duration: 0.3)
    }
}

// MARK: - Scale Button Style

struct ScaleButtonStyle: ButtonStyle {
    var pressScale: CGFloat = 0.97

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressScale : 1.0)
            .animation(DesignSystem.Animation.quick, value: configuration.isPressed)
    }
}
