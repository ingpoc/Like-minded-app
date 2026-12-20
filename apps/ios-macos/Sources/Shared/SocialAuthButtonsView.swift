import SwiftUI

struct SocialAuthButtonsView: View {
    let isAuthenticating: Bool
    var activeAuthProvider: String? = nil
    var titleColor: Color = LikemindedPalette.ink
    var borderColor: Color = LikemindedPalette.line
    /// When false, wallet providers stay behind disclosure (invite/MVP primary path).
    var showWalletProvidersByDefault: Bool = false
    let onGoogleSignIn: () -> Void
    let onMetaMaskSignIn: () -> Void
    let onSolflareSignIn: () -> Void

    @State private var showWalletProviders = false

    var body: some View {
        VStack(spacing: 12) {
            AuthProviderButton(
                title: "Continue with Google",
                brand: .google,
                titleColor: titleColor,
                borderColor: borderColor,
                isAuthenticating: isAuthenticating,
                isActiveProvider: activeAuthProvider == "google",
                action: onGoogleSignIn
            )

            if showWalletProvidersByDefault || showWalletProviders {
                AuthProviderButton(
                    title: "Continue with MetaMask",
                    brand: .metamask,
                    titleColor: titleColor,
                    borderColor: borderColor,
                    isAuthenticating: isAuthenticating,
                    isActiveProvider: activeAuthProvider == "metamask",
                    action: onMetaMaskSignIn
                )

                AuthProviderButton(
                    title: "Continue with Solflare",
                    brand: .solflare,
                    titleColor: titleColor,
                    borderColor: borderColor,
                    isAuthenticating: isAuthenticating,
                    isActiveProvider: activeAuthProvider == "solflare",
                    action: onSolflareSignIn
                )
            } else {
                Button {
                    showWalletProviders = true
                } label: {
                    Text("Other ways to sign in")
                        .font(LMType.button)
                        .foregroundStyle(LMColor.accent)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("More sign-in options")
                .accessibilityHint("Shows MetaMask and Solflare wallet sign-in")
                .accessibilityIdentifier("auth-more-sign-in-options")
            }
        }
        .onAppear {
            if showWalletProvidersByDefault {
                showWalletProviders = true
            }
        }
    }
}

private struct AuthProviderButton: View {
    let title: String
    let brand: AuthBrandMark
    let titleColor: Color
    let borderColor: Color
    let isAuthenticating: Bool
    var isActiveProvider: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                brand.view
                    .frame(width: 22, height: 22)
                Text(isActiveProvider ? "Signing in" : title)
                    .font(LMType.button)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 48)
            .foregroundStyle(titleColor)
            .background(LMColor.surface, in: RoundedRectangle(cornerRadius: LMRadius.button, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: LMRadius.button, style: .continuous)
                    .stroke(borderColor, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(isAuthenticating)
        .accessibilityLabel(isActiveProvider ? "Signing in with \(title.replacingOccurrences(of: "Continue with ", with: ""))" : title)
    }
}
