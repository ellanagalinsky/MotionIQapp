import SwiftUI

struct InjuryListSection: View {
    let injuries: [Injury]
    
    var body: some View {
        VStack(alignment: .leading, spacing: MIQSpacing.sm) {
            MIQSectionHeader(title: "Injuries & Limitations")
            
            if injuries.isEmpty {
                MIQCard {
                    HStack {
                        Image(systemName: "checkmark.shield")
                            .foregroundStyle(MIQColors.success)
                        Text("No reported injuries")
                            .font(MIQTypography.callout)
                            .foregroundStyle(MIQColors.secondaryText)
                        Spacer()
                    }
                }
            } else {
                ForEach(injuries) { injury in
                    MIQCard {
                        HStack(spacing: MIQSpacing.sm) {
                            Circle()
                                .fill(injury.severity.color)
                                .frame(width: 10, height: 10)
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text(injury.bodyPart.displayName)
                                    .font(MIQTypography.headline)
                                
                                HStack {
                                    Image(systemName: injury.severity.icon)
                                        .font(.caption2)
                                    Text(injury.severity.displayName)
                                        .font(MIQTypography.caption)
                                }
                                .foregroundStyle(MIQColors.secondaryText)
                                
                                if let notes = injury.notes {
                                    Text(notes)
                                        .font(MIQTypography.caption)
                                        .foregroundStyle(MIQColors.tertiaryText)
                                }
                            }
                            
                            Spacer()
                        }
                    }
                }
            }
        }
    }
}
