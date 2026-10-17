import SwiftUI

/// "Your knee flared up on Goblet Squat": what is being rested and until when,
/// with a way to end the rest early.
struct FlareBanner: View {
    let flares: [FlareUp]
    let onClear: (UUID) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: MIQSpacing.md) {
            ForEach(flares) { flare in
                HStack(alignment: .top, spacing: MIQSpacing.sm) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Color.miqDanger)
                        .padding(.top, 2)

                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(flare.injuryName) flared up on \(flare.exerciseName)")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.miqTextPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(detail(for: flare))
                            .font(.miqCaption)
                            .foregroundStyle(Color.miqTextSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 0)

                    Button {
                        onClear(flare.id)
                    } label: {
                        Text("End early")
                            .font(.miqBodySmMed)
                            .foregroundStyle(Color.miqAccent)
                    }
                    .buttonStyle(ScaleButtonStyle())
                }
            }
        }
        .padding(MIQSpacing.md)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.miqDanger.opacity(0.10))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.miqDanger.opacity(0.35), lineWidth: 1)
        )
    }

    private func detail(for flare: FlareUp) -> String {
        let what = flare.primaryMusclesLabel.isEmpty
            ? "that exercise"
            : "\(flare.primaryMusclesLabel) strength work"
        let until = flare.restUntil.formatted(.dateTime.month(.abbreviated).day())
        return "Resting \(what) and anything contraindicated until \(until) · rehab continues · \(flare.daysRemaining) days left"
    }
}
