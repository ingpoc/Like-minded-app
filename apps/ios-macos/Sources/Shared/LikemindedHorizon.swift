import SwiftUI

/// Monochrome countryside etching that fades into warm paper over its upper 40%.
struct LMHorizonEtching: View {
    var viewportHeight: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var appeared = false

    private var bandHeight: CGFloat {
        LMHorizonMetrics.height(viewport: max(viewportHeight, 1))
    }

    var body: some View {
        // Clip in a fixed band so scaledToFill cannot paint tree tops above the fade.
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: bandHeight)
            .overlay {
                Image("HorizonEtching")
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity)
                    .frame(height: bandHeight)
                    .clipped()
                    .mask(horizonMask)
                    .overlay(alignment: .top) {
                        LinearGradient(
                            colors: [
                                LMColor.canvas,
                                LMColor.canvas.opacity(0.92),
                                LMColor.canvas.opacity(0)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .frame(height: bandHeight * LMHorizonMetrics.fadeStop)
                        .allowsHitTesting(false)
                    }
            }
            .clipped()
            .compositingGroup()
            .opacity(colorScheme == .dark ? 0.42 : 1)
            .offset(y: appeared || reduceMotion ? 0 : LMMotion.horizonSettleOffset)
            .opacity(appeared || reduceMotion ? 1 : 0)
            .onAppear {
                if reduceMotion {
                    appeared = true
                } else {
                    withAnimation(LMMotion.horizonEntrance) {
                        appeared = true
                    }
                }
            }
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }

    private var horizonMask: some View {
        LinearGradient(
            stops: [
                .init(color: .clear, location: 0),
                .init(color: .black.opacity(0.35), location: LMHorizonMetrics.fadeStop * 0.55),
                .init(color: .black, location: LMHorizonMetrics.fadeStop),
                .init(color: .black, location: 1)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

/// Places the etching on Welcome, empty states, and recap/closure only.
struct LMHorizonScaffold<Content: View>: View {
    var bottomClearance: CGFloat = 0
    @ViewBuilder var content: Content

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .bottom) {
                content
                    .frame(width: proxy.size.width, height: proxy.size.height)
                LMHorizonEtching(viewportHeight: proxy.size.height)
                    .padding(.bottom, bottomClearance)
            }
        }
    }
}

/// Pins the etching to the bottom of the current viewport.
struct LMHorizonBottomOverlay: View {
    var bottomClearance: CGFloat = 0

    var body: some View {
        GeometryReader { proxy in
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                LMHorizonEtching(viewportHeight: proxy.size.height)
                    .padding(.bottom, bottomClearance)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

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
