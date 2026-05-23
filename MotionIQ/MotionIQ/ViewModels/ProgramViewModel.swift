import SwiftUI

@Observable
class ProgramViewModel {
    var showingBuilder = false

    /// Reference to shared programs in AppState.
    private weak var appState: AppState?

    var programs: [Program] {
        get { appState?.programs ?? [] }
        set { appState?.programs = newValue }
    }

    func bind(to appState: AppState) {
        self.appState = appState
    }

    var activeProgram: Program? {
        programs.first(where: \.isActive)
    }

    var pastPrograms: [Program] {
        programs.filter { !$0.isActive }
    }

    func activateProgram(_ program: Program) {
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
        for i in programs.indices {
            programs[i].isActive = false
        }
        programs.insert(newProgram, at: 0)
    }
}
