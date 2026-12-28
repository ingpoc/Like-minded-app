import SwiftUI

/// Shared P0 design system for iOS and macOS.
/// New York is reserved for arrival and identity; SF Pro carries operational UI.

enum LMType {
    static var display: Font { LikemindedTypography.scaled(size: 36, weight: .semibold, design: .serif, textStyle: .largeTitle) }
    static var screenTitle: Font { LikemindedTypography.scaled(size: 28, weight: .semibold, design: .serif, textStyle: .title) }
    static var sectionTitle: Font { LikemindedTypography.scaled(size: 22, weight: .semibold, design: .serif, textStyle: .title2) }
    static var cardTitle: Font { LikemindedTypography.scaled(size: 17, weight: .semibold, design: .default, textStyle: .headline) }
    static var body: Font { LikemindedTypography.scaled(size: 17, weight: .regular, design: .default, textStyle: .body) }
    static var secondary: Font { LikemindedTypography.scaled(size: 15, weight: .regular, design: .default, textStyle: .subheadline) }
    static var button: Font { LikemindedTypography.scaled(size: 16, weight: .semibold, design: .default, textStyle: .callout) }
    static var label: Font { LikemindedTypography.scaled(size: 14, weight: .medium, design: .default, textStyle: .footnote) }
    static var eyebrow: Font { LikemindedTypography.scaled(size: 14, weight: .semibold, design: .default, textStyle: .footnote) }
    static var metric: Font { LikemindedTypography.scaled(size: 24, weight: .semibold, design: .default, textStyle: .title2) }

    static let displayTracking: CGFloat = -0.6
    static let screenTitleTracking: CGFloat = -0.4
    static let sectionTitleTracking: CGFloat = -0.2
    static let cardTitleTracking: CGFloat = -0.1
    static let bodyLineSpacing: CGFloat = 5
    static let secondaryLineSpacing: CGFloat = 4
    static let eyebrowTracking: CGFloat = 1.0
    static let metricTracking: CGFloat = -0.3
    static let metricScaleFloor: CGFloat = 0.6
}

enum LMColor {
    static let canvas = LikemindedPalette.background
    static let surface = LikemindedPalette.surface
    static let surfaceMuted = LikemindedPalette.surfaceMuted
    static let inkPrimary = LikemindedPalette.ink
    static let inkSecondary = LikemindedPalette.subink
    static let inkTertiary = LikemindedPalette.muted
    static let accent = LikemindedPalette.accent
    static let accentPressed = LikemindedPalette.accentDeep
    static let accentTint = LikemindedPalette.accentSoft
    static let hairline = LikemindedPalette.line
    static let liveClay = LikemindedPalette.clay
    static let destructive = LikemindedPalette.destructive
    static let ochre = LikemindedPalette.ochre
    static let callCanvas = LikemindedPalette.callCanvas
    static let onAccent = LikemindedPalette.onAccent
    static let sidebarRail = LikemindedPalette.sidebarRail
}

enum LMRadius {
    static let chip: CGFloat = 12
    static let input: CGFloat = 12
    static let tile: CGFloat = 12
    static let button: CGFloat = 14
    static let card: CGFloat = 20
    static let sheet: CGFloat = 24
}

enum LMElevation {
    static func e0<S: InsettableShape>(_ shape: S) -> some View {
        shape
            .fill(LMColor.surface)
            .overlay(shape.strokeBorder(LMColor.hairline, lineWidth: 1))
    }
}

struct LMPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(LMType.button)
            .foregroundStyle(isEnabled ? LMColor.onAccent : LMColor.inkPrimary)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 42)
            .background(
                isEnabled ? (configuration.isPressed ? LMColor.accentPressed : LMColor.accent) : LMColor.surfaceMuted,
                in: RoundedRectangle(cornerRadius: LMRadius.button, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: LMRadius.button, style: .continuous)
                    .stroke(isEnabled ? Color.clear : LMColor.hairline, lineWidth: 1)
            )
            .opacity(1)
    }
}

struct LMSecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: LMRadius.button, style: .continuous)
        configuration.label
            .font(LMType.button)
            .foregroundStyle(isEnabled ? LMColor.inkPrimary : LMColor.inkSecondary)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 42)
            .background(LMColor.surface, in: shape)
            .overlay(shape.stroke(LMColor.hairline, lineWidth: 1))
    }
}

struct LMChip: View {
    let text: String
    var isSelected = false

    var body: some View {
        Text(text)
            .font(LMType.label)
            .foregroundStyle(isSelected ? LMColor.accent : LMColor.inkPrimary)
            .lineLimit(1)
            .minimumScaleFactor(1)
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, 12)
            .frame(minHeight: 32)
            .background(isSelected ? LMColor.accentTint : LMColor.surfaceMuted, in: RoundedRectangle(cornerRadius: LMRadius.chip, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: LMRadius.chip, style: .continuous)
                    .stroke(LMColor.hairline, lineWidth: 1)
            )
    }
}

/// Editorial monogram used wherever a profile photo is missing.
struct LMMonogramAvatar: View {
    let name: String
    var size: CGFloat = 40

    private static let fills: [UInt32] = [0xDCE6E0, 0xE8DFD3, 0xE5D9D2, 0xD8E0E8]

    var body: some View {
        let initials = Self.initials(from: name)
        Circle()
            .fill(Self.fill(for: name))
            .frame(width: size, height: size)
            .overlay(
                Text(initials)
                    .font(.system(
                        size: max(LikemindedTypography.minimumPointSize, size * 0.36),
                        weight: .semibold,
                        design: .serif
                    ))
                    .foregroundStyle(LMColor.inkPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(1)
            )
            .overlay(Circle().stroke(LMColor.hairline, lineWidth: 1))
            .accessibilityHidden(true)
    }

    static func initials(from name: String) -> String {
        let parts = name.split(whereSeparator: { $0.isWhitespace || $0 == "-" }).prefix(2)
        let letters = parts.compactMap { $0.first.map(String.init) }
        if letters.isEmpty {
            return String(name.prefix(1)).uppercased()
        }
        return letters.joined().uppercased()
    }

    static func fill(for name: String) -> Color {
        let hash = abs(name.unicodeScalars.reduce(0) { $0 &+ Int($1.value) })
        return LikemindedPalette.fixedMonogram(Self.fills[hash % Self.fills.count])
    }
}

struct LMStickyFooter<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(LMColor.hairline)
                .frame(height: 1)
            content
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity)
                .background(LMColor.surface)
        }
    }
}

extension View {
    func lmScreenTitle() -> some View {
        font(LMType.screenTitle)
            .tracking(LMType.screenTitleTracking)
            .foregroundStyle(LMColor.inkPrimary)
    }

    func lmEyebrow() -> some View {
        font(LMType.eyebrow)
            .tracking(LMType.eyebrowTracking)
            .foregroundStyle(LMColor.inkSecondary)
            .textCase(.uppercase)
    }

    func lmE1Card() -> some View {
        background(LMColor.surface, in: RoundedRectangle(cornerRadius: LMRadius.card, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: LMRadius.card, style: .continuous)
                    .stroke(LMColor.hairline, lineWidth: 1)
            )
            .shadow(color: LMColor.inkPrimary.opacity(0.05), radius: 16, y: 6)
    }

    func lmE0Card() -> some View {
        background(LMColor.surface, in: RoundedRectangle(cornerRadius: LMRadius.card, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: LMRadius.card, style: .continuous)
                    .stroke(LMColor.hairline, lineWidth: 1)
            )
    }
}

/// Breathing voice orb used on Welcome and Voice Profile.
struct LMVoiceOrb: View {
    var size: CGFloat = 150
    var isRecording = false
    var audioLevel: Double = 0
    var showsWaveform = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var breathe = false

    var body: some View {
        let fill = isRecording ? LMColor.liveClay : LMColor.accent
        let ringScale = isRecording
            ? LMVoiceMotion.ringScale(level: audioLevel, reduceMotion: reduceMotion)
            : (reduceMotion ? 1 : (breathe ? 1.04 : 1.0))
        VStack(spacing: 12) {
            ZStack {
                if isRecording {
                    Circle()
                        .fill(LMColor.liveClay.opacity(0.22))
                        .frame(width: size + 46, height: size + 46)
                        .blur(radius: 16)
                }
                Circle()
                    .stroke(isRecording ? LMColor.liveClay.opacity(0.70) : LMColor.ochre.opacity(0.55), lineWidth: 2)
                    .frame(width: size + 28, height: size + 28)
                Circle()
                    .stroke(fill.opacity(0.18), lineWidth: 10)
                    .frame(width: size + 14, height: size + 14)
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                fill.opacity(0.92),
                                fill,
                                LMColor.accentPressed
                            ],
                            center: .topLeading,
                            startRadius: 8,
                            endRadius: size * 0.72
                        )
                    )
                    .frame(width: size, height: size)
            }
            .scaleEffect(ringScale)
            .animation(
                reduceMotion ? LMMotion.reduceMotionCrossfade : (isRecording ? LMMotion.snappy : .easeInOut(duration: 4).repeatForever(autoreverses: true)),
                value: isRecording ? audioLevel : (breathe ? 1 : 0)
            )
            if showsWaveform {
                LMVoiceWaveform(level: audioLevel, isActive: isRecording)
                    .frame(width: size + 36)
            }
        }
        .onAppear { breathe = true }
        .accessibilityHidden(true)
    }
}

struct LMVoiceNotePreview: View {
    var durationLabel: String = "0:32"

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "play.fill")
                .font(LMType.label)
                .foregroundStyle(LMColor.accent)
            HStack(alignment: .center, spacing: 3) {
                ForEach(0..<18, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 1, style: .continuous)
                        .fill(LMColor.accent.opacity(0.72))
                        .frame(width: 3, height: CGFloat(8 + (index * 7) % 16))
                }
            }
            Spacer(minLength: 8)
            Text(durationLabel)
                .font(LMType.label.monospacedDigit())
                .foregroundStyle(LMColor.inkSecondary)
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 44)
        .background(LMColor.accentTint, in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Voice note, \(durationLabel)")
    }
}

enum LMAttendeeStackMetrics {
    static let avatarSize: CGFloat = 40
    #if os(macOS)
    /// 20% overlap keeps every macOS Meet initial, including GG, fully unclipped.
    static let overlapRatio: CGFloat = 0.20
    #else
    /// 25% overlap is the open end of the 25–30% range and keeps two 14 pt initials fully visible.
    static let overlapRatio: CGFloat = 0.25
    #endif
    static var spacing: CGFloat { -(avatarSize * overlapRatio) }
    static let ringWidth: CGFloat = 2
    static var visibleSlice: CGFloat { avatarSize + spacing }
}

struct LMAttendeeStack: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let names: [String]
    var extraCount: Int = 0

    private var stackSpacing: CGFloat {
        dynamicTypeSize.isAccessibilitySize ? 6 : LMAttendeeStackMetrics.spacing
    }

    var body: some View {
        HStack(spacing: stackSpacing) {
            ForEach(Array(names.prefix(5).enumerated()), id: \.offset) { _, name in
                LMMonogramAvatar(name: name, size: LMAttendeeStackMetrics.avatarSize)
                    .overlay(Circle().stroke(LMColor.surface, lineWidth: LMAttendeeStackMetrics.ringWidth))
            }
            if extraCount > 0 {
                Text("+\(extraCount)")
                    .font(LMType.label)
                    .foregroundStyle(LMColor.inkPrimary)
                    .frame(width: LMAttendeeStackMetrics.avatarSize, height: LMAttendeeStackMetrics.avatarSize)
                    .background(LMColor.surfaceMuted, in: Circle())
                    .overlay(Circle().stroke(LMColor.surface, lineWidth: LMAttendeeStackMetrics.ringWidth))
            }
        }
        .accessibilityHidden(true)
    }
}

/// Equal-height paired actions. Labels stay one line so Save never wraps taller than Message.
struct LMPairedActionRow<Leading: View, Trailing: View>: View {
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            leading
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            trailing
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct LMPairedSecondaryLabel: View {
    let title: String
    var systemImage: String? = nil

    var body: some View {
        HStack(spacing: 6) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(LMType.button)
            }
            Text(title)
                .font(LMType.button)
                .lineLimit(1)
                .minimumScaleFactor(1)
        }
        .foregroundStyle(LMColor.inkPrimary)
        .frame(maxWidth: .infinity, minHeight: 48)
        .background(LMColor.surface, in: RoundedRectangle(cornerRadius: LMRadius.button, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: LMRadius.button, style: .continuous)
                .stroke(LMColor.hairline, lineWidth: 1)
        )
    }
}

struct LMPairedPrimaryLabel: View {
    let title: String
    var systemImage: String? = nil

    var body: some View {
        HStack(spacing: 6) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(LMType.button)
            }
            Text(title)
                .font(LMType.button)
                .lineLimit(1)
        }
        .foregroundStyle(LMColor.onAccent)
        .frame(maxWidth: .infinity, minHeight: 48)
        .background(LMColor.accent, in: RoundedRectangle(cornerRadius: LMRadius.button, style: .continuous))
    }
}

struct LMChipOverflowRow: View {
    let items: [String]
    var limit: Int = 4

    var body: some View {
        let visible = Array(items.prefix(limit))
        let overflow = max(0, items.count - limit)
        HStack(spacing: 8) {
            ForEach(visible, id: \.self) { item in
                LMChip(text: item)
            }
            if overflow > 0 {
                LMChip(text: "+\(overflow)")
            }
        }
    }
}
