import SwiftUI

struct AuthGateView: View {
    @EnvironmentObject private var appState: PrototypeAppState
    @State private var appleSignInController = AppleSignInController()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Likeminded")
                        .font(LikemindedTypography.pageTitle)
                        .foregroundStyle(PrototypePalette.accent)
                        .accessibilityIdentifier("auth-wordmark")

                    Text("When you meet,\nit matters.")
                        .font(LikemindedTypography.scaled(size: 34, weight: .semibold, design: .serif, textStyle: .largeTitle))
                        .lineSpacing(1)
                        .foregroundStyle(PrototypePalette.ink)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("AI helps you meet the right people in the right rooms.")
                        .font(LikemindedTypography.body)
                        .foregroundStyle(PrototypePalette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(alignment: .leading, spacing: 20) {
                    AuthPromiseRow(
                        icon: "waveform",
                        title: "Voice profile",
                        detail: "Speak naturally. We understand you.",
                        accessibilityLabel: "Voice profile"
                    )
                    AuthPromiseRow(
                        icon: "shield.lefthalf.filled",
                        title: "Private by design",
                        detail: "Your data is yours. Always.",
                        accessibilityLabel: "Private by design"
                    )
                    AuthPromiseRow(
                        icon: "person.3",
                        title: "Circle placement",
                        detail: "We place you where you'll belong.",
                        accessibilityLabel: "Circle placement"
                    )
                }

                AuthAppleSignInButton(isAuthenticating: appState.isAuthenticating, isActiveProvider: appState.activeAuthProvider == "apple") {
                    Task { await signInWithApple() }
                }

                SocialAuthButtonsView(
                    isAuthenticating: appState.isAuthenticating,
                    activeAuthProvider: appState.activeAuthProvider,
                    titleColor: PrototypePalette.ink,
                    borderColor: PrototypePalette.line,
                    onGoogleSignIn: { Task { await appState.signInWithGoogle() } },
                    onMetaMaskSignIn: { Task { await appState.signInWithWallet(.metamask) } },
                    onSolflareSignIn: { Task { await appState.signInWithWallet(.solflare) } }
                )

                AuthTermsFooter(
                    accent: PrototypePalette.accent,
                    muted: PrototypePalette.subink
                )

                if appState.isAuthenticating, appState.activeAuthProvider == "apple" {
                    ProgressView("Signing in")
                        .font(PrototypeTypography.caption)
                        .foregroundStyle(PrototypePalette.subink)
                }

                if let authError = appState.authError {
                    Text(authError)
                        .font(PrototypeTypography.caption)
                        .foregroundStyle(PrototypePalette.coral)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.visible)
        // Background ignores the safe area. The wordmark stays in the scroll
        // view, below the status-bar clock, at larger text (UI-12).
        .background {
            ConvergenceFieldView(background: PrototypePalette.background)
                .ignoresSafeArea()
        }
    }

    @MainActor
    private func signInWithApple() async {
        await appState.signInWithApple(using: appleSignInController)
    }
}

private struct AuthPromiseRow: View {
    let icon: String
    let title: String
    let detail: String
    let accessibilityLabel: String

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: icon)
                .font(LikemindedTypography.icon)
                .foregroundStyle(PrototypePalette.ink)
                .frame(width: 52, height: 52)
                .background(LikemindedPalette.welcomeBackdrop)
                .clipShape(Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(PrototypeTypography.bodyStrong)
                    .foregroundStyle(PrototypePalette.ink)
                Text(detail)
                    .font(PrototypeTypography.caption)
                    .foregroundStyle(PrototypePalette.ink.opacity(0.82))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel)
    }
}
