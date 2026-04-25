import SwiftUI

struct EditProfileSheet: View {
    @Bindable var viewModel: ProfileViewModel
    @Environment(\.dismiss) private var dismiss
    let onSave: () -> Void
    
    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("Name", text: $viewModel.editName)
                }
                
                Section("Experience Level") {
                    Picker("Level", selection: $viewModel.editExperienceLevel) {
                        ForEach(ExperienceLevel.allCases) { level in
                            Text(level.displayName).tag(level)
                        }
                    }
                }
                
                Section("Equipment") {
                    ForEach(Equipment.allCases) { item in
                        let isSelected = viewModel.editEquipment.contains(item)
                        Button {
                            if item == .bodyweight { return }
                            if isSelected {
                                viewModel.editEquipment.remove(item)
                            } else {
                                viewModel.editEquipment.insert(item)
                            }
                        } label: {
                            HStack {
                                Image(systemName: item.icon)
                                    .frame(width: 24)
                                Text(item.displayName)
                                Spacer()
                                if isSelected {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(MIQColors.accent)
                                }
                            }
                            .foregroundStyle(MIQColors.primaryText)
                        }
                        .disabled(item == .bodyweight)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .navigationTitle("Edit Profile")
            #if !os(macOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .background(DesignSystem.Colors.background.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }
}
