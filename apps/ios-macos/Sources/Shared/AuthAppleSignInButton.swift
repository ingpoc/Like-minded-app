import SwiftUI

struct AuthAppleSignInButton: View {
    let isAuthenticating: Bool
    var isActiveProvider: Bool = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: "applelogo")
                    .font(LikemindedTypography.title3)
                Text(isActiveProvider ? "Signing in" : "Continue with Apple")
                    .font(LMType.button)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 48)
            .background(LMColor.accent, in: RoundedRectangle(cornerRadius: LMRadius.button, style: .continuous))
            .foregroundStyle(LMColor.onAccent)
        }
        .buttonStyle(.plain)
        .disabled(isAuthenticating)
        .accessibilityLabel(isActiveProvider ? "Signing in with Apple" : "Continue with Apple")
    }
}
