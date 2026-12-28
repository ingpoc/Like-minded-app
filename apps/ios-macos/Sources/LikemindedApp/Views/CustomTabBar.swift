import SwiftUI

struct CustomTabBar: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var tabPill
    let tabs: [AppTab]
    @Binding var selection: AppTab

    var body: some View {
        HStack(spacing: 2) {
            Spacer(minLength: 0)
            ForEach(tabs) { tab in
                tabButton(tab)
            }
            Spacer(minLength: 0)
        }
        .padding(4)
        .lmFloatingGlass(in: Capsule())
        .overlay(Capsule().stroke(PrototypePalette.rule, lineWidth: 1))
        .shadow(color: PrototypePalette.ink.opacity(0.10), radius: 24, y: 10)
        .sensoryFeedback(.selection, trigger: selection)
    }

    private func tabButton(_ tab: AppTab) -> some View {
        Button {
            withAnimation(LMMotion.animation(.snappy, reduceMotion: reduceMotion)) {
                selection = tab
            }
        } label: {
            tabLabel(tab)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tab.rawValue)
        .accessibilityValue(selection == tab ? "Selected" : "Not selected")
        .accessibilityHint(selection == tab ? "" : "Switches to \(tab.rawValue)")
        .accessibilityAddTraits(selection == tab ? .isSelected : [])
    }

    @ViewBuilder
    private func tabLabel(_ tab: AppTab) -> some View {
        let isSelected = selection == tab

        VStack(spacing: 4) {
            Image(systemName: tab.systemImage)
                .font(LikemindedTypography.tabIcon)
                .symbolVariant(isSelected ? .fill : .none)

            Text(tab.rawValue)
                .font(LikemindedTypography.tabLabel)
                .lineLimit(1)
                .minimumScaleFactor(1)
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(isSelected ? PrototypePalette.accent : PrototypePalette.subink)
        .padding(.horizontal, 6)
        .frame(minHeight: 48)
        .background {
            if isSelected {
                Capsule()
                    .fill(PrototypePalette.accentSoft.opacity(0.70))
                    .matchedGeometryEffect(id: "tab-pill", in: tabPill)
            }
        }
        .contentShape(Capsule())
    }
}
