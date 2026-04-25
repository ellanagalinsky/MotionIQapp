import SwiftUI

struct ExperienceLevelStepView: View {
    @Binding var selection: ExperienceLevel?
    
    var body: some View {
        VStack(alignment: .leading, spacing: MIQSpacing.lg) {
            VStack(alignment: .leading, spacing: MIQSpacing.xs) {
                Text("Training experience?")
                    .font(MIQTypography.largeTitle)
                
                Text("This helps us set the right difficulty level")
                    .font(MIQTypography.callout)
                    .foregroundStyle(MIQColors.secondaryText)
            }
            
            VStack(spacing: MIQSpacing.sm) {
                ForEach(ExperienceLevel.allCases) { level in
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            selection = level
                        }
                    } label: {
                        HStack(spacing: MIQSpacing.sm) {
                            Image(systemName: level.icon)
                                .font(.title3)
                                .frame(width: 32)
                                .foregroundStyle(selection == level ? MIQColors.accent : MIQColors.secondaryText)
                            
                            VStack(alignment: .leading, spacing: MIQSpacing.xxs) {
                                Text(level.displayName)
                                    .font(MIQTypography.headline)
                                    .foregroundStyle(MIQColors.primaryText)
                                
                                Text(level.description)
                                    .font(MIQTypography.caption)
                                    .foregroundStyle(MIQColors.secondaryText)
                            }
                            
                            Spacer()
                            
                            if selection == level {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(MIQColors.accent)
                                    .font(.title3)
                            }
                        }
                        .padding(MIQSpacing.md)
                        .background(Color.white.opacity(0.05))
                        .clipShape(RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusLarge, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusLarge, style: .continuous)
                                .stroke(selection == level ? MIQColors.accent : Color.white.opacity(0.08), lineWidth: selection == level ? 2 : 1)
                        )
                    }
                }
            }
            
            Spacer()
        }
        .padding(MIQSpacing.md)
        .padding(.top, MIQSpacing.lg)
    }
}

#Preview {
    ExperienceLevelStepView(selection: .constant(.intermediate))
}
