import SwiftUI

struct MIQSectionHeader: View {
    let title: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil
    
    var body: some View {
        HStack {
            Text(title)
                .font(MIQTypography.title)
                .foregroundStyle(MIQColors.primaryText)
            
            Spacer()
            
            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(MIQTypography.subheadline)
                        .foregroundStyle(MIQColors.accent)
                }
            }
        }
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 20) {
        MIQSectionHeader(title: "Today's Workout")
        MIQSectionHeader(title: "Programs", actionTitle: "See All") {}
    }
    .padding()
}
