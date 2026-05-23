import SwiftUI

struct NameStepView: View {
    @Binding var name: String
    @FocusState private var isFocused: Bool
    
    var body: some View {
        VStack(alignment: .leading, spacing: MIQSpacing.lg) {
            VStack(alignment: .leading, spacing: MIQSpacing.xs) {
                Text("What's your name?")
                    .font(MIQTypography.largeTitle)
                
                Text("We'll use this to personalize your experience")
                    .font(MIQTypography.callout)
                    .foregroundStyle(MIQColors.secondaryText)
            }
            
            TextField("Your name", text: $name)
                .font(MIQTypography.title)
                .textFieldStyle(.plain)
                .padding(MIQSpacing.md)
                .background(Color.white.opacity(0.06))
                .clipShape(RoundedRectangle(cornerRadius: MIQSpacing.cornerRadiusMedium))
                .focused($isFocused)
                .textContentType(.givenName)
                .autocorrectionDisabled()
            
            Spacer()
        }
        .padding(MIQSpacing.md)
        .padding(.top, MIQSpacing.xl)
        .onAppear {
            isFocused = true
        }
    }
}

#Preview {
    NameStepView(name: .constant(""))
}
