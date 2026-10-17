//
//  AuthService.swift
//  MotionIQ
//
//  Created by Ellana Galinsky on 5/26/26.
//

import Foundation
import Supabase

/// The signed-in person as the app needs to know them. `id` is the Supabase
/// auth id, which is also the `user_id` every saved program and injury row
/// belongs to, so a person gets their data back on any device they sign in on.
struct AuthenticatedUser: Equatable, Identifiable {
    let id: UUID
    let email: String
    let name: String
}

enum AuthError: LocalizedError {
    /// The account exists but Supabase wants the address confirmed first.
    case emailNotConfirmed
    case message(String)

    var errorDescription: String? {
        switch self {
        case .emailNotConfirmed:
            "Check your email for a confirmation link, then log in."
        case .message(let text):
            text
        }
    }
}

class AuthService {

    static let shared = AuthService()

    /// Where Supabase sends people after they tap an email link. The
    /// `motioniq` scheme is registered in Info.plist, so the link opens the
    /// app, which finishes the sign-in from the URL (see `session(fromLink:)`).
    /// Supabase only honours it when it is listed under
    /// Authentication → URL Configuration → Redirect URLs.
    static let callbackURL = URL(string: "motioniq://auth/callback")!

    /// Password-reset links come back on their own path, so the app knows to
    /// ask for a new password rather than just signing the person in. Also
    /// needs listing under Redirect URLs.
    static let passwordResetURL = URL(string: "motioniq://auth/reset-password")!

    let client = SupabaseClient(
        supabaseURL: URL(
            string: "https://lesgyzngwjihqtpzlvla.supabase.co"
        )!,
        supabaseKey:
            "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imxlc2d5em5nd2ppaHF0cHpsdmxhIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzY2NTgzMzYsImV4cCI6MjA5MjIzNDMzNn0.Hw14g3DSIn_R97A5QJWeTXVduMuFiWjzS74pVfxgL2M"
    )

    /// Creates the account. The name travels in the auth user's metadata, so
    /// no separate profile table is needed. Throws `emailNotConfirmed` when the
    /// project requires email confirmation before the first session.
    func signUp(name: String, email: String, password: String) async throws -> AuthenticatedUser {
        do {
            let response = try await client.auth.signUp(
                email: email,
                password: password,
                data: ["name": .string(name)],
                redirectTo: Self.callbackURL
            )
            guard response.session != nil else { throw AuthError.emailNotConfirmed }
            return AuthenticatedUser(id: response.user.id, email: response.user.email ?? email, name: name)
        } catch let error as AuthError {
            throw error
        } catch {
            throw AuthError.message(Self.friendly(error))
        }
    }

    func signIn(email: String, password: String) async throws -> AuthenticatedUser {
        do {
            let session = try await client.auth.signIn(email: email, password: password)
            return Self.user(from: session)
        } catch {
            if error.localizedDescription.lowercased().contains("not confirmed") {
                throw AuthError.emailNotConfirmed
            }
            throw AuthError.message(Self.friendly(error))
        }
    }

    /// Sends the confirmation email again. Supabase answers the same whether
    /// or not the address exists, so this can't be used to look for accounts.
    func resendConfirmation(email: String) async throws {
        do {
            try await client.auth.resend(email: email, type: .signup, emailRedirectTo: Self.callbackURL)
        } catch {
            throw AuthError.message(Self.friendly(error))
        }
    }

    /// Finishes a sign-in that started from an email link opened on this
    /// device. Supabase has already confirmed the address by the time the app
    /// opens; the URL carries a one-time code the SDK swaps for a session.
    /// Password-reset links fail the same ways, but the advice differs.
    func session(fromLink url: URL, forPasswordReset: Bool = false) async throws -> AuthenticatedUser {
        let params = Self.params(in: url)
        if params["error"] != nil || params["error_code"] != nil || params["error_description"] != nil {
            let detail = (params["error_description"] ?? params["error_code"] ?? "")
                .replacingOccurrences(of: "+", with: " ")
                .lowercased()
            if detail.contains("expired") || detail.contains("invalid") {
                throw AuthError.message(forPasswordReset
                    ? "That reset link has expired or was already used. Tap Forgot password? to get a new one."
                    : "That link has expired or was already used. Log in with your password; if your email still needs confirming, we'll send a fresh link.")
            }
            throw AuthError.message(forPasswordReset
                ? "That reset link didn't work. Tap Forgot password? to get a new one."
                : "That link didn't work. Log in with your password to continue.")
        }
        do {
            let session = try await client.auth.session(from: url)
            return Self.user(from: session)
        } catch {
            // No code verifier means the link was requested on another device
            // or install. A confirmation link has still confirmed the address,
            // so a normal log-in works; a reset link has to be requested again.
            if error.localizedDescription.lowercased().contains("code verifier") {
                throw AuthError.message(forPasswordReset
                    ? "That reset link was requested from a different phone or install. Tap Forgot password? here to get a new one."
                    : "Your email is confirmed. Log in with your password to continue.")
            }
            throw AuthError.message(Self.friendly(error))
        }
    }

    /// Emails a password-reset link. Supabase answers the same whether or not
    /// the address exists, so this can't be used to look for accounts.
    func sendPasswordReset(email: String) async throws {
        do {
            try await client.auth.resetPasswordForEmail(email, redirectTo: Self.passwordResetURL)
        } catch {
            throw AuthError.message(Self.friendly(error))
        }
    }

    /// Sets a new password for the signed-in person. A reset link signs them
    /// in first, so this is all that's left to do.
    func updatePassword(_ password: String) async throws {
        do {
            _ = try await client.auth.update(user: UserAttributes(password: password))
        } catch {
            throw AuthError.message(Self.friendly(error))
        }
    }

    /// Removes the account and everything saved under it. The database
    /// function only ever deletes the account it is called with, so there is
    /// nothing to pass and nothing to get wrong.
    func deleteAccount() async throws {
        do {
            _ = try await client.rpc("delete_own_account").execute()
        } catch {
            throw AuthError.message(Self.friendly(error))
        }
        // The server session died with the account; this clears the local copy.
        try? await client.auth.signOut()
    }

    func signOut() async {
        try? await client.auth.signOut()
    }

    /// The session the SDK kept from last time, if any, so a returning person
    /// goes straight in without typing anything.
    func restoredUser() async -> AuthenticatedUser? {
        guard let session = try? await client.auth.session else { return nil }
        return Self.user(from: session)
    }

    func getAccessToken() async throws -> String {
        let session = try await client.auth.session
        return session.accessToken
    }

    private static func user(from session: Session) -> AuthenticatedUser {
        let user = session.user
        let name = user.userMetadata["name"]?.stringValue
            ?? user.userMetadata["full_name"]?.stringValue
            ?? ""
        return AuthenticatedUser(id: user.id, email: user.email ?? "", name: name)
    }

    /// Query items and fragment items of a callback URL, query winning on clashes.
    private static func params(in url: URL) -> [String: String] {
        var result: [String: String] = [:]
        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        if let fragment = components?.fragment {
            var fragmentComponents = URLComponents()
            fragmentComponents.percentEncodedQuery = fragment
            for item in fragmentComponents.queryItems ?? [] { result[item.name] = item.value }
        }
        for item in components?.queryItems ?? [] { result[item.name] = item.value }
        return result
    }

    /// Supabase's messages are written for developers; these are the ones a
    /// person is likely to hit, in plain words.
    private static func friendly(_ error: Error) -> String {
        let text = error.localizedDescription
        let lower = text.lowercased()
        if lower.contains("invalid login credentials") || lower.contains("invalid_credentials") {
            return "That email and password don't match."
        }
        if lower.contains("already registered") || lower.contains("already been registered") {
            return "There's already an account with that email. Try logging in."
        }
        if lower.contains("password") && lower.contains("6") {
            return "Password needs at least 6 characters."
        }
        if lower.contains("invalid email") || lower.contains("validate email") {
            return "That doesn't look like an email address."
        }
        if lower.contains("not confirmed") {
            return "Confirm your email first; the link is in your inbox."
        }
        if lower.contains("different from the old password") || lower.contains("same password") {
            return "Choose a password you haven't used before."
        }
        if lower.contains("rate limit") || lower.contains("too many") {
            return "Too many attempts. Give it a minute and try again."
        }
        if lower.contains("network") || lower.contains("offline") || lower.contains("internet") {
            return "No connection. Check your internet and try again."
        }
        return text
    }
}
