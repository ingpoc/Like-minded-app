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
            .foregroundStyle(isEnabled ? LMColor.onAccent : LMColor.inkSecondary)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 42)
            .background(
                isEnabled ? (configuration.isPressed ? LMColor.accentPressed : LMColor.accent) : LMColor.accentTint,
                in: RoundedRectangle(cornerRadius: LMRadius.button, style: .continuous)
            )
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
                    .font(LikemindedTypography.scaled(
                        size: max(LikemindedTypography.minimumPointSize, size * 0.36),
                        weight: .semibold,
                        design: .serif,
                        textStyle: .body
                    ))
                    .foregroundStyle(LMColor.inkPrimary)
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
}
