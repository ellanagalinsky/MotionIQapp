import Foundation

enum HTTPMethod: String {
    case get = "GET"
    case post = "POST"
    case put = "PUT"
    case delete = "DELETE"
}

enum APIEndpoint {
    // Auth
    case login(email: String, password: String)
    case register(name: String, email: String, password: String)
    case refreshToken(refreshToken: String)
    
    // User
    case getProfile
    case updateProfile(name: String?, experienceLevel: String?, goals: [String]?, equipment: [String]?)
    
    // Injuries
    case getInjuries
    case createInjury(Injury)
    case updateInjury(Injury)
    case deleteInjury(UUID)
    
    // Exercises
    case getExercisesPublic
    case getExercises
    case getExercise(UUID)
    case searchExercises(query: String)
    
    // Programs
    case getPrograms
    case getProgram(UUID)
    case generateProgram(duration: ProgramLength, goal: Goal)
    case activateProgram(UUID)
    case deleteProgram(UUID)
    
    // Workouts
    case getWorkouts(programId: UUID)
    case getWorkout(UUID)
    case completeWorkout(UUID)
    
    var method: HTTPMethod {
        switch self {
        case .login, .register, .refreshToken, .createInjury, .generateProgram:
            return .post
        case .updateProfile, .updateInjury, .activateProgram, .completeWorkout:
            return .put
        case .deleteInjury, .deleteProgram:
            return .delete
        default:
            return .get
        }
    }
    
    var path: String {
        switch self {
        case .login: "/auth/login"
        case .register: "/auth/register"
        case .refreshToken: "/auth/refresh"
        case .getProfile, .updateProfile: "/users/me"
        case .getInjuries, .createInjury: "/injuries"
        case .updateInjury(let injury): "/injuries/\(injury.id)"
        case .deleteInjury(let id): "/injuries/\(id)"
        case .getExercisesPublic: "/exercises/public"
        case .getExercises: "/exercises"
        case .getExercise(let id): "/exercises/\(id)"
        case .searchExercises: "/exercises/search"
        case .getPrograms, .generateProgram: "/programs"
        case .getProgram(let id): "/programs/\(id)"
        case .activateProgram(let id): "/programs/\(id)/activate"
        case .deleteProgram(let id): "/programs/\(id)"
        case .getWorkouts(let programId): "/programs/\(programId)/workouts"
        case .getWorkout(let id): "/workouts/\(id)"
        case .completeWorkout(let id): "/workouts/\(id)/complete"
        }
    }
    
    var requiresAuth: Bool {
        switch self {
        case .login, .register, .getExercisesPublic: false
        default: true
        }
    }
}
