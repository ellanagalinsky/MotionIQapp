import SwiftUI

/// Compatibility layer over the MIQ design system. Every token here is now
/// an alias to the adaptive `.miq*` color, `Font.miq*` typography, and
/// `MIQSpacing` scale — so existing views referencing `DesignSystem.*` pick
/// up the new teal / light-aware system without any view-side edits.
enum DesignSystem {

    struct Colors {
        // Backgrounds — adaptive (light + dark)
        static var background:    Color { .miqBackground }
        static var surface:       Color { .miqSurface }
        static var card:          Color { .miqSurfaceElevated }
        static var cardElevated:  Color { .miqSurfaceOverlay }

        // Text
        static var textPrimary:   Color { .miqTextPrimary }
        static var textSecondary: Color { .miqTextSecondary }
        static var textTertiary:  Color { .miqTextTertiary }

        // Accent — teal, not volt green
        static var accent:        Color { .miqAccent }
        static var accentMuted:   Color { .miqAccent.opacity(0.12) }
        static var accentWarm:    Color { .miqAccentWarm }

        // Semantic
        static var success:       Color { .miqSafe }
        static var warning:       Color { .miqCaution }
        static var error:         Color { .miqDanger }

        // Borders
        static var border:        Color { .miqBorder }
        static var separator:     Color { .miqBorder.opacity(0.6) }
    }

    struct Typography {
        static let largeTitle  = Font.miqDisplaySm
        static let title       = Font.miqH1
        static let headline    = Font.miqH3
        static let subheadline = Font.miqBodySmMed
        static let body        = Font.miqBody
        static let callout     = Font.miqBodySm
        static let caption     = Font.miqLabel
        static let caption2    = Font.miqCaption
        static let metric      = Font.miqMonoLg
        static let metricSmall = Font.miqMono
        static let timer       = Font.miqDisplaySm
    }

    struct Spacing {
        static let xxs:     CGFloat = MIQSpacing.xxs
        static let xs:      CGFloat = MIQSpacing.xs
        static let small:   CGFloat = MIQSpacing.sm
        static let compact: CGFloat = MIQSpacing.sm
        static let medium:  CGFloat = MIQSpacing.md
        static let large:   CGFloat = MIQSpacing.lg
        static let xl:      CGFloat = MIQSpacing.xl
        static let xxl:     CGFloat = MIQSpacing.xxl
    }

    struct Radius {
        static let small:  CGFloat = MIQSpacing.radiusSm
        static let medium: CGFloat = MIQSpacing.radiusMd
        static let card:   CGFloat = MIQSpacing.radiusLg
        static let large:  CGFloat = MIQSpacing.radiusXl
    }

    struct Animation {
        static let smooth = SwiftUI.Animation.spring(response: 0.35, dampingFraction: 0.82)
        static let quick  = SwiftUI.Animation.spring(response: 0.25, dampingFraction: 0.78)
        static let gentle = SwiftUI.Animation.easeInOut(duration: 0.3)
    }
}

struct ScaleButtonStyle: ButtonStyle {
    var pressScale: CGFloat = 0.97
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressScale : 1.0)
            .animation(DesignSystem.Animation.quick, value: configuration.isPressed)
    }
}
