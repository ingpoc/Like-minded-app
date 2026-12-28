import SwiftUI

struct AuthGateView: View {
    @EnvironmentObject private var appState: PrototypeAppState
    @State private var appleSignInController = AppleSignInController()

    var body: some View {
        GeometryReader { proxy in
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
            .safeAreaInset(edge: .bottom, spacing: 0) {
                Color.clear
                    .frame(height: LMHorizonMetrics.height(viewport: proxy.size.height))
                    .accessibilityHidden(true)
            }
            .background {
                LMColor.canvas
                    .ignoresSafeArea()
            }
            .overlay(alignment: .bottom) {
                LMHorizonBottomOverlay()
            }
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
                    .font(LMType.label)
                    .foregroundStyle(LMColor.inkSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 36)
                    .background(LMColor.canvas)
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
