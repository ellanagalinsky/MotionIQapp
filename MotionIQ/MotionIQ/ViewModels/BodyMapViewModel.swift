import SwiftUI

@Observable
class BodyMapViewModel {
    var showFront = true
    var selectedPart: BodyPart?
    var injuries: [Injury] = []
    var showingInjuryDetail = false
    
    /// All exercises — injected from AppState (Supabase-backed).
    var allExercises: [Exercise] = []
    
    /// Catalog of all known injuries loaded from injury profiles.
    let allInjuries: [Injury] = InjuryDataLoader.load()
    
    var injuredPartsMap: [BodyPart: Severity] {
        var map: [BodyPart: Severity] = [:]
        for injury in injuries where injury.isActive {
            map[injury.bodyPart] = injury.severity
        }
        return map
    }
    
    /// The currently selected body region with full context (exercises, injuries, restrictions).
    var selectedRegion: BodyRegion? {
        guard let part = selectedPart else { return nil }
        return BodyRegion.build(
            for: part,
            allExercises: allExercises,
            activeInjuries: injuries
        )
    }
    
    func selectPart(_ part: BodyPart) {
        if selectedPart == part {
            selectedPart = nil
        } else {
            selectedPart = part
        }
    }
    
    func openInjuryDetail() {
        guard selectedPart != nil else { return }
        showingInjuryDetail = true
    }
    
    func injuryFor(_ part: BodyPart) -> Injury? {
        injuries.first { $0.bodyPart == part && $0.isActive }
    }
    
    /// Callback to sync injuries back to AppState. Set by the view.
    var onInjuriesChanged: (([Injury]) -> Void)?

    func saveInjury(_ injury: Injury) {
        // Remove existing injury for this body part if any
        injuries.removeAll { $0.bodyPart == injury.bodyPart }
        injuries.append(injury)
        showingInjuryDetail = false
        onInjuriesChanged?(injuries)
    }

    func removeInjury(for part: BodyPart) {
        injuries.removeAll { $0.bodyPart == part }
        showingInjuryDetail = false
        onInjuriesChanged?(injuries)
    }
    
    func loadUserInjuries(from user: User?) {
        guard let user else { return }
        injuries = user.injuries
    }
}
