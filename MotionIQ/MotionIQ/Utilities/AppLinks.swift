import Foundation

/// The pages the app links out to.
enum AppLinks {

    /// The terms a subscription is sold under. This is Apple's standard
    /// licence agreement, which applies unless the App Store listing names
    /// a custom one.
    static let termsOfUse = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!

    /// The privacy policy page. It is not hosted yet, so this is empty and
    /// the purchase screen leaves the link out. Apple requires the link on
    /// any screen that sells a subscription: set this before submitting
    /// (see RELEASE_CHECKLIST.md).
    static let privacyPolicy: URL? = nil
}
