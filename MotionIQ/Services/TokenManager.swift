import Foundation

actor TokenManager {
    private let accessTokenKey = "access_token"
    private let refreshTokenKey = "refresh_token"
    
    func getAccessToken() throws -> String? {
        try KeychainService.loadString(key: accessTokenKey)
    }
    
    func getRefreshToken() throws -> String? {
        try KeychainService.loadString(key: refreshTokenKey)
    }
    
    func saveTokens(accessToken: String, refreshToken: String) throws {
        try KeychainService.saveString(key: accessTokenKey, value: accessToken)
        try KeychainService.saveString(key: refreshTokenKey, value: refreshToken)
    }
    
    func clearTokens() {
        KeychainService.delete(key: accessTokenKey)
        KeychainService.delete(key: refreshTokenKey)
    }
}
