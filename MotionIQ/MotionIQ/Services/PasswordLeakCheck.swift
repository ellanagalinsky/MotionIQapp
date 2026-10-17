import Foundation
import CryptoKit

/// Checks a password against Have I Been Pwned's Pwned Passwords list
/// with k-anonymity: only the first five characters of the password's
/// SHA-1 hash leave the device, the service answers with every hash
/// suffix in that bucket, and the match happens here. The password
/// itself is never sent anywhere.
///
/// Supabase offers the same check server-side, but only on its Pro
/// plan, so the app does it before sign-up and password reset.
enum PasswordLeakCheck {
    enum Outcome: Equatable {
        case clean
        case leaked(count: Int)
        /// The service couldn't be reached. Callers let the password
        /// through rather than lock someone out because a third party
        /// is down.
        case unavailable
    }

    static func check(_ password: String) async -> Outcome {
        let digest = Insecure.SHA1.hash(data: Data(password.utf8))
        let hex = digest.map { String(format: "%02X", $0) }.joined()
        let prefix = String(hex.prefix(5))
        let suffix = String(hex.dropFirst(5))

        guard let url = URL(string: "https://api.pwnedpasswords.com/range/\(prefix)") else {
            return .unavailable
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        request.setValue("MotionIQ-iOS", forHTTPHeaderField: "User-Agent")   // the API requires one
        request.setValue("true", forHTTPHeaderField: "Add-Padding")          // hides the bucket size

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                  let body = String(data: data, encoding: .utf8) else {
                return .unavailable
            }
            for line in body.split(whereSeparator: \.isNewline) {
                let parts = line.split(separator: ":", maxSplits: 1)
                guard parts.count == 2, parts[0].uppercased() == suffix else { continue }
                let count = Int(parts[1].trimmingCharacters(in: .whitespacesAndNewlines)) ?? 0
                return count > 0 ? .leaked(count: count) : .clean   // count 0 = padding entry
            }
            return .clean
        } catch {
            return .unavailable
        }
    }

    /// A message to show instead of accepting the password, or nil when
    /// the password is fine (or the check couldn't run).
    static func blockingMessage(for password: String) async -> String? {
        guard case .leaked(let count) = await check(password) else { return nil }
        let times = count == 1 ? "once" : "\(count.formatted()) times"
        return "That password has turned up in data breaches \(times). Pick one you haven't used anywhere else."
    }
}
