import SwiftUI

/// A two-sided body selector with a 3D rotation gesture.
/// Uses anatomical PNG images for front and back body views.
/// Swipe left/right to spin the body around and reveal
/// the front or back. Tap circular buttons to toggle injuries.
///
/// - Front: Shoulders, Knees, Ankles
/// - Back:  Low Back, Mid Back, Upper Back / Neck, Elbows
///
/// Usage:
///     @State private var injuries: Set<String> = []
///     InjurySelectorView(selectedInjuries: $injuries)
///
struct InjurySelectorView: View {

    // MARK: - Binding

    /// Selected injury keys (e.g. "knee", "shoulder").
    @Binding var selectedInjuries: Set<String>

    // MARK: - Rotation State

    /// Total committed rotation (in degrees) from previous swipes.
    @State private var baseRotation: Double = 0

    /// Live rotation added by the current drag gesture.
    @State private var dragRotation: Double = 0

    // Light blue for unselected circles
    private let lightBlue = Color(red: 0.55, green: 0.78, blue: 1.0)

    // Body drawing area dimensions
    private let bodyWidth: CGFloat = 260
    private let bodyHeight: CGFloat = 440

    /// The current Y-axis rotation angle (degrees).
    private var currentAngle: Double {
        baseRotation + dragRotation
    }

    /// Normalize any angle to 0..<360 range.
    private func normalized(_ angle: Double) -> Double {
        let mod = angle.truncatingRemainder(dividingBy: 360)
        return mod < 0 ? mod + 360 : mod
    }

    /// True when the front side should be visible.
    /// Front is visible when the normalized angle is 0-90 or 270-360.
    private var isFrontVisible: Bool {
        let norm = normalized(currentAngle)
        return norm < 90 || norm > 270
    }

    // MARK: - Body

    var body: some View {
        VStack(spacing: 16) {
            // Instructions
            HStack(spacing: 6) {
                Image(systemName: "hand.draw")
                    .foregroundStyle(.secondary)
                Text("Swipe to rotate  ·  Tap to mark injury")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            // Side indicator
            Text(isFrontVisible ? "FRONT" : "BACK")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.black)
                .tracking(1)
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .background(DesignSystem.Colors.accent)
                .clipShape(Capsule())

            // 3D rotating body
            ZStack {
                if isFrontVisible {
                    frontBodySide
                } else {
                    backBodySide
                }
            }
            .frame(width: bodyWidth, height: bodyHeight)
            // 3D rotation around the Y axis
            .rotation3DEffect(
                .degrees(currentAngle),
                axis: (x: 0, y: 1, z: 0),
                perspective: 0.4
            )
            // Drag gesture to spin the body
            .gesture(
                DragGesture()
                    .onChanged { value in
                        dragRotation = Double(value.translation.width) / 300.0 * 180.0
                    }
                    .onEnded { value in
                        let raw = baseRotation + Double(value.translation.width) / 300.0 * 180.0
                        let norm = normalized(raw)

                        let snapped: Double
                        if norm < 90 || norm > 270 {
                            snapped = raw - normalized(raw) + (norm > 270 ? 360 : 0)
                        } else {
                            snapped = raw - normalized(raw) + 180
                        }

                        withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) {
                            baseRotation = snapped
                            dragRotation = 0
                        }
                    }
            )

            // Summary chips
            if !selectedInjuries.isEmpty {
                selectedInjurySummary
            }
        }
        .padding()
    }

    // MARK: - Front Body Side

    private var frontBodySide: some View {
        ZStack {
            // Anatomical body image
            Image("body_front")
                .resizable()
                .scaledToFit()
                .frame(width: bodyWidth, height: bodyHeight)
                .clipped()

            // Injury buttons
            ForEach(InjuryArea.front) { area in
                InjuryButton(
                    area: area,
                    isSelected: selectedInjuries.contains(area.key),
                    lightBlue: lightBlue
                ) {
                    toggleInjury(area.key)
                }
                .position(area.position)
            }
        }
    }

    // MARK: - Back Body Side

    private var backBodySide: some View {
        ZStack {
            // Anatomical body image
            Image("body_back")
                .resizable()
                .scaledToFit()
                .frame(width: bodyWidth, height: bodyHeight)
                .clipped()

            // Injury buttons
            ForEach(InjuryArea.back) { area in
                InjuryButton(
                    area: area,
                    isSelected: selectedInjuries.contains(area.key),
                    lightBlue: lightBlue
                ) {
                    toggleInjury(area.key)
                }
                .position(area.position)
            }
        }
        // Counter-rotate so buttons/text stay readable on the back side
        .rotation3DEffect(
            .degrees(180),
            axis: (x: 0, y: 1, z: 0)
        )
    }

    // MARK: - Summary Chips

    private var selectedInjurySummary: some View {
        // Deduplicate by key so "shoulder" only shows once
        let allAreas = InjuryArea.front + InjuryArea.back
        var seen: Set<String> = []
        let unique = allAreas.filter { area in
            guard selectedInjuries.contains(area.key), !seen.contains(area.key) else { return false }
            seen.insert(area.key)
            return true
        }

        return FlowLayout(spacing: 6) {
            ForEach(unique) { area in
                HStack(spacing: 4) {
                    Circle()
                        .fill(.red)
                        .frame(width: 6, height: 6)
                    Text(area.label)
                        .font(.caption)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(.red.opacity(0.12))
                .clipShape(Capsule())
                .onTapGesture {
                    toggleInjury(area.key)
                }
            }
        }
    }

    // MARK: - Actions

    private func toggleInjury(_ key: String) {
        withAnimation(.easeInOut(duration: 0.2)) {
            if selectedInjuries.contains(key) {
                selectedInjuries.remove(key)
            } else {
                selectedInjuries.insert(key)
            }
        }
    }
}

// MARK: - Injury Area Model

/// Describes one tappable injury region with its key, label, and
/// position on the body shape (in the 260×440 drawing frame).
struct InjuryArea: Identifiable {
    let id: String        // unique identifier for ForEach
    let key: String       // matches WorkoutEngine.injuryRules keys
    let label: String     // display name
    let position: CGPoint // center of button in the body ZStack

    // ── Front body areas ──
    // Positions aligned to body_front.png anatomy (260×440 frame)
    // Image aspect ~0.73:1 renders at 260×356, centered with ~42pt top offset
    static let front: [InjuryArea] = [
        InjuryArea(id: "shoulder_L",  key: "shoulder",  label: "Shoulders",  position: CGPoint(x: 260 * 0.28,  y: 440 * 0.22)),
        InjuryArea(id: "shoulder_R",  key: "shoulder",  label: "Shoulders",  position: CGPoint(x: 260 * 0.72,  y: 440 * 0.22)),
        InjuryArea(id: "knee_L",      key: "knee",      label: "Knees",      position: CGPoint(x: 260 * 0.38,  y: 440 * 0.72)),
        InjuryArea(id: "knee_R",      key: "knee",      label: "Knees",      position: CGPoint(x: 260 * 0.62,  y: 440 * 0.72)),
        InjuryArea(id: "ankle_L",     key: "ankle",     label: "Ankles",     position: CGPoint(x: 260 * 0.40,  y: 440 * 0.90)),
        InjuryArea(id: "ankle_R",     key: "ankle",     label: "Ankles",     position: CGPoint(x: 260 * 0.60,  y: 440 * 0.90)),
    ]

    // ── Back body areas ──
    // Positions aligned to body_back.png anatomy (260×440 frame)
    // Image aspect ~0.58:1 renders at ~255×440, nearly filling the frame
    static let back: [InjuryArea] = [
        InjuryArea(id: "neck",        key: "neck",       label: "Upper Back / Neck", position: CGPoint(x: 260 * 0.50,  y: 440 * 0.09)),
        InjuryArea(id: "upper_back",  key: "upper_back", label: "Mid Back",          position: CGPoint(x: 260 * 0.50,  y: 440 * 0.24)),
        InjuryArea(id: "lower_back",  key: "lower_back", label: "Low Back",          position: CGPoint(x: 260 * 0.50,  y: 440 * 0.42)),
        InjuryArea(id: "elbow_L",     key: "elbow",      label: "Elbows",            position: CGPoint(x: 260 * 0.15,  y: 440 * 0.40)),
        InjuryArea(id: "elbow_R",     key: "elbow",      label: "Elbows",            position: CGPoint(x: 260 * 0.85,  y: 440 * 0.40)),
    ]
}

// MARK: - Injury Button

/// A circular button overlaid on the body.
/// Light blue when unselected, red when selected.
private struct InjuryButton: View {
    let area: InjuryArea
    let isSelected: Bool
    let lightBlue: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                // Outer glow — small and precise
                Circle()
                    .fill(isSelected ? DesignSystem.Colors.error.opacity(0.25) : DesignSystem.Colors.accent.opacity(0.15))
                    .frame(width: 22, height: 22)

                // Inner pin dot
                Circle()
                    .fill(isSelected ? DesignSystem.Colors.error : DesignSystem.Colors.accent.opacity(0.8))
                    .frame(width: 8, height: 8)

                // Ring when selected
                if isSelected {
                    Circle()
                        .stroke(DesignSystem.Colors.error.opacity(0.6), lineWidth: 1.5)
                        .frame(width: 22, height: 22)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(area.label) injury")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Preview

#Preview("Interactive") {
    @Previewable @State var injuries: Set<String> = []
    InjurySelectorView(selectedInjuries: $injuries)
}

#Preview("With Injuries") {
    @Previewable @State var injuries: Set<String> = ["shoulder", "knee", "lower_back"]
    InjurySelectorView(selectedInjuries: $injuries)
}
