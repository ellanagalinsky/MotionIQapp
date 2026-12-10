import SwiftUI
import StoreKit

/// The purchase screen for MotionIQ Pro.
///
/// Apple asks a screen that sells a subscription to state its name, its
/// length and its price, to offer Restore Purchases, and to link the terms
/// of use and the privacy policy. All of that is in the footer; keep it
/// there when the layout changes.
///
/// The benefits come from `ProFeature`, so the screen only ever lists what
/// the app does today.
struct PaywallView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    /// What the person reached for when this opened. Listed first.
    var highlight: ProFeature? = nil

    @State private var selectedPlanID: String?
    @State private var message: String?
    @State private var isRestoring = false
    @State private var isManaging = false

    private var store: ProStore { appState.pro }

    private var selectedPlan: ProStore.Plan? {
        store.plans.first { $0.id == selectedPlanID } ?? store.plans.first
    }

    private var features: [ProFeature] {
        guard let highlight else { return ProFeature.allCases }
        return [highlight] + ProFeature.allCases.filter { $0 != highlight }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: MIQSpacing.lg) {
                header
                benefits
                if !store.isPro { planPicker }
                alwaysFree
            }
            .padding(.horizontal, MIQSpacing.lg)
            .padding(.top, MIQSpacing.xl)
            .padding(.bottom, MIQSpacing.lg)
        }
        .scrollIndicators(.hidden)
        .safeAreaInset(edge: .bottom) { footer }
        .background(Color.miqBackground.ignoresSafeArea())
        .overlay(alignment: .topTrailing) { closeButton }
        .task { await store.loadPlans() }
        .manageSubscriptionsSheet(isPresented: $isManaging)
        .alert("MotionIQ Pro", isPresented: Binding(
            get: { message != nil },
            set: { if !$0 { message = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(message ?? "")
        }
    }

    // MARK: - Header

    private var header: some View {
        MIQFlowHeader(
            eyebrow: "MotionIQ Pro",
            title: store.isPro ? "You're on Pro." : (highlight?.prompt ?? "Get more from every week."),
            subtitle: store.isPro
                ? "Everything below is switched on. Thank you for supporting MotionIQ."
                : "One subscription unlocks everything below. Cancel whenever you like."
        )
        // Room for the close button
        .padding(.trailing, 36)
    }

    private var closeButton: some View {
        Button {
            dismiss()
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Color.miqTextSecondary)
                .frame(width: 32, height: 32)
                // The cards scroll underneath; a material keeps it apart from them
                .background(Circle().fill(.ultraThinMaterial))
        }
        .padding(.top, MIQSpacing.md)
        .padding(.trailing, MIQSpacing.md)
        .accessibilityLabel("Close")
    }

    // MARK: - What Pro adds

    private var benefits: some View {
        VStack(spacing: MIQSpacing.xs) {
            ForEach(features) { feature in
                HStack(alignment: .top, spacing: MIQSpacing.md) {
                    Image(systemName: feature.icon)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Color.miqAccent)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(Color.miqAccentSoft))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(feature.title)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(Color.miqTextPrimary)
                        Text(feature.detail)
                            .font(.miqBodySm)
                            .foregroundStyle(Color.miqTextSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(MIQSpacing.md)
                .background(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Color.miqSurfaceElevated)
                )
                .accessibilityElement(children: .combine)
            }
        }
    }

    /// Safety is never the paid part, and people should not have to wonder.
    private var alwaysFree: some View {
        Label {
            Text("Always free: injury safety rules, pain and flare-up handling, workout logging and your saved programs.")
                .font(.miqBodySm)
                .foregroundStyle(Color.miqTextSecondary)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "checkmark.shield.fill")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.miqSafe)
        }
    }

    // MARK: - Plans

    @ViewBuilder
    private var planPicker: some View {
        switch store.loadState {
        case .idle, .loading:
            HStack(spacing: MIQSpacing.sm) {
                ProgressView().tint(Color.miqAccent)
                Text("Loading the price…")
                    .font(.miqBodySm)
                    .foregroundStyle(Color.miqTextSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .unavailable:
            VStack(alignment: .leading, spacing: MIQSpacing.xs) {
                Text("Pro can't be reached right now.")
                    .font(.miqBodyMed)
                    .foregroundStyle(Color.miqTextPrimary)
                Text("Check your connection and try again.")
                    .font(.miqBodySm)
                    .foregroundStyle(Color.miqTextSecondary)
                Button("Try again") {
                    Task { await store.loadPlans() }
                }
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(Color.miqAccent)
                .padding(.top, 2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .ready:
            // One plan needs no picker: the button and the line under it carry the price
            if store.plans.count > 1 {
                VStack(spacing: MIQSpacing.xs) {
                    ForEach(store.plans) { plan in
                        MIQChoiceCard(
                            title: plan.title,
                            subtitle: plan.monthlyPrice.map { "\(plan.priceLine), which is \($0) a month" } ?? plan.priceLine,
                            isSelected: selectedPlan?.id == plan.id
                        ) {
                            selectedPlanID = plan.id
                        }
                    }
                }
            }
        }
    }

    // MARK: - Footer

    private var footer: some View {
        VStack(spacing: MIQSpacing.sm) {
            if store.isPro {
                MIQPillButton(title: "Manage subscription", style: .ghost) { isManaging = true }
            } else {
                MIQPillButton(
                    title: buyTitle,
                    isLoading: store.isPurchasing,
                    isDisabled: selectedPlan == nil
                ) { buy() }

                if let plan = selectedPlan {
                    Text(terms(for: plan))
                        .font(.miqCaption)
                        .foregroundStyle(Color.miqTextTertiary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            HStack(spacing: MIQSpacing.md) {
                if !store.isPro {
                    footerLink(isRestoring ? "Restoring…" : "Restore purchases") { restore() }
                        .disabled(isRestoring)
                }
                footerLink("Terms of Use") { openURL(AppLinks.termsOfUse) }
                if let privacy = AppLinks.privacyPolicy {
                    footerLink("Privacy Policy") { openURL(privacy) }
                }
            }
        }
        .padding(.horizontal, MIQSpacing.lg)
        .padding(.top, MIQSpacing.sm)
        .padding(.bottom, MIQSpacing.xs)
        .frame(maxWidth: .infinity)
        .background(Color.miqBackground)
    }

    private func footerLink(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(Color.miqTextSecondary)
            .frame(minHeight: 32)
    }

    private var buyTitle: String {
        guard let plan = selectedPlan else { return "Get Pro" }
        if let trial = plan.freeTrial { return "Try free for \(trial)" }
        return "Get Pro for \(plan.priceLine)"
    }

    /// The name, the length and the price of the subscription, and how it
    /// ends. Apple requires these on the screen itself.
    private func terms(for plan: ProStore.Plan) -> String {
        var text = "MotionIQ Pro, \(plan.priceLine)."
        if let trial = plan.freeTrial {
            text = "MotionIQ Pro. Free for \(trial), then \(plan.priceLine)."
        }
        text += " Renews automatically until you cancel in your Apple account settings."
        #if DEBUG
        if store.isShowingSamples { text += "\nDebug build: sample price, nothing is charged." }
        #endif
        return text
    }

    // MARK: - Actions

    private func buy() {
        guard let plan = selectedPlan else { return }
        // A signed-in person's purchase carries their MotionIQ id
        let token = appState.isGuest ? nil : appState.currentUser?.id
        Task {
            do {
                switch try await store.purchase(plan.id, accountToken: token) {
                case .purchased:
                    dismiss()
                case .pending:
                    message = "Your purchase is waiting for approval. Pro switches on as soon as it goes through."
                case .cancelled:
                    break
                }
            } catch ProStore.PurchaseError.notActive {
                message = "The App Store did not start a subscription. Try again, or tap Restore purchases if you have already paid."
            } catch {
                message = "The purchase did not go through. Please try again."
            }
        }
    }

    private func restore() {
        isRestoring = true
        Task {
            defer { isRestoring = false }
            do {
                try await store.restore()
                if store.isPro {
                    dismiss()
                } else {
                    message = "No Pro subscription was found for this Apple account."
                }
            } catch StoreKitError.userCancelled {
                // They closed Apple's sign-in; nothing to report
            } catch {
                message = "The App Store could not be reached. Check your connection and try again."
            }
        }
    }
}

#Preview {
    PaywallView(highlight: .programTypes)
        .environment(AppState())
        .preferredColorScheme(.dark)
}
