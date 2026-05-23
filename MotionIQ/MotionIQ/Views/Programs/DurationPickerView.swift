import SwiftUI

struct DurationPickerView: View {
    @Binding var selection: ProgramLength?
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignSystem.Spacing.large) {
                VStack(alignment: .leading, spacing: DesignSystem.Spacing.xs) {
                    Text("How long should your program be?")
                        .font(DesignSystem.Typography.title)
                        .foregroundStyle(DesignSystem.Colors.textPrimary)
                    
                    Text("Choose a duration based on your goals and timeline")
                        .font(DesignSystem.Typography.callout)
                        .foregroundStyle(DesignSystem.Colors.textSecondary)
                }
                .padding(.horizontal, DesignSystem.Spacing.medium)
                
                VStack(spacing: DesignSystem.Spacing.small) {
                    ForEach(ProgramLength.allCases) { length in
                        let isSelected = selection == length
                        
                        Button {
                            withAnimation(DesignSystem.Animation.quick) {
                                selection = length
                            }
                        } label: {
                            HStack(spacing: DesignSystem.Spacing.medium) {
                                Text("\(length.rawValue)")
                                    .font(DesignSystem.Typography.metric)
                                    .foregroundStyle(isSelected ? DesignSystem.Colors.textPrimary : DesignSystem.Colors.accent)
                                    .frame(width: 50)
                                
                                VStack(alignment: .leading, spacing: DesignSystem.Spacing.xxs) {
                                    Text(length.displayName)
                                        .font(DesignSystem.Typography.headline)
                                        .foregroundStyle(isSelected ? DesignSystem.Colors.textPrimary : DesignSystem.Colors.textPrimary)
                                    
                                    Text(length.description)
                                        .font(DesignSystem.Typography.caption)
                                        .foregroundStyle(isSelected ? DesignSystem.Colors.textPrimary.opacity(0.8) : DesignSystem.Colors.textSecondary)
                                }
                                
                                Spacer()
                                
                                if isSelected {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(DesignSystem.Colors.textPrimary)
                                }
                            }
                            .padding(DesignSystem.Spacing.medium)
                            .background(isSelected ? DesignSystem.Colors.accent : DesignSystem.Colors.card)
                            .clipShape(RoundedRectangle(cornerRadius: DesignSystem.Radius.large, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: DesignSystem.Radius.large, style: .continuous)
                                    .stroke(isSelected ? Color.clear : DesignSystem.Colors.border, lineWidth: 0.5)
                            )
                        }
                        .buttonStyle(ScaleButtonStyle())
                    }
                }
                .padding(.horizontal, DesignSystem.Spacing.medium)
            }
            .padding(.vertical, DesignSystem.Spacing.large)
        }
    }
}
