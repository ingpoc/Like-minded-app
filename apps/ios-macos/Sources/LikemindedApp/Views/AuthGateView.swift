import SwiftUI

struct AuthGateView: View {
    @EnvironmentObject private var appState: PrototypeAppState
    @State private var appleSignInController = AppleSignInController()

    var body: some View {
        VStack(spacing: 0) {
            AuthWelcomeScroller {
                VStack(spacing: 14) {
                    Text("Likeminded")
                        .font(LMType.sectionTitle)
                        .tracking(LMType.sectionTitleTracking)
                        .foregroundStyle(LMColor.accent)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier("auth-wordmark")

                    LMVoiceOrb(size: 120)
                        .padding(.top, 4)

                    VStack(alignment: .leading, spacing: 12) {
                        Text("When you meet,\nit matters.")
                            .font(LMType.display)
                            .tracking(LMType.displayTracking)
                            .lineSpacing(4)
                            .foregroundStyle(LMColor.inkPrimary)
                            .fixedSize(horizontal: false, vertical: true)

                        Text("Start with a two-minute voice profile. Just talk. Nothing is shared without your say.")
                            .font(LMType.body)
                            .lineSpacing(LMType.bodyLineSpacing)
                            .foregroundStyle(LMColor.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    AuthAppleSignInButton(isAuthenticating: appState.isAuthenticating, isActiveProvider: appState.activeAuthProvider == "apple") {
                        Task { await signInWithApple() }
                    }

                    SocialAuthButtonsView(
                        isAuthenticating: appState.isAuthenticating,
                        activeAuthProvider: appState.activeAuthProvider,
                        titleColor: LMColor.inkPrimary,
                        borderColor: LMColor.hairline,
                        onGoogleSignIn: { Task { await appState.signInWithGoogle() } },
                        onMetaMaskSignIn: { Task { await appState.signInWithWallet(.metamask) } },
                        onSolflareSignIn: { Task { await appState.signInWithWallet(.solflare) } }
                    )

                    if appState.isAuthenticating, appState.activeAuthProvider == "apple" {
                        ProgressView("Signing in")
                            .font(LMType.secondary)
                            .foregroundStyle(LMColor.inkSecondary)
                    }

                    if let authError = appState.authError {
                        Text(authError)
                            .font(LMType.secondary)
                            .foregroundStyle(LMColor.destructive)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)
                .padding(.bottom, 8)
                .frame(maxWidth: .infinity)
            }

            AuthTermsFooter(
                accent: LMColor.accent,
                muted: LMColor.inkPrimary
            )
            .padding(.horizontal, 24)
            .padding(.top, 4)
            .padding(.bottom, 10)
            .frame(maxWidth: .infinity)
            .background(LMColor.canvas)
        }
        .background {
            LMColor.canvas
                .ignoresSafeArea()
        }
        .onAppear {
            LikemindedAnalytics.shared.track("Welcome Viewed")
        }
    }

    @MainActor
    private func signInWithApple() async {
        await appState.signInWithApple(using: appleSignInController)
    }
}

/// Center Welcome when it fits; keep the native scroller as an overflow
/// safety net. The legal footer remains outside the scroll view.
private struct AuthWelcomeScroller<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        GeometryReader { proxy in
            let scrollToEnd = ProcessInfo.processInfo.arguments.contains("--likeminded-scroll-end")
            ScrollViewReader { scrollProxy in
                ScrollView(.vertical) {
                    VStack(spacing: 0) {
                        content
                            .padding(.bottom, 16)
                            .frame(minHeight: max(0, proxy.size.height - 1), alignment: .center)
                        Color.clear
                            .frame(height: 1)
                            .id("auth-scroll-end")
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .onAppear {
                    guard scrollToEnd else { return }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        scrollProxy.scrollTo("auth-scroll-end", anchor: .bottom)
                    }
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
            .clipped()
        }
    }
}
