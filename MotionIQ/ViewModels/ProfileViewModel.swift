import SwiftUI

@Observable
class ProfileViewModel {
    var isEditingProfile = false
    
    // Edit state
    var editName: String = ""
    var editExperienceLevel: ExperienceLevel = .beginner
    var editEquipment: Set<Equipment> = []
    
    func beginEditing(user: User) {
        editName = user.name
        editExperienceLevel = user.experienceLevel
        editEquipment = Set(user.equipment)
        isEditingProfile = true
    }
    
    /// Builds an updated user from the current edit state.
    /// The View is responsible for writing this back to AppState.
    func buildUpdatedUser(from user: User) -> User {
        var updated = user
        updated.name = editName
        updated.experienceLevel = editExperienceLevel
        updated.equipment = Array(editEquipment)
        updated.updatedAt = Date()
        return updated
    }
    
    func finishEditing() {
        isEditingProfile = false
    }
}
