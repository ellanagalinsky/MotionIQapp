import Foundation

/// One switch for every OpenAI-backed feature. Off, the app never calls the
/// edge functions and the on-device generators do all the work; flip it on
/// once the OpenAI account is funded and has a spend limit.
enum AIFeatures {
    static let enabled = false

    struct DisabledError: LocalizedError {
        var errorDescription: String? { "AI features are switched off; using the on-device generator." }
    }
}
