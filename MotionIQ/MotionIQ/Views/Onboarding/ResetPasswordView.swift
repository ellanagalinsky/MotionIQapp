import SwiftUI

/// Shown when a password-reset link opens the app. The link has already
/// signed the person in; this only takes the new password.
struct ResetPasswordView: View {
    let email: String
    let onDone: () -> Void
    let onCancel: () -> Void

    @State private var password = ""
    @State private var confirm = ""
    @State private var isWorking = false
    @State private var errorText: String?
    @FocusState private var focused: Field?

    private enum Field { case password, confirm }

    private var mismatch: Bool { !confirm.isEmpty && confirm != password }
    private var canSubmit: Bool { password.count >= 6 && password == confirm }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MIQSpacing.lg) {
                MIQFlowHeader(
                    eyebrow: "Password reset",
                    title: "Choose a new password.",
                    subtitle: "For \(email)."
                )

                VStack(spacing: MIQSpacing.md) {
                    MIQField(label: "New password", text: $password, placeholder: "At least 6 characters",
                             isSecure: true, contentType: .newPassword)
                        .focused($focused, equals: .password)
                        .submitLabel(.next)
                        .onSubmit { focused = .confirm }
                    MIQField(label: "Confirm password", text: $confirm, placeholder: "Same again",
                             isSecure: true, contentType: .newPassword)
                        .focused($focused, equals: .confirm)
                        .submitLabel(.go)
                        .onSubmit { if canSubmit { submit() } }
                }

                if let message = errorText ?? (mismatch ? "Those passwords don't match yet." : nil) {
                    Label(message, systemImage: "exclamationmark.circle.fill")
                        .font(.miqBodySmMed)
                        .foregroundStyle(Color.miqDanger)
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.opacity)
                }

                MIQPillButton(title: "Save password", isLoading: isWorking, isDisabled: !canSubmit, action: submit)

                MIQPillButton(title: "Cancel", style: .ghost, action: onCancel)
                    .disabled(isWorking)
            }
            .padding(.horizontal, MIQSpacing.lg)
            .padding(.top, MIQSpacing.xl)
            .padding(.bottom, MIQSpacing.xl)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Color.miqBackground.ignoresSafeArea())
        .preferredColorScheme(.dark)
        .animation(DesignSystem.Animation.quick, value: errorText)
        .animation(DesignSystem.Animation.quick, value: mismatch)
        .onAppear { focused = .password }
    }

    private func submit() {
        guard canSubmit, !isWorking else { return }
        focused = nil
        isWorking = true
        errorText = nil
        Task {
            // Same breach check as sign-up; a reset is the other place a password is chosen
            if let leaked = await PasswordLeakCheck.blockingMessage(for: password) {
                isWorking = false
                errorText = leaked
                return
            }
            do {
                try await AuthService.shared.updatePassword(password)
                isWorking = false
                onDone()
            } catch {
                isWorking = false
                errorText = error.localizedDescription
            }
        }
    }
}

#Preview {
    ResetPasswordView(email: "you@example.com", onDone: {}, onCancel: {})
}
