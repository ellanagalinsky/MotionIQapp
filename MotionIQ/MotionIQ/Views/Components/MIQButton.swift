import SwiftUI

enum MIQButtonStyle {
    case primary
    case secondary
    case outline
    case destructive
}

struct MIQButton: View {
    let title: String
    var style: MIQButtonStyle = .primary
    var isLoading: Bool = false
    var isDisabled: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: MIQSpacing.xs) {
                if isLoading {
                    ProgressView()
                        .tint(foregroundColor)
                }
                Text(title)
                    .font(.system(size: 17, weight: .bold, design: .rounded))
            }
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(backgroundView, in: Capsule())
            .foregroundStyle(foregroundColor)
            .overlay {
                if style == .outline {
                    Capsule().stroke(Color.miqBorderStrong, lineWidth: 1.5)
                }
            }
        }
        .buttonStyle(ScaleButtonStyle())
        .disabled(isDisabled || isLoading)
        .opacity(isDisabled ? 0.35 : 1.0)
    }

    private var backgroundView: some ShapeStyle {
        switch style {
        case .primary:
            AnyShapeStyle(DesignSystem.Colors.accent)
        case .secondary:
            AnyShapeStyle(Color.miqSurfaceElevated)
        case .outline:
            AnyShapeStyle(Color.clear)
        case .destructive:
            AnyShapeStyle(DesignSystem.Colors.error)
        }
    }

    private var foregroundColor: Color {
        switch style {
        case .primary:     Color(hex: "06110E")
        case .secondary:   .miqTextPrimary
        case .outline:     .miqTextPrimary
        case .destructive: .white
        }
    }
}

#Preview {
    VStack(spacing: 16) {
        MIQButton(title: "Primary Button", style: .primary) {}
        MIQButton(title: "Secondary Button", style: .secondary) {}
        MIQButton(title: "Outline Button", style: .outline) {}
        MIQButton(title: "Destructive", style: .destructive) {}
        MIQButton(title: "Loading...", style: .primary, isLoading: true) {}
        MIQButton(title: "Disabled", style: .primary, isDisabled: true) {}
    }
    .padding()
    .background(DesignSystem.Colors.background)
}
