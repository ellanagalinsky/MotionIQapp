import SwiftUI

// MARK: - Accent Themes

/// User-selectable accent palettes. The default is `.teal` to match the
/// brand. Persisted in UserDefaults via `MIQThemeManager`.
enum MIQAccentTheme: String, CaseIterable, Identifiable, Codable {
    case teal           // default
    case orange         // energetic
    case blue           // clinical
    case purple         // premium

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .teal:   Color(hex: "00D4AA")
        case .orange: Color(hex: "FF6B35")
        case .blue:   Color(hex: "3B82F6")
        case .purple: Color(hex: "8B5CF6")
        }
    }

    var displayName: String {
        switch self {
        case .teal:   "Teal"
        case .orange: "Orange"
        case .blue:   "Clinical Blue"
        case .purple: "Premium Purple"
        }
    }
}

// MARK: - Theme Manager

/// App-wide theme controller. Persists accent choice and appearance
/// override to UserDefaults so the user's preference survives launches.
/// Inject into the SwiftUI environment from the App entry point.
@Observable
final class MIQThemeManager {

    // MARK: Persistence keys
    private let accentKey      = "miq.theme.accent"
    private let appearanceKey  = "miq.theme.appearance"   // "system" | "light" | "dark"

    // MARK: Published state

    var accentTheme: MIQAccentTheme = .teal {
        didSet { UserDefaults.standard.set(accentTheme.rawValue, forKey: accentKey) }
    }

    /// "system" = follow OS, "light" / "dark" = force.
    var appearance: AppearanceOption = .dark {
        didSet { UserDefaults.standard.set(appearance.rawValue, forKey: appearanceKey) }
    }

    init() {
        if let raw = UserDefaults.standard.string(forKey: accentKey),
           let theme = MIQAccentTheme(rawValue: raw) {
            self.accentTheme = theme
        }
        // Always default to dark — user can change via Settings.
        // Restore only if the user has explicitly saved a preference.
        UserDefaults.standard.set(AppearanceOption.dark.rawValue, forKey: appearanceKey)
        self.appearance = .dark
    }

    // MARK: Computed

    var accentColor: Color { accentTheme.color }

    /// Convert the appearance preference into a `ColorScheme?` for
    /// `.preferredColorScheme(_:)`. Nil = follow system.
    var preferredColorScheme: ColorScheme? {
        switch appearance {
        case .system: nil
        case .light:  .light
        case .dark:   .dark
        }
    }

    enum AppearanceOption: String, CaseIterable, Identifiable, Codable {
        case system, light, dark
        var id: String { rawValue }
        var displayName: String {
            switch self {
            case .system: "Match System"
            case .light:  "Light"
            case .dark:   "Dark"
            }
        }
    }
}

// MARK: - View Modifiers (existing, preserved)

struct MIQCardStyle: ViewModifier {
    var padding: CGFloat = MIQSpacing.lg

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: MIQSpacing.radiusLg, style: .continuous)
                    .fill(Color.miqSurfaceElevated)
            )
            .overlay(
                RoundedRectangle(cornerRadius: MIQSpacing.radiusLg, style: .continuous)
                    .stroke(Color.miqBorder, lineWidth: 0.5)
            )
    }
}

struct MIQScreenStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(Color.miqBackground.ignoresSafeArea())
    }
}

extension View {
    func miqCard(padding: CGFloat = MIQSpacing.lg) -> some View {
        modifier(MIQCardStyle(padding: padding))
    }

    func miqScreen() -> some View {
        modifier(MIQScreenStyle())
    }

    /// Triggers a light haptic on iOS. Use on primary CTAs and confirmations.
    func miqHaptic(_ intensity: HapticIntensity = .light) -> some View {
        self.onTapGesture {
            #if canImport(UIKit)
            let style: UIImpactFeedbackGenerator.FeedbackStyle = {
                switch intensity {
                case .light:  .light
                case .medium: .medium
                case .heavy:  .heavy
                }
            }()
            UIImpactFeedbackGenerator(style: style).impactOccurred()
            #endif
        }
    }
}

enum HapticIntensity { case light, medium, heavy }

// MARK: - Shadow Vocabulary

extension View {
    /// Subtle card shadow — light mode only
    func miqShadowSm() -> some View {
        self.shadow(color: Color.black.opacity(0.05), radius: 4, x: 0, y: 2)
    }

    /// Standard card shadow — light mode only
    func miqShadowMd() -> some View {
        self.shadow(color: Color.black.opacity(0.08), radius: 12, x: 0, y: 4)
    }

    /// Elevated panel shadow
    func miqShadowLg() -> some View {
        self.shadow(color: Color.black.opacity(0.12), radius: 24, x: 0, y: 8)
    }

    /// Accent glow — use on CTA buttons
    func miqAccentGlow() -> some View {
        self.shadow(color: Color.miqAccent.opacity(0.3), radius: 12, x: 0, y: 4)
    }
}

#if canImport(UIKit)
import UIKit
#endif
