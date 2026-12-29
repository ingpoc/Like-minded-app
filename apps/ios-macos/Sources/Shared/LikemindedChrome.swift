import SwiftUI

/// Liquid Glass / translucent floating chrome. Content cards stay paper.
extension View {
    @ViewBuilder
    func lmFloatingGlass<S: InsettableShape>(in shape: S) -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            self.glassEffect(.regular, in: shape)
        } else {
            self.background(.regularMaterial, in: shape)
        }
    }

    @ViewBuilder
    func lmSidebarGlass() -> some View {
        if #available(iOS 26.0, macOS 26.0, *) {
            self.background {
                Rectangle()
                    .fill(.clear)
                    .glassEffect(.regular, in: Rectangle())
            }
        } else {
            self.background(.ultraThinMaterial)
        }
    }
}

struct LMVoiceWaveform: View {
    var level: Double
    var isActive: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: isActive && !reduceMotion ? 1.0 / 24.0 : 1.0, paused: reduceMotion || !isActive)) { timeline in
            let phase = reduceMotion || !isActive ? 0 : timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                let midY = size.height / 2
                let bars = 28
                let spacing = size.width / CGFloat(bars)
                let amplitude = CGFloat(min(max(level, 0), 1))
                for index in 0..<bars {
                    let wave = reduceMotion || !isActive
                        ? 0.18
                        : (0.22 + 0.78 * abs(sin(phase * 6 + Double(index) * 0.45)))
                    let height = max(3, size.height * CGFloat(wave) * max(amplitude, isActive ? 0.18 : 0.08))
                    let x = CGFloat(index) * spacing + spacing * 0.35
                    let rect = CGRect(x: x, y: midY - height / 2, width: 2.4, height: height)
                    context.fill(
                        Path(roundedRect: rect, cornerRadius: 1.2),
                        with: .color(LMColor.liveClay.opacity(isActive ? 0.92 : 0.35))
                    )
                }
            }
        }
        .frame(height: 36)
        .accessibilityHidden(true)
    }
}

struct LMDelayedReveal<Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ViewBuilder var content: Content
    @State private var visible = false

    var body: some View {
        content
            .opacity(visible || reduceMotion ? 1 : 0)
            .onAppear {
                if reduceMotion {
                    visible = true
                    return
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + LMMotion.soulmateActionsDelay) {
                    withAnimation(LMMotion.reduceMotionCrossfade) {
                        visible = true
                    }
                }
            }
    }
}

struct LMMutualReveal: View {
    let selfName: String
    let matchName: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var settled = false
    @State private var showActions = false
    @State private var hapticTrigger = 0
    var actions: AnyView

    init(selfName: String, matchName: String, @ViewBuilder actions: () -> some View) {
        self.selfName = selfName
        self.matchName = matchName
        self.actions = AnyView(actions())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: settled ? "lock.open" : "lock")
                    .font(LMType.sectionTitle)
                    .foregroundStyle(LMColor.accent)
                    .contentTransition(.symbolEffect(.replace))
                    .accessibilityHidden(true)
                Text("You both chose each other")
                    .font(LMType.cardTitle)
                    .foregroundStyle(LMColor.inkPrimary)
            }

            HStack(spacing: settled ? 10 : 36) {
                LMMonogramAvatar(name: selfName, size: 56)
                    .offset(x: settled || reduceMotion ? 0 : -18)
                LMMonogramAvatar(name: matchName, size: 56)
                    .offset(x: settled || reduceMotion ? 0 : 18)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Mutual match, \(selfName) and \(matchName)")

            actions
                .opacity(showActions || reduceMotion ? 1 : 0)
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: hapticTrigger)
        .onAppear {
            hapticTrigger += 1
            if reduceMotion {
                settled = true
                showActions = true
                return
            }
            withAnimation(LMMotion.ceremonial) {
                settled = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + LMMotion.soulmateActionsDelay) {
                withAnimation(LMMotion.reduceMotionCrossfade) {
                    showActions = true
                }
            }
        }
    }
}
