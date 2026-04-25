import SwiftUI

struct DurationPickerView: View {
    @Binding var selection: ProgramLength?
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MIQSpacing.lg) {
                VStack(alignment: .leading, spacing: MIQSpacing.xs) {
                    Text("How long should your program be?")
                        .font(MIQTypography.title)
                    
                    Text("Choose a duration based on your goals and timeline")
                        .font(MIQTypography.callout)
                        .foregroundStyle(MIQColors.secondaryText)
                }
                .padding(.horizontal, MIQSpacing.md)
                
                VStack(spacing: MIQSpacing.sm) {
                    ForEach(ProgramLength.allCases) { length in
                        let isSelected = selection == length
                        
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                selection = length
                            }
                        } label: {
                            HStack(spacing: MIQSpacing.md) {
                                Text("\(length.rawValue)")
                                    .font(MIQTypography.metric)
                                    .foregroundStyle(isSelected ? .white : MIQColors.accent)
                                    .frame(width: 50)
                                
                                VStack(alignment: .leading, spacing: MIQSpacing.xxs) {
                                    Text(length.displayName)
                                        .font(MIQTypography.headline)
                                        .foregroundStyle(isSelected ? .white : MIQColors.primaryText)
                                    
                                    Text(length.description)
                                        .font(MIQTypography.caption)
                                        .foregroundStyle(isSelected ? .white.opacity(0.8) : MIQColors.secondaryText)
                                }
                                
                                Spacer()
                                
                                if isSelected {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(.white)
                                }
                            }
                            .padding(MIQSpacing.md)
                            .background(isSelected ? MIQColors.accent : Color.white.opacity(0.05))
                            .clipShape(RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusLarge, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusLarge, style: .continuous)
                                    .stroke(isSelected ? Color.clear : Color.white.opacity(0.08), lineWidth: 1)
                            )
                        }
                    }
                }
                .padding(.horizontal, MIQSpacing.md)
            }
            .padding(.vertical, MIQSpacing.lg)
        }
    }
}
