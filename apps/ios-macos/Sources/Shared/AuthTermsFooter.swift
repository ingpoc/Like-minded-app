import SwiftUI

struct AuthTermsFooter: View {
    var accent: Color
    var muted: Color
    var onPrivacyTap: (() -> Void)?

    @State private var showPrivacySheet = false

    var body: some View {
        // One text run so larger type wraps in reading order:
        // "By continuing, you agree to our Terms & Privacy Policy"
        // and never "you [Terms] agree to our" (UI-12 / UI-16).
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "lock")
                .font(LikemindedTypography.caption.weight(.semibold))
                .accessibilityHidden(true)
            Button {
                showPrivacySheet = true
                onPrivacyTap?()
            } label: {
                (
                    Text("By continuing, you agree to our ")
                    + Text("Terms & Privacy Policy").underline()
                )
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("By continuing, you agree to our Terms & Privacy Policy")
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("auth-privacy-link")
        }
        .font(LikemindedTypography.caption.weight(.medium))
        .foregroundStyle(muted)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 8)
        .padding(.horizontal, 4)
        .background(LMColor.canvas)
        .tint(accent)
        .sheet(isPresented: $showPrivacySheet) {
            NavigationStack {
                AuthPrivacyPolicySheet()
                    .navigationTitle(LikemindedPrivacyPolicy.title)
            }
            .frame(minWidth: 520, minHeight: 420)
        }
    }
}

struct AuthPrivacyPolicySheet: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(LikemindedPrivacyPolicy.title)
                    .font(LikemindedTypography.pageTitle)
                    .accessibilityAddTraits(.isHeader)

                Text(LikemindedPrivacyPolicy.intro)
                    .font(LikemindedTypography.body)
                    .fixedSize(horizontal: false, vertical: true)

                ForEach(LikemindedPrivacyPolicy.sections, id: \.title) { section in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(section.title.uppercased())
                            .font(LikemindedTypography.caption.weight(.semibold))
                        Divider()
                        ForEach(section.items, id: \.self) { item in
                            Text("•  \(item)")
                                .font(LikemindedTypography.body)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }

                Text(LikemindedPrivacyPolicy.footer)
                    .font(LikemindedTypography.body)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)

                Link("Open public privacy policy", destination: LikemindedPrivacyPolicy.publicURL)
                    .font(LikemindedTypography.body.weight(.semibold))
            }
            .padding(24)
        }
        .frame(minWidth: 520, minHeight: 420)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(LikemindedPrivacyPolicy.title)
    }
}

struct AuthPrivacyFooter: View {
    var muted: Color

    var body: some View {
        Label("Your data is private and never shared.", systemImage: "lock")
            .font(LikemindedTypography.caption.weight(.medium))
            .foregroundStyle(muted)
            .frame(maxWidth: .infinity, alignment: .center)
    }
}
