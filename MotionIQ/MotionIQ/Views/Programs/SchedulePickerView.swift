import SwiftUI

/// Sessions per week and session length. The week template and the
/// weekly volume per muscle follow from these.
struct SchedulePickerView: View {
    @Binding var daysPerWeek: Int
    @Binding var sessionMinutes: Int
    let goal: Goal?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MIQSpacing.lg) {
                MIQFlowHeader(
                    eyebrow: "Your week",
                    title: "How often can you train?",
                    subtitle: "Pick what you'll actually do. The program is built to fit it, and every muscle still gets its weekly work."
                )

                VStack(spacing: MIQSpacing.xs) {
                    ForEach(TrainingSchedule.dayOptions, id: \.self) { days in
                        MIQChoiceCard(
                            title: "\(days) days a week",
                            subtitle: ProgramTemplates.weekSummary(goal: goal, days: days),
                            badge: "\(days)",
                            isSelected: daysPerWeek == days
                        ) {
                            withAnimation(DesignSystem.Animation.quick) { daysPerWeek = days }
                        }
                    }
                }

                VStack(alignment: .leading, spacing: MIQSpacing.sm) {
                    Text("Session length")
                        .font(.miqEyebrow)
                        .foregroundStyle(Color.miqTextSecondary)
                    MIQChipFlow {
                        ForEach(TrainingSchedule.minuteOptions, id: \.self) { minutes in
                            MIQToggleChip(title: "\(minutes) min", isSelected: sessionMinutes == minutes) {
                                withAnimation(DesignSystem.Animation.quick) { sessionMinutes = minutes }
                            }
                        }
                    }
                    Text("Including warm-up and rest between sets.")
                        .font(.miqCaption)
                        .foregroundStyle(Color.miqTextTertiary)
                }
            }
            .padding(.horizontal, MIQSpacing.lg)
            .padding(.top, MIQSpacing.md)
            .padding(.bottom, MIQSpacing.xl)
        }
    }
}

#Preview {
    SchedulePickerView(daysPerWeek: .constant(4), sessionMinutes: .constant(60), goal: .strength)
        .background(Color.miqBackground)
        .preferredColorScheme(.dark)
}
