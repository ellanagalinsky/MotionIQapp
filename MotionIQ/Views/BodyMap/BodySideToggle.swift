import SwiftUI

struct BodySideToggle: View {
    @Binding var showFront: Bool
    
    var body: some View {
        HStack(spacing: 0) {
            toggleButton(title: "Front", isSelected: showFront) {
                withAnimation(.easeInOut(duration: 0.3)) {
                    showFront = true
                }
            }
            
            toggleButton(title: "Back", isSelected: !showFront) {
                withAnimation(.easeInOut(duration: 0.3)) {
                    showFront = false
                }
            }
        }
        .background(Color.white.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusMedium))
    }
    
    private func toggleButton(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(MIQTypography.headline)
                .foregroundStyle(isSelected ? .white : MIQColors.secondaryText)
                .frame(maxWidth: .infinity)
                .padding(.vertical, MIQSpacing.xs)
                .background(isSelected ? MIQColors.accent : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusMedium))
        }
    }
}

#Preview {
    BodySideToggle(showFront: .constant(true))
        .padding()
}
