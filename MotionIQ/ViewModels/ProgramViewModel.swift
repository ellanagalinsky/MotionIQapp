import SwiftUI

@Observable
class ProgramViewModel {
    var programs: [Program] = []
    var showingBuilder = false
    
    func loadPrograms() {
        programs = ExerciseRepository.allPrograms()
    }
    
    var activeProgram: Program? {
        programs.first(where: \.isActive)
    }
    
    var pastPrograms: [Program] {
        programs.filter { !$0.isActive }
    }
    
    func activateProgram(_ program: Program) {
        // Deactivate all, then activate selected
        for i in programs.indices {
            programs[i].isActive = false
        }
        if let index = programs.firstIndex(where: { $0.id == program.id }) {
            programs[index].isActive = true
        }
    }
    
    func addProgram(_ program: Program) {
        var newProgram = program
        newProgram.isActive = true
        // Deactivate others
        for i in programs.indices {
            programs[i].isActive = false
        }
        programs.insert(newProgram, at: 0)
    }
}
