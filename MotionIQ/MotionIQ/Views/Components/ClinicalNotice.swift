import SwiftUI

/// A short clinical caveat in the app's voice: an icon and one or two
/// sentences, muted so it informs without shouting.
struct ClinicalNotice: View {
    enum Tone { case info, caution }

    let text: String
    var tone: Tone = .info

    var body: some View {
        HStack(alignment: .top, spacing: MIQSpacing.sm) {
            Image(systemName: "stethoscope")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(tone == .caution ? Color.miqDanger : Color.miqAccent)
                .padding(.top, 1)
            Text(text)
                .font(.miqCaption)
                .foregroundStyle(Color.miqTextSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(MIQSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(tone == .caution ? Color.miqDanger.opacity(0.10) : Color.miqSurface)
        )
    }

    /// The wording shared by every screen that gives exercise guidance.
    static let notMedicalAdvice =
        "MotionIQ shapes training around what you tell it. It isn't medical advice. Sharp or worsening pain, numbness, swelling, or an injury nobody has looked at yet? See a clinician first."

    static let exerciseStopRule =
        "Stop if pain goes above 3 out of 10, or if it's worse the next morning. Work only in a pain-free range. This isn't a substitute for a clinician's assessment."
}
