import SwiftUI

/// Asked when a workout ends: did anything flare up? Collects which
/// exercises, how much they hurt and which injury, then hands the answers
/// back so the programme can steer around them for two weeks.
struct FlareCheckSheet: View {
    let exercises: [Exercise]
    let injuries: [Injury]
    let onFinish: ([FlareReport]) -> Void

    @State private var selected: Set<UUID> = []
    @State private var pain: [UUID: Int] = [:]
    @State private var injuryChoice: UUID?
    @State private var note = ""

    init(exercises: [Exercise], injuries: [Injury], onFinish: @escaping ([FlareReport]) -> Void) {
        self.exercises = exercises
        self.injuries = injuries
        self.onFinish = onFinish
        // One injury needs no question
        _injuryChoice = State(initialValue: injuries.count == 1 ? injuries[0].id : nil)
    }

    private var subtitle: String {
        if injuries.isEmpty {
            return "Tap any exercise that caused pain. It sits out for two weeks, along with strength work on the same muscles. Rehab exercises keep going."
        }
        let names = injuries.map(\.spokenName).joined(separator: " or ")
        return "Tap any exercise that set off your \(names). It sits out for two weeks, along with strength work on the same muscles and anything contraindicated. Rehab exercises keep going."
    }

    private var reports: [FlareReport] {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        return exercises
            .filter { selected.contains($0.id) }
            .map { FlareReport(exerciseId: $0.id, painLevel: pain[$0.id] ?? 5, injuryId: injuryChoice,
                               note: trimmed.isEmpty ? nil : trimmed) }
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: MIQSpacing.xl) {
                    MIQFlowHeader(eyebrow: "Before you go", title: "Did anything flare up?", subtitle: subtitle)
                        .padding(.top, MIQSpacing.lg)

                    VStack(spacing: MIQSpacing.sm) {
                        ForEach(exercises) { exercise in
                            let isOn = selected.contains(exercise.id)
                            MIQChoiceCard(
                                icon: isOn ? "flame.fill" : "flame",
                                title: exercise.name,
                                subtitle: musclesLabel(exercise),
                                isSelected: isOn
                            ) { toggle(exercise) }

                            if isOn {
                                VStack(alignment: .leading, spacing: MIQSpacing.xs) {
                                    Text("Pain during it".uppercased())
                                        .font(.miqEyebrow).tracking(1.2)
                                        .foregroundStyle(Color.miqTextTertiary)
                                    MIQScaleRow(value: Binding(
                                        get: { pain[exercise.id] ?? 5 },
                                        set: { if let value = $0 { pain[exercise.id] = value } }
                                    ))
                                }
                                .padding(.horizontal, MIQSpacing.sm)
                                .padding(.bottom, MIQSpacing.xs)
                                .transition(.opacity)
                            }
                        }
                    }

                    if !selected.isEmpty && injuries.count > 1 {
                        VStack(alignment: .leading, spacing: MIQSpacing.xs) {
                            Text("Which injury?".uppercased())
                                .font(.miqEyebrow).tracking(1.2)
                                .foregroundStyle(Color.miqTextTertiary)
                            VStack(alignment: .leading, spacing: MIQSpacing.xs) {
                                ForEach(injuries) { injury in
                                    MIQToggleChip(title: injury.spokenName,
                                                  isSelected: injuryChoice == injury.id,
                                                  tint: .miqDanger) { injuryChoice = injury.id }
                                }
                                MIQToggleChip(title: "Not sure", isSelected: injuryChoice == nil, tint: .miqAccent) {
                                    injuryChoice = nil
                                }
                            }
                        }
                    }

                    if !selected.isEmpty {
                        MIQField(label: "What happened (optional)", text: $note,
                                 placeholder: "Sharp pain on the last set…", autocapitalization: .sentences)
                    }
                }
                .padding(.horizontal, MIQSpacing.lg)
                .padding(.bottom, MIQSpacing.xl)
            }

            VStack(spacing: MIQSpacing.sm) {
                if selected.isEmpty {
                    MIQPillButton(title: "No flare-ups, finish") { onFinish([]) }
                } else {
                    MIQPillButton(title: "Save and finish") { onFinish(reports) }
                    MIQPillButton(title: "Actually, all good", style: .ghost) { onFinish([]) }
                }
            }
            .padding(.horizontal, MIQSpacing.lg)
            .padding(.top, MIQSpacing.sm)
            .padding(.bottom, MIQSpacing.md)
            .background(Color.miqBackground)
        }
        .background(Color.miqBackground.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .animation(DesignSystem.Animation.quick, value: selected)
        .interactiveDismissDisabled()
    }

    private func musclesLabel(_ exercise: Exercise) -> String? {
        let primary = exercise.primaryMuscles.map { $0.replacingOccurrences(of: "_", with: " ") }
        return primary.isEmpty ? nil : primary.joined(separator: ", ")
    }

    private func toggle(_ exercise: Exercise) {
        if selected.contains(exercise.id) {
            selected.remove(exercise.id)
        } else {
            selected.insert(exercise.id)
            if pain[exercise.id] == nil { pain[exercise.id] = 5 }
        }
    }
}

#Preview {
    FlareCheckSheet(
        exercises: [
            Exercise(name: "Goblet Squat", primaryMuscles: ["quadriceps", "glutes"]),
            Exercise(name: "Lat Pulldown", primaryMuscles: ["lats"]),
        ],
        injuries: [Injury(name: "Patellar tendinitis", bodyPart: .kneeLeft, side: .left, severity: .mild)]
    ) { _ in }
}
