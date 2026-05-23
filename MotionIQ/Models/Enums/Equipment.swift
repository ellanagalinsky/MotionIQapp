import Foundation

enum Equipment: String, Codable, CaseIterable, Identifiable, Hashable {
    case bodyweight
    case barbell
    case dumbbell
    case kettlebell
    case cable
    case machine
    case resistanceBands = "resistance_bands"
    case pullUpBar = "pull_up_bar"
    case bench
    case rack
    case foam_roller = "foam_roller"
    case medicineBall = "medicine_ball"
    case stabilityBall = "stability_ball"
    case trx
    
    var id: String { rawValue }
    
    var displayName: String {
        switch self {
        case .bodyweight: "Bodyweight"
        case .barbell: "Barbell"
        case .dumbbell: "Dumbbells"
        case .kettlebell: "Kettlebell"
        case .cable: "Cable Machine"
        case .machine: "Machines"
        case .resistanceBands: "Resistance Bands"
        case .pullUpBar: "Pull-Up Bar"
        case .bench: "Bench"
        case .rack: "Squat Rack"
        case .foam_roller: "Foam Roller"
        case .medicineBall: "Medicine Ball"
        case .stabilityBall: "Stability Ball"
        case .trx: "TRX / Suspension"
        }
    }
    
    var icon: String {
        switch self {
        case .bodyweight: "figure.stand"
        case .barbell: "dumbbell"
        case .dumbbell: "dumbbell.fill"
        case .kettlebell: "dumbbell"
        case .cable: "lines.measurement.vertical"
        case .machine: "gearshape"
        case .resistanceBands: "circle.dotted"
        case .pullUpBar: "rectangle.topthird.inset.filled"
        case .bench: "rectangle.split.1x2"
        case .rack: "square.split.2x1"
        case .foam_roller: "cylinder"
        case .medicineBall: "circle.fill"
        case .stabilityBall: "circle"
        case .trx: "line.diagonal"
        }
    }
}
