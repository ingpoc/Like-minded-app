import SwiftUI

/// Central motion tokens for native iOS and macOS.
enum LMMotion {
    static let snappyResponse: Double = 0.26
    static let snappyDamping: Double = 0.86
    static let smoothResponse: Double = 0.38
    static let smoothDamping: Double = 0.84
    static let ceremonialResponse: Double = 0.55
    static let ceremonialDamping: Double = 0.88
    static let reduceMotionDuration: Double = 0.18
    static let horizonSettleOffset: CGFloat = 10
    static let horizonFadeDuration: Double = 0.45
    static let macDetailCrossfadeDuration: Double = 0.15
    static let soulmateActionsDelay: Double = 0.12
    static let chatInsertDuration: Double = 0.18

    static var snappy: Animation {
        .spring(response: snappyResponse, dampingFraction: snappyDamping)
    }

    static var smooth: Animation {
        .spring(response: smoothResponse, dampingFraction: smoothDamping)
    }

    static var ceremonial: Animation {
        .spring(response: ceremonialResponse, dampingFraction: ceremonialDamping)
    }

    static var reduceMotionCrossfade: Animation {
        .easeInOut(duration: reduceMotionDuration)
    }

    static var horizonEntrance: Animation {
        .easeOut(duration: horizonFadeDuration)
    }

    static var macDetailCrossfade: Animation {
        .easeInOut(duration: macDetailCrossfadeDuration)
    }

    static var chatInsert: Animation {
        .easeInOut(duration: chatInsertDuration)
    }

    /// Spatial motion becomes a 0.18s opacity crossfade when Reduce Motion is on.
    static func animation(_ spatial: Animation, reduceMotion: Bool) -> Animation {
        reduceMotion ? reduceMotionCrossfade : spatial
    }

    static func optionalAnimation(_ spatial: Animation, reduceMotion: Bool) -> Animation? {
        animation(spatial, reduceMotion: reduceMotion)
    }
}

extension Animation {
    static var snappy: Animation { LMMotion.snappy }
    static var smooth: Animation { LMMotion.smooth }
    static var ceremonial: Animation { LMMotion.ceremonial }
    static var interactive: Animation { LMMotion.smooth }
    static var celebratory: Animation { LMMotion.ceremonial }
}

enum LMHorizonMetrics {
    static let iosMinFraction: CGFloat = 0.16
    static let iosMaxFraction: CGFloat = 0.22
    static let iosPreferredFraction: CGFloat = 0.19
    static let macMinFraction: CGFloat = 0.24
    static let macMaxFraction: CGFloat = 0.30
    static let macPreferredFraction: CGFloat = 0.27
    static let fadeStop: CGFloat = 0.40

    static func height(viewport: CGFloat, isMac: Bool) -> CGFloat {
        let preferred = isMac ? macPreferredFraction : iosPreferredFraction
        let minFraction = isMac ? macMinFraction : iosMinFraction
        let maxFraction = isMac ? macMaxFraction : iosMaxFraction
        let raw = viewport * preferred
        return min(max(raw, viewport * minFraction), viewport * maxFraction)
    }

    static func height(viewport: CGFloat) -> CGFloat {
        #if os(macOS)
        height(viewport: viewport, isMac: true)
        #else
        height(viewport: viewport, isMac: false)
        #endif
    }
}

enum LMVoiceMotion {
    static let ringScaleMin: CGFloat = 1.0
    static let ringScaleMax: CGFloat = 1.08

    static func ringScale(level: Double, reduceMotion: Bool) -> CGFloat {
        guard !reduceMotion else { return ringScaleMin }
        let clamped = min(max(level, 0), 1)
        return ringScaleMin + CGFloat(clamped) * (ringScaleMax - ringScaleMin)
    }
}

extension View {
    /// Spatial transitions collapse to a 0.18s opacity crossfade under Reduce Motion.
    func lmMotion<V: Equatable>(_ spatial: Animation, value: V) -> some View {
        modifier(LMMotionModifier(spatial: spatial, value: value))
    }
}

private struct LMMotionModifier<V: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let spatial: Animation
    let value: V

    func body(content: Content) -> some View {
        content.animation(LMMotion.animation(spatial, reduceMotion: reduceMotion), value: value)
    }
}
