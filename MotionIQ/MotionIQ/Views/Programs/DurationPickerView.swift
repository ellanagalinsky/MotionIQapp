import SwiftUI

/// Program length. The options are `ProgramLength.allCases`; the ones that
/// are part of Pro carry the Pro mark and open the purchase screen.
struct DurationPickerView: View {
    @Environment(AppState.self) private var appState
    @Binding var selection: ProgramLength?
    @State private var paywall: ProFeature?

    private func lock(_ length: ProgramLength) -> ProFeature? {
        ProLimits.lock(goal: nil, length: length, isPro: appState.isPro)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MIQSpacing.lg) {
                MIQFlowHeader(
                    eyebrow: "Your program",
                    title: "How long do you want it to run?",
                    subtitle: "Longer programs build in more progression. You can always start another one after."
                )

                VStack(spacing: MIQSpacing.xs) {
                    ForEach(ProgramLength.allCases) { length in
                        MIQChoiceCard(
                            title: length.displayName,
                            subtitle: length.description,
                            badge: "\(length.rawValue)",
                            showsProTag: lock(length) != nil,
                            isSelected: selection == length
                        ) {
                            if let feature = lock(length) {
                                paywall = feature
                                return
                            }
                            withAnimation(DesignSystem.Animation.quick) { selection = length }
                        }
                        .accessibilityHint(lock(length) != nil ? "Part of Pro. Opens the purchase screen." : "")
                    }
                }
            }
            .padding(.horizontal, MIQSpacing.lg)
            .padding(.top, MIQSpacing.md)
            .padding(.bottom, MIQSpacing.xl)
        }
        .proPaywall($paywall)
        .onAppear {
            // A length pre-filled from elsewhere must still be one the person can use
            if let length = selection, lock(length) != nil { selection = nil }
        }
    }
}

#Preview {
    DurationPickerView(selection: .constant(.eightWeeks))
        .environment(AppState())
        .background(Color.miqBackground)
        .preferredColorScheme(.dark)
}
