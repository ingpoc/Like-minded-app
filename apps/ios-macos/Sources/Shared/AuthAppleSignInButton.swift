import SwiftUI

struct AuthAppleSignInButton: View {
    let isAuthenticating: Bool
    var isActiveProvider: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: "applelogo")
                    .font(.system(size: 19, weight: .medium))
                    .accessibilityHidden(true)
                Text("Continue with Apple")
                    .font(LMType.button)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 48)
            .padding(.horizontal, 16)
            .background(
                LikemindedPalette.appleSignInBackground,
                in: RoundedRectangle(cornerRadius: LMRadius.button, style: .continuous)
            )
            .foregroundStyle(LikemindedPalette.appleSignInForeground)
        }
        .buttonStyle(.plain)
        .disabled(isAuthenticating)
        .opacity(isAuthenticating ? 0.72 : 1)
        .accessibilityLabel("Continue with Apple")
        .accessibilityValue(isActiveProvider ? "Signing in" : "")
        .accessibilityHint("Signs in with your Apple Account")
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("sign-in-apple")
    }
}
