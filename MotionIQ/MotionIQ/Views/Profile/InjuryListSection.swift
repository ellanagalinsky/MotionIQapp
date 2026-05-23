import SwiftUI

struct InjuryListSection: View {
    let injuries: [Injury]
    var onEdit: ((Injury) -> Void)? = nil
    var onRemove: ((Injury) -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            MIQSectionHeader(title: "Injuries & Limitations")

            if injuries.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.shield")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(DesignSystem.Colors.success)
                    Text("No reported injuries")
                        .font(DesignSystem.Typography.callout)
                        .foregroundStyle(DesignSystem.Colors.textSecondary)
                    Spacer()
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                        .fill(DesignSystem.Colors.card)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                        .stroke(DesignSystem.Colors.border, lineWidth: 0.5)
                )
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(injuries.enumerated()), id: \.element.id) { index, injury in
                        HStack(spacing: 12) {
                            Circle()
                                .fill(injury.severity.color)
                                .frame(width: 8, height: 8)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(injury.name.isEmpty ? injury.bodyPart.displayName : injury.name)
                                    .font(DesignSystem.Typography.headline)
                                    .foregroundStyle(DesignSystem.Colors.textPrimary)

                                Text(injury.severity.displayName)
                                    .font(DesignSystem.Typography.caption)
                                    .foregroundStyle(DesignSystem.Colors.textSecondary)

                                if let notes = injury.notes {
                                    Text(notes)
                                        .font(DesignSystem.Typography.caption2)
                                        .foregroundStyle(DesignSystem.Colors.textTertiary)
                                }
                            }

                            Spacer()

                            if onEdit != nil {
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(DesignSystem.Colors.textTertiary)
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .contentShape(Rectangle())
                        .onTapGesture {
                            onEdit?(injury)
                        }

                        if index < injuries.count - 1 {
                            Divider()
                                .overlay(DesignSystem.Colors.separator)
                        }
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                        .fill(DesignSystem.Colors.card)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: DesignSystem.Radius.card, style: .continuous)
                        .stroke(DesignSystem.Colors.border, lineWidth: 0.5)
                )
            }
        }
    }
}
