import Foundation

enum APIError: LocalizedError {
    case invalidURL
    case invalidResponse
    case httpError(statusCode: Int, message: String?)
    case decodingError(Error)
    case networkError(Error)
    case unauthorized
    case serverError(String)
    
    var errorDescription: String? {
        switch self {
        case .invalidURL: "Invalid URL"
        case .invalidResponse: "Invalid server response"
        case .httpError(let code, let msg): "HTTP \(code): \(msg ?? "Unknown error")"
        case .decodingError(let err): "Failed to decode: \(err.localizedDescription)"
        case .networkError(let err): "Network error: \(err.localizedDescription)"
        case .unauthorized: "Session expired. Please log in again."
        case .serverError(let msg): msg
        }
    }
}
