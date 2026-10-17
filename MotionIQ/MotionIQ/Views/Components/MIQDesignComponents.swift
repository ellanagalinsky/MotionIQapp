import SwiftUI

// ════════════════════════════════════════════════════════════════════════════
// MIQ Design System Components
// ════════════════════════════════════════════════════════════════════════════
//
// New design system components, additive to the existing MIQCard /
// MIQButton family. Naming prefix `MIQ` is preserved. Each component:
//   - Reads colors from the semantic palette (Color.miqAccent, etc.)
//   - Adapts to light + dark via the adaptive Color initializers
//   - Animates state changes with spring()
//   - Triggers haptics where appropriate (PrimaryButton, SetLogger)

// MARK: - MIQStatCard

/// Large number + label card used on the home dashboard and program
/// detail screens. The hero numeric is rendered in monospaced bold so
/// digits maintain a tight column width when values change.
struct MIQStatCard: View {
    let value: String
    let label: String
    var icon: String? = nil
    var trend: ProgressionTrend? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: MIQSpacing.xs) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Color.miqAccent)
            }
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(value)
                    .font(.miqMonoLg)
                    .foregroundStyle(Color.miqTextPrimary)
                if let trend, trend != .unknown {
                    Image(systemName: trend.icon)
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundStyle(trendColor(trend))
                }
            }
            Text(label.uppercased())
                .font(.miqLabel)
                .foregroundStyle(Color.miqTextTertiary)
                .tracking(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(MIQSpacing.cardPadding)
        .background(
            RoundedRectangle(cornerRadius: MIQSpacing.radiusLg, style: .continuous)
                .fill(Color.miqSurfaceElevated)
        )
        .overlay(
            RoundedRectangle(cornerRadius: MIQSpacing.radiusLg, style: .continuous)
                .stroke(Color.miqBorder, lineWidth: 0.5)
        )
    }

    private func trendColor(_ t: ProgressionTrend) -> Color {
        switch t {
        case .up:      Color.miqSafe
        case .down:    Color.miqDanger
        case .stable:  Color.miqTextTertiary
        case .unknown: Color.miqTextTertiary
        }
    }
}

// MARK: - MIQPhaseCard

/// Rehab phase banner with color + progress. Surfaces the user's current
/// phase from `RehabPhaseEngine` and lets them tap to learn what unlocks next.
struct MIQPhaseCard: View {
    let phase: RehabPhase
    let progress: Double      // 0...1 toward the next phase
    var onTap: (() -> Void)? = nil

    private var phaseColor: Color {
        switch phase {
        case .acute:            Color.phaseAcute
        case .subacute:         Color.phaseSubacute
        case .returnToFunction: Color.phaseReturnFunc
        case .returnToSport:    Color.phaseReturnSport
        }
    }

    var body: some View {
        Button {
            onTap?()
        } label: {
            VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                HStack(spacing: MIQSpacing.sm) {
                    Image(systemName: phase.icon)
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(phaseColor)
                    Text("REHAB PHASE")
                        .font(.miqLabel)
                        .tracking(1.5)
                        .foregroundStyle(Color.miqTextTertiary)
                    Spacer()
                }
                Text(phase.displayName)
                    .font(.miqH2)
                    .foregroundStyle(Color.miqTextPrimary)
                Text(phase.description)
                    .font(.miqBodySm)
                    .foregroundStyle(Color.miqTextSecondary)
                    .multilineTextAlignment(.leading)

                // Progress bar — colored by phase
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(phaseColor.opacity(0.15))
                        Capsule()
                            .fill(phaseColor)
                            .frame(width: geo.size.width * max(0, min(1, progress)))
                            .animation(.spring(response: 0.5), value: progress)
                    }
                }
                .frame(height: 6)
            }
            .padding(MIQSpacing.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: MIQSpacing.radiusLg, style: .continuous)
                    .fill(Color.miqSurfaceElevated)
            )
            .overlay(
                RoundedRectangle(cornerRadius: MIQSpacing.radiusLg, style: .continuous)
                    .stroke(phaseColor.opacity(0.3), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - MIQPrimaryButton

/// Full-width accent-filled CTA. Light haptic on tap.
struct MIQPrimaryButton: View {
    let title: String
    var icon: String? = nil
    var isLoading: Bool = false
    let action: () -> Void

    @Environment(\.miqAccentColor) private var accent

    var body: some View {
        Button {
            #if canImport(UIKit)
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            #endif
            action()
        } label: {
            HStack(spacing: MIQSpacing.sm) {
                if isLoading {
                    ProgressView().tint(Color.miqTextInverse)
                } else {
                    if let icon {
                        Image(systemName: icon)
                            .font(.system(size: 13, weight: .bold))
                    }
                    Text(title.uppercased())
                        .font(.miqH4)
                        .tracking(1)
                }
            }
            .foregroundStyle(Color.miqTextInverse)
            .frame(maxWidth: .infinity)
            .frame(height: MIQSpacing.buttonHeight)
            .background(
                RoundedRectangle(cornerRadius: MIQSpacing.radiusMd, style: .continuous)
                    .fill(accent)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - MIQSecondaryButton

struct MIQSecondaryButton: View {
    let title: String
    var icon: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: MIQSpacing.sm) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 13, weight: .bold))
                }
                Text(title.uppercased())
                    .font(.miqH4)
                    .tracking(1)
            }
            .foregroundStyle(Color.miqTextPrimary)
            .frame(maxWidth: .infinity)
            .frame(height: MIQSpacing.buttonHeight)
            .background(
                RoundedRectangle(cornerRadius: MIQSpacing.radiusMd, style: .continuous)
                    .stroke(Color.miqBorderStrong, lineWidth: 1.5)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - MIQGhostButton

struct MIQGhostButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.miqBodyMed)
                .foregroundStyle(Color.miqAccent)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - MIQIconButton

struct MIQIconButton: View {
    let systemName: String
    var size: CGFloat = 44
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Color.miqTextPrimary)
                .frame(width: size, height: size)
                .background(
                    Circle().fill(Color.miqSurfaceOverlay)
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - MIQSafetyBadge

enum MIQSafetyClass {
    case safe, modify, avoidAcute, contraindicated

    var label: String {
        switch self {
        case .safe:            "✓ Safe"
        case .modify:          "⚠ Modify"
        case .avoidAcute:      "⏸ Avoid Now"
        case .contraindicated: "✕ Avoid"
        }
    }
    var color: Color {
        switch self {
        case .safe:            Color.miqSafe
        case .modify:          Color.miqCaution
        case .avoidAcute:      Color.phaseSubacute
        case .contraindicated: Color.miqDanger
        }
    }
}

/// Pill badge surfaced on every exercise card to show its safety class
/// for the user's current injury / phase context.
struct MIQSafetyBadge: View {
    let safety: MIQSafetyClass

    var body: some View {
        Text(safety.label)
            .font(.miqLabel)
            .foregroundStyle(safety.color)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(
                Capsule().fill(safety.color.opacity(0.12))
            )
    }
}

// MARK: - MIQSeverityChip

/// Pulsing red dot + chip for severe injuries; static for mild/moderate.
/// Single source of truth for how injury severity is rendered everywhere.
struct MIQSeverityChip: View {
    let severity: Severity
    @State private var pulse: Bool = false

    private var color: Color {
        switch severity {
        case .mild:     Color.miqCaution
        case .moderate: Color.phaseSubacute
        case .severe:   Color.miqDanger
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
                .scaleEffect(severity == .severe && pulse ? 1.4 : 1.0)
                .opacity(severity == .severe && pulse ? 0.6 : 1.0)
                .animation(
                    severity == .severe
                        ? .easeInOut(duration: 0.9).repeatForever(autoreverses: true)
                        : .default,
                    value: pulse
                )

            Text(severity.displayName.uppercased())
                .font(.miqLabel)
                .foregroundStyle(color)
                .tracking(0.8)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(Capsule().fill(color.opacity(0.12)))
        .onAppear {
            if severity == .severe { pulse = true }
        }
    }
}

// MARK: - MIQAnatomyTag

/// Muscle group pill tag used on exercise rows ("Quadriceps", "Glutes").
struct MIQAnatomyTag: View {
    let label: String

    var body: some View {
        Text(label)
            .font(.miqCaption)
            .foregroundStyle(Color.miqTextSecondary)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(
                Capsule().fill(Color.miqSurfaceOverlay)
            )
    }
}

// MARK: - MIQJointLoadBar

/// Horizontal 0–10 bar visualizing joint stress for a specific joint.
/// Bar color shifts from teal → amber → red as the score climbs.
struct MIQJointLoadBar: View {
    let jointName: String
    let score: Int        // 0–10

    private var fillColor: Color {
        switch score {
        case ..<4:   Color.miqSafe
        case 4..<7:  Color.miqCaution
        default:     Color.miqDanger
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(jointName)
                    .font(.miqCaption)
                    .foregroundStyle(Color.miqTextSecondary)
                Spacer()
                Text("\(score)/10")
                    .font(.miqMonoSm)
                    .foregroundStyle(fillColor)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.miqBorder)
                    Capsule()
                        .fill(fillColor)
                        .frame(width: geo.size.width * (CGFloat(score) / 10.0))
                }
            }
            .frame(height: 4)
        }
    }
}

// MARK: - MIQProgressRing

/// Circular progress ring. Used for program completion %, weekly target,
/// and phase advancement. Animates value changes with spring.
struct MIQProgressRing: View {
    let progress: Double      // 0...1
    var lineWidth: CGFloat = 8
    var size: CGFloat = 80
    var label: String? = nil

    @Environment(\.miqAccentColor) private var accent

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.miqBorder, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0, min(1, progress)))
                .stroke(accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(response: 0.5, dampingFraction: 0.85), value: progress)
            VStack(spacing: 2) {
                Text("\(Int((max(0, min(1, progress))) * 100))%")
                    .font(.miqMono)
                    .foregroundStyle(Color.miqTextPrimary)
                if let label {
                    Text(label.uppercased())
                        .font(.miqCaption)
                        .tracking(1)
                        .foregroundStyle(Color.miqTextTertiary)
                }
            }
        }
        .frame(width: size, height: size)
    }
}

// MARK: - MIQMetricRow

struct MIQMetricRow: View {
    let label: String
    let value: String
    var icon: String? = nil

    var body: some View {
        HStack {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 14))
                    .foregroundStyle(Color.miqTextTertiary)
                    .frame(width: 18)
            }
            Text(label)
                .font(.miqBodySm)
                .foregroundStyle(Color.miqTextSecondary)
            Spacer()
            Text(value)
                .font(.miqBodySmMed)
                .foregroundStyle(Color.miqTextPrimary)
                .monospacedDigit()
        }
        .padding(.vertical, MIQSpacing.sm)
    }
}

// MARK: - MIQCoachingCard

/// Collapsible coaching cue card with three tabs: Medical / Rehab / Coach.
/// Data sourced from `ClinicalCoachingEngine.cues(...)`.
struct MIQCoachingCard: View {
    let cues: CoachingCueSet
    @State private var selectedTab: Tab = .rehab
    @State private var isExpanded: Bool = true

    enum Tab: String, CaseIterable { case medical, rehab, performance }

    var body: some View {
        VStack(alignment: .leading, spacing: MIQSpacing.md) {
            Button {
                withAnimation(.spring(response: 0.4)) { isExpanded.toggle() }
            } label: {
                HStack {
                    Image(systemName: "stethoscope")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color.miqAccent)
                    Text("CLINICAL COACHING")
                        .font(.miqLabel)
                        .tracking(1.5)
                        .foregroundStyle(Color.miqTextTertiary)
                    Spacer()
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Color.miqTextTertiary)
                }
            }
            .buttonStyle(.plain)

            if isExpanded {
                // Tab switcher
                HStack(spacing: 0) {
                    ForEach(Tab.allCases, id: \.self) { tab in
                        Button {
                            withAnimation { selectedTab = tab }
                        } label: {
                            Text(tab.rawValue.capitalized)
                                .font(.miqBodySmMed)
                                .foregroundStyle(selectedTab == tab
                                                 ? Color.miqTextPrimary
                                                 : Color.miqTextTertiary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(
                                    selectedTab == tab
                                        ? Color.miqSurfaceOverlay
                                        : Color.clear
                                )
                                .clipShape(RoundedRectangle(cornerRadius: MIQSpacing.radiusSm))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: MIQSpacing.radiusSm)
                        .fill(Color.miqSurface)
                )

                // Cue list for the selected tab
                let cueList: [String] = {
                    switch selectedTab {
                    case .medical:     cues.medical
                    case .rehab:       cues.rehab
                    case .performance: cues.performance
                    }
                }()

                if cueList.isEmpty {
                    Text("No cues for this category.")
                        .font(.miqBodySm)
                        .foregroundStyle(Color.miqTextTertiary)
                        .padding(.vertical, MIQSpacing.sm)
                } else {
                    VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                        ForEach(cueList, id: \.self) { cue in
                            HStack(alignment: .top, spacing: MIQSpacing.sm) {
                                Circle()
                                    .fill(Color.miqAccent)
                                    .frame(width: 5, height: 5)
                                    .padding(.top, 7)
                                Text(cue)
                                    .font(.miqBodySm)
                                    .foregroundStyle(Color.miqTextSecondary)
                                    .multilineTextAlignment(.leading)
                            }
                        }
                    }
                }
            }
        }
        .padding(MIQSpacing.cardPadding)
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

// MARK: - Environment value for accent color

private struct MIQAccentColorKey: EnvironmentKey {
    static let defaultValue: Color = Color.miqAccent
}

extension EnvironmentValues {
    /// Live accent color. Inject from the App entry point with the
    /// `MIQThemeManager.accentColor` so user theme swaps apply instantly.
    var miqAccentColor: Color {
        get { self[MIQAccentColorKey.self] }
        set { self[MIQAccentColorKey.self] = newValue }
    }
}

#if canImport(UIKit)
import UIKit
#endif
