import SwiftUI

/// Program length. The options are `ProgramLength.allCases`, unchanged.
struct DurationPickerView: View {
    @Binding var selection: ProgramLength?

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
                            isSelected: selection == length
                        ) {
                            withAnimation(DesignSystem.Animation.quick) { selection = length }
                        }
                    }
                }
            }
            .padding(.horizontal, MIQSpacing.lg)
            .padding(.top, MIQSpacing.md)
            .padding(.bottom, MIQSpacing.xl)
        }
    }
}

#Preview {
    DurationPickerView(selection: .constant(.eightWeeks))
        .background(Color.miqBackground)
        .preferredColorScheme(.dark)
}
