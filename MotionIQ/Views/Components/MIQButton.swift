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
                    .font(MIQTypography.headline)
            }
            .frame(maxWidth: .infinity)
            .frame(height: MIQSpacing.buttonHeight)
            .background(backgroundView, in: RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusMedium, style: .continuous))
            .foregroundStyle(foregroundColor)
            .overlay {
                if style == .outline {
                    RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusMedium, style: .continuous)
                        .stroke(MIQColors.accent, lineWidth: 1.5)
                }
            }
        }
        .disabled(isDisabled || isLoading)
        .opacity(isDisabled ? 0.5 : 1.0)
    }
    
    private var backgroundView: some ShapeStyle {
        switch style {
        case .primary:
            AnyShapeStyle(LinearGradient(
                colors: [MIQColors.accent, MIQColors.accent.opacity(0.7)],
                startPoint: .leading, endPoint: .trailing
            ))
        case .secondary:
            AnyShapeStyle(Color.white.opacity(0.08))
        case .outline:
            AnyShapeStyle(Color.clear)
        case .destructive:
            AnyShapeStyle(MIQColors.error)
        }
    }
    
    private var foregroundColor: Color {
        switch style {
        case .primary: .white
        case .secondary: MIQColors.primaryText
        case .outline: MIQColors.accent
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
}
