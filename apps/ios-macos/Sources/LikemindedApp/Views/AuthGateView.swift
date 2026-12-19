import SwiftUI

struct AuthGateView: View {
    @EnvironmentObject private var appState: PrototypeAppState
    @State private var appleSignInController = AppleSignInController()

    var body: some View {
        AuthWelcomeScroller {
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
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background {
            ConvergenceFieldView(background: PrototypePalette.background)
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

/// Bounded welcome scroller. The cue sits under the scroll view so it
/// cannot cover a login button or the legal line (UI-17).
private struct AuthWelcomeScroller<Content: View>: View {
    @ViewBuilder var content: Content
    @State private var contentHeight: CGFloat = 0
    @State private var viewportHeight: CGFloat = 0
    @State private var atBottom = false

    private var showsCue: Bool {
        guard viewportHeight > 0 else { return false }
        return contentHeight - viewportHeight > 44 && !atBottom
    }

    var body: some View {
        GeometryReader { proxy in
            let barHeight: CGFloat = showsCue ? 36 : 0
            let scrollToEnd = ProcessInfo.processInfo.arguments.contains("--likeminded-scroll-end")
            VStack(spacing: 0) {
                ScrollViewReader { scrollProxy in
                ScrollView(.vertical, showsIndicators: true) {
                    content
                        .padding(.bottom, 16)
                        .background {
                            GeometryReader { geometry in
                                Color.clear.preference(
                                    key: AuthWelcomeContentHeightKey.self,
                                    value: geometry.size.height
                                )
                            }
                        }
                    Color.clear
                        .frame(height: 1)
                        .id("auth-scroll-end")
                }
                .onAppear {
                    guard scrollToEnd else { return }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        scrollProxy.scrollTo("auth-scroll-end", anchor: .bottom)
                    }
                }
                }
                .frame(width: proxy.size.width, height: max(0, proxy.size.height - barHeight), alignment: .top)
                .clipped()
                .scrollIndicators(.visible)
                .onScrollGeometryChange(for: Bool.self) { geometry in
                    geometry.contentOffset.y + geometry.containerSize.height >= geometry.contentSize.height - 40
                } action: { _, nowAtBottom in
                    atBottom = nowAtBottom
                }
                if showsCue {
                    HStack(spacing: 6) {
                        Image(systemName: "chevron.down")
                        Text("Scroll for more")
                    }
                    .font(LikemindedTypography.caption)
                    .foregroundStyle(PrototypePalette.subink)
                    .frame(maxWidth: .infinity)
                    .frame(height: 36)
                    .background(PrototypePalette.background)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Scroll for more")
                    .accessibilityIdentifier("scroll-for-more")
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
            .onAppear { viewportHeight = proxy.size.height }
            .onChange(of: proxy.size.height) { _, height in viewportHeight = height }
            .onPreferenceChange(AuthWelcomeContentHeightKey.self) { contentHeight = $0 }
        }
    }
}

private struct AuthWelcomeContentHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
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
