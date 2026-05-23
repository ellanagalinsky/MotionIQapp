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
                Text(title.uppercased())
                    .font(.system(size: 15, weight: .bold))
                    .tracking(0.8)
            }
            .frame(maxWidth: .infinity)
            .frame(height: MIQSpacing.buttonHeight)
            .background(backgroundView, in: RoundedRectangle(cornerRadius: DesignSystem.Radius.medium, style: .continuous))
            .foregroundStyle(foregroundColor)
            .overlay {
                if style == .outline {
                    RoundedRectangle(cornerRadius: DesignSystem.Radius.medium, style: .continuous)
                        .stroke(DesignSystem.Colors.accent, lineWidth: 1.5)
                }
            }
        }
        .buttonStyle(ScaleButtonStyle())
        .disabled(isDisabled || isLoading)
        .opacity(isDisabled ? 0.4 : 1.0)
    }

    private var backgroundView: some ShapeStyle {
        switch style {
        case .primary:
            AnyShapeStyle(DesignSystem.Colors.accent)
        case .secondary:
            AnyShapeStyle(DesignSystem.Colors.surface)
        case .outline:
            AnyShapeStyle(Color.clear)
        case .destructive:
            AnyShapeStyle(DesignSystem.Colors.error)
        }
    }

    private var foregroundColor: Color {
        switch style {
        case .primary: .black
        case .secondary: DesignSystem.Colors.textPrimary
        case .outline: DesignSystem.Colors.accent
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
