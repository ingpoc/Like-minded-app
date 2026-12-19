import SwiftUI

struct CircleCard: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let circle: PlacementCircle
    let tone: Int
    var display: (name: String, subtitle: String, tags: [String], members: Int)?

    private var resolved: (name: String, subtitle: String, tags: [String], members: Int) {
        if let display { return display }
        return (circle.name, circle.roomEnergy, Array(circle.themes.prefix(2)), max(circle.membersOnline, 12))
    }

    var body: some View {
        let show = resolved
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(circle.fitLabel)
                    .font(LMType.label)
                    .foregroundStyle(LMColor.accent)
                    .padding(.horizontal, 10)
                    .frame(minHeight: 32)
                    .background(LMColor.accentTint, in: Capsule())
                Spacer()
            }

            Text(show.name)
                .font(LMType.sectionTitle)
                .tracking(LMType.sectionTitleTracking)
                .foregroundStyle(LMColor.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(show.subtitle)
                .font(LMType.secondary)
                .foregroundStyle(LMColor.inkSecondary)
                .lineLimit(2)

            FlowLayout(spacing: 6) {
                ForEach(show.tags.prefix(3), id: \.self) { theme in
                    LMChip(text: theme)
                }
            }

            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 8) {
                    LMAttendeeStack(names: ["Priya Shah", "Gurusharan Gupta", "Meera Iyer"])
                    Text("Bi-weekly · \(show.members) members")
                        .font(LMType.label)
                        .foregroundStyle(LMColor.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                HStack(spacing: 12) {
                    LMAttendeeStack(names: ["Priya Shah", "Gurusharan Gupta", "Meera Iyer"])
                    Spacer(minLength: 8)
                    Text("Bi-weekly · \(show.members) members")
                        .font(LMType.label)
                        .foregroundStyle(LMColor.inkSecondary)
                        .fixedSize(horizontal: true, vertical: false)
                }
            }
        }
        .padding(16)
        .containerRelativeFrame(.horizontal, count: 1, spacing: 10)
        .frame(minHeight: 190, alignment: .leading)
        .background(LMColor.surface, in: RoundedRectangle(cornerRadius: LMRadius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: LMRadius.card, style: .continuous)
                .stroke(LMColor.hairline, lineWidth: 1)
        )
    }
}
