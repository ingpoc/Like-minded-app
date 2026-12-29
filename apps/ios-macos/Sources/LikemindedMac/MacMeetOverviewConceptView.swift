import SwiftUI

/// Meet tab — upcoming meetup hero above a balanced past-recaps / weekend RSVP row.
struct MacMeetOverviewConceptView: View {
    @ObservedObject var appState: MacAppState
    var navigate: ((MacPrototypeScreen) -> Void)?

    @State private var isReserved = false
    @State private var selectedRecapMeetingId: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            conceptHeader
            if appState.isSignedIn {
                nextMeetupCard
                HStack(alignment: .top, spacing: 20) {
                    pastMeetupsPanel
                        .frame(maxWidth: .infinity)
                    weekendRSVPPanel
                        .frame(maxWidth: .infinity)
                }
            } else {
                Text("Sign in to see this week's table.")
                    .font(LMType.body)
                    .foregroundStyle(LMColor.inkSecondary)
            }
        }
        .task {
            if appState.isSignedIn {
                await appState.fetchMeetings()
            }
            LikemindedAnalytics.shared.track(
                "Meet Viewed",
                ["upcoming_meeting_count": appState.upcomingMeetings.count]
            )
        }
    }

    private var conceptHeader: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Meet")
                    .font(LMType.eyebrow)
                    .tracking(LMType.eyebrowTracking)
                    .foregroundStyle(LMColor.accent)
                    .textCase(.uppercase)
                Text("This week's table.")
                    .font(LMType.screenTitle)
                    .tracking(LMType.screenTitleTracking)
                    .foregroundStyle(LMColor.inkPrimary)
            }
            Spacer()
            Text("Bangalore")
                .font(LMType.secondary)
                .foregroundStyle(LMColor.inkSecondary)
        }
    }

    @ViewBuilder
    private var nextMeetupCard: some View {
        let meeting = appState.upcomingMeetings.first
        let going = meeting?.groupSize ?? 6
        HStack(alignment: .top, spacing: 24) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Upcoming meetup")
                        .font(LMType.eyebrow)
                        .tracking(LMType.eyebrowTracking)
                        .foregroundStyle(LMColor.accent)
                        .textCase(.uppercase)
                    Spacer()
                    Text(meeting.map { LikemindedDate.countdownUntil($0.scheduledAt) } ?? "Soon")
                        .font(LMType.label)
                        .foregroundStyle(LMColor.inkSecondary)
                }
                Text(meeting?.title ?? "Reflective Builders")
                    .font(LMType.sectionTitle)
                    .tracking(LMType.sectionTitleTracking)
                    .foregroundStyle(LMColor.inkPrimary)
                Label(meeting.map { conceptScheduleLine($0.scheduledAt) } ?? "Sunday · 7:00 – 9:00 PM", systemImage: "calendar")
                    .font(LMType.secondary)
                    .foregroundStyle(LMColor.inkSecondary)
                Label("The Harbor Room, Bangalore", systemImage: "mappin.and.ellipse")
                    .font(LMType.secondary)
                    .foregroundStyle(LMColor.inkSecondary)
                HStack(spacing: 10) {
                    LMAttendeeStack(names: ["Priya Shah", "Gurusharan Gupta", "Meera Iyer", "Arjun Nair"], extraCount: max(0, going - 4))
                    if isReserved {
                        LMMonogramAvatar(name: "You", size: 28)
                    }
                    Text("\(going + (isReserved ? 1 : 0)) going · hosted by \(meeting?.hostName ?? "Priya Shah")")
                        .font(LMType.label)
                        .foregroundStyle(LMColor.inkSecondary)
                        .contentTransition(.numericText())
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(spacing: 10) {
                Button {
                    if Date() >= (LikemindedDate.parse(meeting?.scheduledAt ?? "") ?? .distantFuture) {
                        if let meeting {
                            appState.selectedCallMeetingId = meeting.id
                        }
                        navigate?(.meetVideoCall)
                    } else {
                        withAnimation(LMMotion.snappy) {
                            isReserved = true
                        }
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: isReserved ? "checkmark.circle.fill" : "hand.raised")
                            .symbolEffect(.bounce.up, value: isReserved)
                        Text(isReserved ? "You're in" : "I'm in")
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(LMPrimaryButtonStyle())
                .accessibilityLabel(isReserved ? "You're in" : "I'm in")
                .accessibilityIdentifier("join-meetup")
                .sensoryFeedback(.success, trigger: isReserved)

                Button("Can't make it") { isReserved = false }
                    .font(LMType.button)
                    .foregroundStyle(LMColor.inkSecondary)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .buttonStyle(.plain)

                Text("Video call opens 10 min before")
                    .font(LMType.label)
                    .foregroundStyle(LMColor.inkTertiary)
                    .multilineTextAlignment(.center)
            }
            .frame(width: 220)
        }
        .padding(24)
        .lmE1Card()
    }

    private var pastMeetupsPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Past meetups")
                    .font(LMType.sectionTitle)
                    .foregroundStyle(LMColor.inkPrimary)
                Spacer()
                Button("View all") {}
                    .font(LMType.label)
                    .foregroundStyle(LMColor.accent)
                    .buttonStyle(.plain)
            }

            if appState.pastMeetings.isEmpty {
                Text("No past meetups yet.")
                    .font(LMType.body)
                    .foregroundStyle(LMColor.inkSecondary)
            } else {
                VStack(spacing: 10) {
                    ForEach(appState.pastMeetings.prefix(3)) { meeting in
                        Button {
                            selectedRecapMeetingId = meeting.id
                            navigate?(.meetRecap)
                        } label: {
                            pastMeetConceptRow(meeting)
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("Past meet row")
                        .accessibilityValue(meeting.title)
                    }
                }
            }
        }
        .padding(20)
        .lmE0Card()
    }

    private func pastMeetConceptRow(_ meeting: Meeting) -> some View {
        HStack(spacing: 12) {
            LMMonogramAvatar(name: meeting.title, size: 36)
            VStack(alignment: .leading, spacing: 3) {
                Text(meeting.title)
                    .font(LMType.cardTitle)
                    .foregroundStyle(LMColor.inkPrimary)
                    .lineLimit(1)
                Text("\(LikemindedDate.short(meeting.scheduledAt)) · The Harbor Room, Bangalore")
                    .font(LMType.secondary)
                    .foregroundStyle(LMColor.inkSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            Text("You went")
                .font(LMType.label)
                .foregroundStyle(LMColor.inkSecondary)
        }
        .padding(.vertical, 6)
    }

    private var weekendRSVPPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Available this weekend?")
                .font(LMType.sectionTitle)
                .foregroundStyle(LMColor.inkPrimary)
            Text("RSVP closes Friday midnight")
                .font(LMType.label)
                .foregroundStyle(LMColor.inkSecondary)

            weekendAvailabilityRow(
                day: "Saturday",
                detail: "Community meetup",
                available: appState.meetingRsvps.community,
                kind: "community"
            )
            weekendAvailabilityRow(
                day: "Sunday",
                detail: "Circle meetup",
                available: appState.meetingRsvps.circle,
                kind: "circle"
            )
        }
        .padding(20)
        .lmE0Card()
    }

    private func weekendAvailabilityRow(day: String, detail: String, available: Bool, kind: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(day)
                    .font(LMType.cardTitle)
                    .foregroundStyle(LMColor.inkPrimary)
                Text(detail)
                    .font(LMType.label)
                    .foregroundStyle(LMColor.inkSecondary)
            }
            Spacer()
            Button("Available") {
                Task { await appState.updateMeetingRSVP(kind: kind, available: true) }
            }
            .font(LMType.label)
            .foregroundStyle(available ? LMColor.onAccent : LMColor.inkPrimary)
            .padding(.horizontal, 12)
            .frame(minHeight: 32)
            .background(available ? LMColor.accent : LMColor.surfaceMuted, in: Capsule())
            .buttonStyle(.plain)
            .accessibilityLabel("\(day) Available")

            Button("Not") {
                Task { await appState.updateMeetingRSVP(kind: kind, available: false) }
            }
            .font(LMType.label)
            .foregroundStyle(!available ? LMColor.onAccent : LMColor.inkPrimary)
            .padding(.horizontal, 12)
            .frame(minHeight: 32)
            .background(!available ? LMColor.accent : LMColor.surfaceMuted, in: Capsule())
            .buttonStyle(.plain)
            .accessibilityLabel("\(day) unavailable")
        }
    }

    private func conceptScheduleLine(_ iso: String) -> String {
        guard let date = LikemindedDate.parse(iso) else { return iso }
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, MMM d · h:mm a"
        return formatter.string(from: date)
    }
}
