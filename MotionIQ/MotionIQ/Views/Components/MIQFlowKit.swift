import SwiftUI

// The building blocks of every "one question per screen" flow: onboarding,
// the program builder and the daily check-in. Bold type, one accent, big
// targets, no hairline borders.

// MARK: - Header

struct MIQFlowHeader: View {
    var eyebrow: String? = nil
    let title: String
    var subtitle: String? = nil
    /// Smaller title for screens that need the room below it (the body map).
    var compact = false

    var body: some View {
        VStack(alignment: .leading, spacing: MIQSpacing.sm) {
            if let eyebrow {
                Text(eyebrow.uppercased())
                    .font(.miqEyebrow)
                    .tracking(1.6)
                    .foregroundStyle(Color.miqAccent)
            }
            Text(title)
                .font(compact ? .miqTitle : .miqHero)
                .foregroundStyle(Color.miqTextPrimary)
                .fixedSize(horizontal: false, vertical: true)
            if let subtitle {
                Text(subtitle)
                    .font(.miqBody)
                    .foregroundStyle(Color.miqTextSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Buttons

enum MIQPillStyle { case primary, ghost, outline }

struct MIQPillButton: View {
    let title: String
    var style: MIQPillStyle = .primary
    var isLoading = false
    var isDisabled = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Text(title)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                    .opacity(isLoading ? 0 : 1)
                if isLoading {
                    ProgressView().tint(foreground)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .foregroundStyle(foreground)
            .background(background, in: Capsule())
            .overlay {
                if style == .outline {
                    Capsule().stroke(Color.miqBorderStrong, lineWidth: 1.5)
                }
            }
        }
        .buttonStyle(ScaleButtonStyle())
        .disabled(isDisabled || isLoading)
        .opacity(isDisabled ? 0.35 : 1)
    }

    private var background: Color {
        switch style {
        case .primary: .miqAccent
        case .ghost:   .miqSurfaceElevated
        case .outline: .clear
        }
    }

    private var foreground: Color {
        switch style {
        case .primary: Color(hex: "06110E")
        case .ghost, .outline: .miqTextPrimary
        }
    }
}

// MARK: - Choice card (single or multi select)

struct MIQChoiceCard: View {
    var icon: String? = nil
    let title: String
    var subtitle: String? = nil
    var badge: String? = nil
    /// Marks a choice the free app does not include.
    var showsProTag = false
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: MIQSpacing.md) {
                if let badge {
                    Text(badge)
                        .font(.system(size: 26, weight: .heavy, design: .rounded))
                        .foregroundStyle(isSelected ? Color.miqAccent : Color.miqTextPrimary)
                        .frame(width: 52)
                } else if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundStyle(isSelected ? Color.miqAccent : Color.miqTextSecondary)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(isSelected ? Color.miqAccentSoft : Color.miqSurfaceOverlay))
                }
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(title)
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.miqTextPrimary)
                        if showsProTag { ProTag() }
                    }
                    if let subtitle {
                        Text(subtitle)
                            .font(.miqBodySm)
                            .foregroundStyle(Color.miqTextSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                // A Pro choice opens the purchase screen; it is not picked here
                Image(systemName: showsProTag ? "lock.fill" : (isSelected ? "checkmark.circle.fill" : "circle"))
                    .font(.system(size: showsProTag ? 16 : 22, weight: .semibold))
                    .foregroundStyle(isSelected ? Color.miqAccent : Color.miqTextTertiary.opacity(0.6))
                    .frame(width: 26)
            }
            .padding(MIQSpacing.md)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(isSelected ? Color.miqAccentSoft : Color.miqSurfaceElevated)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(isSelected ? Color.miqAccent : Color.clear, lineWidth: 1.5)
            )
        }
        .buttonStyle(ScaleButtonStyle(pressScale: 0.985))
        .animation(DesignSystem.Animation.quick, value: isSelected)
    }
}

// MARK: - Toggle chip

struct MIQToggleChip: View {
    let title: String
    let isSelected: Bool
    var tint: Color = .miqAccent
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(isSelected ? Color(hex: "06110E") : Color.miqTextPrimary)
                .padding(.horizontal, 16)
                .frame(height: 42)
                .background(Capsule().fill(isSelected ? tint : Color.miqSurfaceOverlay))
        }
        .buttonStyle(ScaleButtonStyle(pressScale: 0.95))
        .animation(DesignSystem.Animation.quick, value: isSelected)
    }
}

/// Wraps chips onto as many lines as they need.
struct MIQChipFlow<Content: View>: View {
    var spacing: CGFloat = 8
    @ViewBuilder let content: () -> Content

    var body: some View {
        if #available(iOS 16.0, *) {
            FlowLayoutView(spacing: spacing) { content() }
        } else {
            VStack(alignment: .leading, spacing: spacing) { content() }
        }
    }
}

private struct FlowLayoutView: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: width == .infinity ? x : width, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

// MARK: - Text field

struct MIQField: View {
    let label: String
    @Binding var text: String
    var placeholder = ""
    var isSecure = false
    var keyboard: UIKeyboardType = .default
    var contentType: UITextContentType? = nil
    var autocapitalization: TextInputAutocapitalization = .never

    var body: some View {
        VStack(alignment: .leading, spacing: MIQSpacing.xs) {
            Text(label.uppercased())
                .font(.miqEyebrow)
                .tracking(1.2)
                .foregroundStyle(Color.miqTextTertiary)
            Group {
                if isSecure {
                    SecureField(placeholder, text: $text)
                } else {
                    TextField(placeholder, text: $text)
                        .keyboardType(keyboard)
                }
            }
            .textContentType(contentType)
            .textInputAutocapitalization(autocapitalization)
            .autocorrectionDisabled()
            .font(.system(size: 17, weight: .medium))
            .foregroundStyle(Color.miqTextPrimary)
            .padding(.horizontal, MIQSpacing.md)
            .frame(height: 56)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.miqSurfaceElevated)
            )
        }
    }
}

// MARK: - Segmented pill

struct MIQSegmented: View {
    let options: [String]
    @Binding var selection: Int

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options.indices, id: \.self) { i in
                Button {
                    withAnimation(DesignSystem.Animation.quick) { selection = i }
                } label: {
                    Text(options[i])
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(selection == i ? Color.miqTextPrimary : Color.miqTextSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(Capsule().fill(selection == i ? Color.miqSurfaceOverlay : Color.clear))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Capsule().fill(Color.miqSurfaceElevated))
    }
}

// MARK: - 0–10 scale

struct MIQScaleRow: View {
    @Binding var value: Int?
    var low = "No pain"
    var high = "Worst"

    var body: some View {
        VStack(alignment: .leading, spacing: MIQSpacing.xs) {
            HStack(spacing: 5) {
                ForEach(0...10, id: \.self) { n in
                    let selected = value == n
                    Button {
                        withAnimation(DesignSystem.Animation.quick) { value = n }
                    } label: {
                        Text("\(n)")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundStyle(selected ? Color(hex: "06110E") : Color.miqTextPrimary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 40)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(selected ? scaleColor(n) : Color.miqSurfaceOverlay)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            HStack {
                Text(low)
                Spacer()
                Text(high)
            }
            .font(.miqCaption)
            .foregroundStyle(Color.miqTextTertiary)
        }
    }

    private func scaleColor(_ n: Int) -> Color {
        switch n {
        case 0...3: .miqSafe
        case 4...6: .miqCaution
        default:    .miqDanger
        }
    }
}

// MARK: - Progress bar

struct MIQStepBar: View {
    let progress: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.miqSurfaceOverlay)
                Capsule()
                    .fill(Color.miqAccent)
                    .frame(width: max(12, geo.size.width * progress))
            }
        }
        .frame(height: 4)
        .animation(DesignSystem.Animation.smooth, value: progress)
    }
}

// MARK: - Round icon button

struct MIQRoundButton: View {
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Color.miqTextPrimary)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Color.miqSurfaceElevated))
        }
        .buttonStyle(ScaleButtonStyle())
    }
}

#Preview {
    ScrollView {
        VStack(alignment: .leading, spacing: 24) {
            MIQFlowHeader(eyebrow: "Your body", title: "Where does it hurt?", subtitle: "Tap a spot. Add as many as you need.")
            MIQChoiceCard(icon: "bolt.fill", title: "Strength", subtitle: "Heavier loads, lower reps", isSelected: true) {}
            MIQChoiceCard(title: "8 weeks", subtitle: "Standard mesocycle", badge: "8", isSelected: false) {}
            MIQChipFlow {
                MIQToggleChip(title: "Stiffness", isSelected: true) {}
                MIQToggleChip(title: "Swelling", isSelected: false) {}
                MIQToggleChip(title: "Numbness or tingling", isSelected: false) {}
            }
            MIQScaleRow(value: .constant(4))
            MIQPillButton(title: "Continue") {}
            MIQPillButton(title: "I have an account", style: .ghost) {}
        }
        .padding(24)
    }
    .background(Color.miqBackground)
    .preferredColorScheme(.dark)
}
