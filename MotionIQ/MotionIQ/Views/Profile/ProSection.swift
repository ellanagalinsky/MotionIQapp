import SwiftUI
import StoreKit

/// The person's plan on the Profile tab: what they are on, and the way to
/// Pro or to managing it.
struct ProSection: View {
    @Environment(AppState.self) private var appState
    @State private var showPaywall = false
    @State private var isManaging = false

    private var isPro: Bool { appState.isPro }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            MIQSectionHeader(title: "Your plan")

            Button {
                if isPro { isManaging = true } else { showPaywall = true }
            } label: {
                HStack(spacing: MIQSpacing.md) {
                    Image(systemName: isPro ? "checkmark.seal.fill" : "sparkles")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Color.miqAccent)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(Color.miqAccentSoft))

                    VStack(alignment: .leading, spacing: 3) {
                        Text(isPro ? "MotionIQ Pro" : "MotionIQ Free")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(DesignSystem.Colors.textPrimary)
                        Text(isPro
                             ? "Active. Tap to manage your subscription."
                             : "See what Pro adds: every program, longer plans and load recommendations.")
                            .font(DesignSystem.Typography.caption)
                            .foregroundStyle(DesignSystem.Colors.textSecondary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 0)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(DesignSystem.Colors.textTertiary)
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                        .fill(DesignSystem.Colors.card)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                        .stroke(isPro ? Color.miqAccent.opacity(0.5) : DesignSystem.Colors.border, lineWidth: isPro ? 1 : 0.5)
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(isPro ? "Opens your subscription" : "Shows what Pro adds and its price")

            #if DEBUG
            debugSwitch
            #endif
        }
        .proPaywall(isPresented: $showPaywall)
        .manageSubscriptionsSheet(isPresented: $isManaging)
    }

    #if DEBUG
    /// Debug builds only: look at the app as Free or as Pro without buying.
    /// It never appears in a TestFlight or App Store build.
    private var debugSwitch: some View {
        HStack(spacing: MIQSpacing.xs) {
            Text("DEBUG")
                .font(.system(size: 9, weight: .heavy))
                .tracking(1)
                .foregroundStyle(DesignSystem.Colors.warning)
            ForEach([("Free", false), ("Pro", true)], id: \.0) { label, value in
                let isOn = appState.pro.override == value
                Button(label) { appState.pro.setDebugOverride(value) }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(isOn ? Color(hex: "06110E") : DesignSystem.Colors.textSecondary)
                    .padding(.horizontal, 12)
                    .frame(height: 28)
                    .background(Capsule().fill(isOn ? DesignSystem.Colors.warning : DesignSystem.Colors.surface))
            }
            if appState.pro.override != nil {
                Button("Use Apple's answer") { appState.pro.setDebugOverride(nil) }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(DesignSystem.Colors.textTertiary)
            }
            Spacer(minLength: 0)
        }
    }
    #endif
}

#Preview {
    ProSection()
        .padding()
        .background(DesignSystem.Colors.background)
        .environment(AppState())
        .preferredColorScheme(.dark)
}
