import SwiftUI

/// Create an account, log in, or carry on as a guest. Guests get the whole
/// app, but nothing is saved to their account because there isn't one.
///
/// Two things end with an email on its way: signing up when the Supabase
/// project asks people to confirm their address, and "Forgot password?".
/// Either link opens the app (motioniq://auth/…) and finishes the job there.
/// Opened anywhere else, a confirmation link still confirms the address, so
/// the person logs in here with their password.
struct AccountStepView: View {
    enum Mode: Int { case create = 0, login }

    @Environment(AppState.self) private var appState
    @State var mode: Mode = .create
    @State private var name = ""
    @State private var email = ""
    @State private var password = ""
    @State private var isWorking = false
    @State private var errorText: String?
    /// An email link is on its way: confirm the address, or reset the password.
    @State private var pendingLink: PendingLink?
    @State private var resend: ResendState = .idle
    @FocusState private var focused: Field?

    var showGuestOption = true
    let onAuthenticated: (AuthenticatedUser, _ isNewAccount: Bool) -> Void
    let onGuest: ((String) -> Void)?

    private enum Field { case name, email, password }

    private var modeBinding: Binding<Int> {
        Binding(get: { mode.rawValue }, set: {
            mode = Mode(rawValue: $0) ?? .create
            errorText = nil
            pendingLink = nil
        })
    }

    private var trimmedEmail: String { email.trimmingCharacters(in: .whitespaces).lowercased() }
    private var hasEmail: Bool { trimmedEmail.contains("@") && trimmedEmail.contains(".") }

    private var canSubmit: Bool {
        mode == .login
            ? hasEmail && !password.isEmpty
            : hasEmail && password.count >= 6 && !name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private var title: String {
        if pendingLink != nil { return "Check your email." }
        return mode == .create ? "Save your progress." : "Welcome back."
    }

    private var subtitle: String {
        switch pendingLink?.kind {
        case .confirm: "One tap on the link and you're in."
        case .reset:   "One tap on the link and you can choose a new password."
        case nil:      mode == .create
                           ? "Your programs and check-ins follow you to any device."
                           : "Log in to pick up where you left off."
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MIQSpacing.lg) {
                MIQFlowHeader(eyebrow: "Your account", title: title, subtitle: subtitle)

                MIQSegmented(options: ["Create account", "Log in"], selection: modeBinding)

                if let notice = appState.authLinkNotice {
                    Label(notice, systemImage: "info.circle.fill")
                        .font(.miqBodySmMed)
                        .foregroundStyle(Color.miqAccent)
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.opacity)
                }

                if let link = pendingLink {
                    EmailLinkCard(link: link, state: resend, onResend: resendLink)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }

                VStack(spacing: MIQSpacing.md) {
                    if mode == .create {
                        MIQField(label: "Name", text: $name, placeholder: "What should we call you?",
                                 contentType: .givenName, autocapitalization: .words)
                            .focused($focused, equals: .name)
                            .submitLabel(.next)
                            .onSubmit { focused = .email }
                    }
                    MIQField(label: "Email", text: $email, placeholder: "you@example.com",
                             keyboard: .emailAddress, contentType: .emailAddress)
                        .focused($focused, equals: .email)
                        .submitLabel(.next)
                        .onSubmit { focused = .password }
                    MIQField(label: "Password", text: $password,
                             placeholder: mode == .create ? "At least 6 characters" : "Your password",
                             isSecure: true, contentType: mode == .create ? .newPassword : .password)
                        .focused($focused, equals: .password)
                        .submitLabel(.go)
                        .onSubmit { if canSubmit { submit() } }

                    if mode == .login {
                        Button(action: sendPasswordReset) {
                            Text("Forgot password?")
                                .font(.miqBodySmMed)
                                .foregroundStyle(Color.miqAccent)
                        }
                        .buttonStyle(ScaleButtonStyle())
                        .disabled(isWorking)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                }

                if let errorText {
                    Label(errorText, systemImage: "exclamationmark.circle.fill")
                        .font(.miqBodySmMed)
                        .foregroundStyle(Color.miqDanger)
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.opacity)
                }

                MIQPillButton(
                    title: mode == .create ? "Create account" : "Log in",
                    isLoading: isWorking,
                    isDisabled: !canSubmit,
                    action: submit
                )

                if showGuestOption, let onGuest {
                    VStack(spacing: MIQSpacing.xs) {
                        Button {
                            onGuest(name.trimmingCharacters(in: .whitespaces))
                        } label: {
                            Text("Continue as a guest")
                                .font(.system(size: 16, weight: .semibold, design: .rounded))
                                .foregroundStyle(Color.miqTextPrimary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 48)
                        }
                        .buttonStyle(ScaleButtonStyle())
                        .disabled(isWorking)

                        Text("Guests can use everything, but programs and check-ins aren't saved.")
                            .font(.miqCaption)
                            .foregroundStyle(Color.miqTextTertiary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                    }
                }
            }
            .padding(.horizontal, MIQSpacing.lg)
            .padding(.top, MIQSpacing.md)
            .padding(.bottom, MIQSpacing.xl)
        }
        .scrollDismissesKeyboard(.interactively)
        .animation(DesignSystem.Animation.quick, value: errorText)
        .animation(DesignSystem.Animation.quick, value: mode)
        .animation(DesignSystem.Animation.quick, value: pendingLink)
        .onChange(of: appState.authLinkNotice) { _, notice in
            // The link has done what it can; whatever is left needs a password
            if notice != nil { mode = .login; errorText = nil }
        }
    }

    private func submit() {
        guard canSubmit, !isWorking else { return }
        focused = nil
        isWorking = true
        errorText = nil
        appState.authLinkNotice = nil
        let name = name.trimmingCharacters(in: .whitespaces)
        let email = trimmedEmail
        let mode = mode
        Task {
            // New passwords are checked against known breaches first (k-anonymity:
            // only a hash prefix leaves the device). Unreachable service = let it through.
            if mode == .create, let leaked = await PasswordLeakCheck.blockingMessage(for: password) {
                isWorking = false
                errorText = leaked
                return
            }
            do {
                let user = mode == .create
                    ? try await AuthService.shared.signUp(name: name, email: email, password: password)
                    : try await AuthService.shared.signIn(email: email, password: password)
                isWorking = false
                pendingLink = nil
                onAuthenticated(user, mode == .create)
            } catch AuthError.emailNotConfirmed {
                isWorking = false
                resend = .idle
                pendingLink = PendingLink(email: email, kind: .confirm)
                // The link opens the app; if it was opened elsewhere, they log in here
                self.mode = .login
            } catch {
                isWorking = false
                errorText = error.localizedDescription
            }
        }
    }

    /// "Forgot password?": emails a reset link to the address in the form.
    private func sendPasswordReset() {
        guard !isWorking else { return }
        focused = nil
        appState.authLinkNotice = nil
        guard hasEmail else {
            errorText = "Enter your email above and we'll send you a reset link."
            return
        }
        let address = trimmedEmail
        errorText = nil
        resend = .sending
        pendingLink = PendingLink(email: address, kind: .reset)
        Task {
            do {
                try await AuthService.shared.sendPasswordReset(email: address)
                resend = .idle
            } catch {
                pendingLink = nil
                resend = .idle
                errorText = error.localizedDescription
            }
        }
    }

    private func resendLink() {
        guard let link = pendingLink, resend == .idle else { return }
        resend = .sending
        errorText = nil
        Task {
            do {
                switch link.kind {
                case .confirm: try await AuthService.shared.resendConfirmation(email: link.email)
                case .reset:   try await AuthService.shared.sendPasswordReset(email: link.email)
                }
                resend = .sent
            } catch {
                resend = .idle
                errorText = error.localizedDescription
            }
        }
    }
}

private enum EmailLinkKind { case confirm, reset }
private struct PendingLink: Equatable {
    let email: String
    let kind: EmailLinkKind
}
private enum ResendState { case idle, sending, sent }

/// "We emailed a link to …" with a way to send it again.
private struct EmailLinkCard: View {
    let link: PendingLink
    let state: ResendState
    let onResend: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: MIQSpacing.sm) {
            HStack(spacing: MIQSpacing.sm) {
                Image(systemName: link.kind == .confirm ? "envelope.open.fill" : "key.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(Color.miqAccent)
                Text(link.kind == .confirm ? "We emailed a link to" : "We emailed a reset link to")
                    .font(.miqBodyMed)
                    .foregroundStyle(Color.miqTextSecondary)
            }

            Text(link.email)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(Color.miqTextPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.7)

            Text(hint)
                .font(.miqBodySm)
                .foregroundStyle(Color.miqTextSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Button(action: onResend) {
                HStack(spacing: 6) {
                    if state == .sending {
                        ProgressView().tint(Color.miqAccent).controlSize(.small)
                    } else {
                        Image(systemName: state == .sent ? "checkmark.circle.fill" : "arrow.clockwise")
                    }
                    Text(resendLabel)
                }
                .font(.miqBodySmMed)
                .foregroundStyle(state == .sent ? Color.miqSafe : Color.miqAccent)
            }
            .buttonStyle(ScaleButtonStyle())
            .disabled(state != .idle)
            .padding(.top, MIQSpacing.xs)
        }
        .padding(MIQSpacing.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.miqAccentSoft, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.miqAccent.opacity(0.35), lineWidth: 1)
        )
    }

    private var hint: String {
        switch link.kind {
        case .confirm:
            "Open it on this phone and you're logged in automatically. Opened it somewhere else? Just log in below."
        case .reset:
            "Open it on this phone to choose a new password. Opened it on a computer by mistake? Send it again from here."
        }
    }

    private var resendLabel: String {
        switch state {
        case .idle:    "Didn't get it? Send it again"
        case .sending: "Sending…"
        case .sent:    "Sent. Check your inbox"
        }
    }
}

#Preview {
    AccountStepView(onAuthenticated: { _, _ in }, onGuest: { _ in })
        .environment(AppState())
        .background(Color.miqBackground)
        .preferredColorScheme(.dark)
}
