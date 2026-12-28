import SwiftUI

struct LMEditorialEmptyState: View {
    let title: String
    let message: String
    var systemImage: String? = nil

    var body: some View {
        VStack(spacing: 12) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(LMType.sectionTitle)
                    .foregroundStyle(LMColor.inkSecondary)
                    .accessibilityHidden(true)
            }
            Text(title)
                .font(LMType.sectionTitle)
                .tracking(LMType.sectionTitleTracking)
                .foregroundStyle(LMColor.inkPrimary)
                .multilineTextAlignment(.center)
            Text(message)
                .font(LMType.body)
                .foregroundStyle(LMColor.inkSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .accessibilityElement(children: .combine)
    }
}
