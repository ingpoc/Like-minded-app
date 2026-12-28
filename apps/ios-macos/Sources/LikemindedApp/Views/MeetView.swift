import LiveKit
import SwiftUI

#if DEBUG
private enum MeetValidationFlags {
    static var allowsEarlyJoin: Bool {
        let args = ProcessInfo.processInfo.arguments
        return args.contains("--likeminded-dev-meet-join") || args.contains("--likeminded-start-video-call")
    }

    static var opensVideoCallDirectly: Bool {
        ProcessInfo.processInfo.arguments.contains("--likeminded-start-video-call")
    }

    static var opensPastMeetDetail: Bool {
        ProcessInfo.processInfo.arguments.contains("--likeminded-start-past-meet-detail")
    }
}
#else
private enum MeetValidationFlags {
    static var allowsEarlyJoin: Bool { false }
    static var opensVideoCallDirectly: Bool { false }
    static var opensPastMeetDetail: Bool { false }
}
#endif

private enum MeetRoute: Hashable {
    case messages
    case chat(SoulmateMatch)
}

struct MeetView: View {
    @EnvironmentObject private var appState: PrototypeAppState
    // Notifications deep-link is owned by RootView (--likeminded-start-notifications).
    // Do not auto-open the Meet sheet from that flag or Done cannot reach the Meet tab.
    @State private var showingNotifications = false
    @State private var showVideoCall = false
    @State private var navigationPath = NavigationPath()
    @Namespace private var meetZoom
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack(path: $navigationPath) {
            ScreenContainer(title: "Meet", subtitle: "This week's table.", trailingHeader: { meetTitleActions }) {
                if let heroMeeting = appState.upcomingMeetings.first {
                    MeetHeroJoinCard(meeting: heroMeeting)
                } else if !appState.isLoadingMeetings {
                    MeetEmptyHeroCard()
                    if appState.pastMeetings.isEmpty {
                        LMEditorialEmptyState(
                            title: "The table is still being set.",
                            message: "RSVP for this weekend and your first room will appear here."
                        )
                    }
                }

                RSVPCard(rsvps: appState.meetingRsvps) { kind, available in
                    Task { await appState.updateMeetingRSVP(kind: kind, available: available) }
                }

                if appState.isLoadingMeetings {
                    ProgressView("Loading meets")
                        .font(PrototypeTypography.metadata)
                        .foregroundStyle(PrototypePalette.subink)
                }

                if let error = appState.meetingError {
                    Text(error)
                        .font(PrototypeTypography.metadata)
                        .foregroundStyle(PrototypePalette.amber)
                }

                if !appState.pastMeetings.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Past recaps")
                            .font(LMType.sectionTitle)
                            .tracking(LMType.sectionTitleTracking)
                            .foregroundStyle(LMColor.inkPrimary)
                        VStack(spacing: 10) {
                            ForEach(appState.pastMeetings) { meeting in
                                NavigationLink(value: meeting) {
                                    PastMeetRow(meeting: meeting)
                                }
                                .buttonStyle(.plain)
                                .matchedTransitionSource(id: meeting.id, in: meetZoom)
                            }
                        }
                    }
                }
            }
            .navigationDestination(for: Meeting.self) { meeting in
                PastMeetDetailView(meeting: meeting) {
                    // Full reset — removeLast alone can no-op if path desyncs with the pushed destination.
                    appState.pendingPastMeetDetail = false
                    navigationPath = NavigationPath()
                }
                .environmentObject(appState)
                .accessibilityIdentifier("past-meet-detail")
                .modifier(LMZoomNavigationModifier(id: meeting.id, namespace: meetZoom, reduceMotion: reduceMotion))
            }
            .navigationDestination(for: MeetRoute.self) { route in
                switch route {
                case .messages:
                    ConversationListView(matches: appState.soulmateMatches)
                        .environmentObject(appState)
                case .chat(let match):
                    ChatView(match: match)
                        .environmentObject(appState)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showingNotifications) {
                NotificationsView()
                    .environmentObject(appState)
                    .presentationDetents([.medium, .large])
            }
            .overlay(alignment: .bottom) {
                if appState.upcomingMeetings.isEmpty && appState.pastMeetings.isEmpty && !appState.isLoadingMeetings {
                    LMHorizonBottomOverlay(bottomClearance: 88)
                }
            }
            .task {
                await appState.fetchMeetings()
                LikemindedAnalytics.shared.track(
                    "Meet Viewed",
                    ["upcoming_meeting_count": appState.upcomingMeetings.count]
                )
                await appState.fetchSoulmateStatus()
                openPendingPastMeetDetailIfNeeded()
                if MeetValidationFlags.opensVideoCallDirectly {
                    if appState.upcomingMeetings.isEmpty {
                        appState.upcomingMeetings = [
                            Meeting(
                                id: "validation-video-call",
                                kind: "community",
                                targetId: "validation",
                                title: "Designing for Belonging",
                                scheduledAt: "2026-05-22T18:30:00Z",
                                hostUserId: "host",
                                hostName: "Priya",
                                groupSize: 6,
                                status: "scheduled",
                                compositionSummary: "A small group meetup",
                                recapNote: nil
                            )
                        ]
                    }
                    showVideoCall = true
                }
            }
            .onChange(of: appState.pendingPastMeetDetail) { _, _ in
                openPendingPastMeetDetailIfNeeded()
            }
            .onChange(of: appState.pastMeetings.count) { _, _ in
                openPendingPastMeetDetailIfNeeded()
            }
            .fullScreenCover(isPresented: $showVideoCall) {
                if let meeting = appState.upcomingMeetings.first {
                    GroupVideoCallView(meeting: meeting)
                        .environmentObject(appState)
                }
            }
        }
    }

    private var meetTitleActions: some View {
        HStack(spacing: 10) {
            Button {
                navigationPath.append(MeetRoute.messages)
            } label: {
                Image(systemName: "bubble.left.and.bubble.right")
                    .font(PrototypeTypography.bodyStrong)
                    .foregroundStyle(PrototypePalette.ink)
                    .frame(width: 42, height: 42)
                    .background(PrototypePalette.surface)
                    .clipShape(Circle())
                    .shadow(color: LikemindedPalette.blackOverlay(alpha: 0.06), radius: 14, y: 8)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel("Messages")
            .accessibilityIdentifier("title-messages")

            Button {
                showingNotifications = true
            } label: {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: "bell")
                        .font(PrototypeTypography.bodyStrong)
                        .foregroundStyle(PrototypePalette.ink)
                        .frame(width: 42, height: 42)
                        .background(PrototypePalette.surface)
                        .clipShape(Circle())
                        .shadow(color: LikemindedPalette.blackOverlay(alpha: 0.06), radius: 14, y: 8)

                    if !appState.notifications.isEmpty {
                        Circle()
                            .fill(PrototypePalette.coral)
                            .frame(width: 9, height: 9)
                            .offset(x: -4, y: 4)
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel("Notifications")
        }
        .accessibilitySortPriority(100)
    }

    private func openPendingPastMeetDetailIfNeeded() {
        guard appState.pendingPastMeetDetail,
              navigationPath.isEmpty,
              let meeting = appState.pastMeetings.first else { return }
        navigationPath.append(meeting)
        appState.pendingPastMeetDetail = false
    }
}

private struct MeetEmptyHeroCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("No meetup yet.")
                .font(LMType.sectionTitle)
                .foregroundStyle(LMColor.inkPrimary)
            Text("Your host is choosing your room.")
                .font(LMType.body)
                .foregroundStyle(LMColor.inkSecondary)
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lmE1Card()
    }
}

private struct MeetHeroJoinCard: View {
    let meeting: Meeting
    @State private var isReserved = false
    @Namespace private var rsvpNamespace

    private var canJoin: Bool {
        if MeetValidationFlags.allowsEarlyJoin { return true }
        return Date() >= (LikemindedDate.parse(meeting.scheduledAt) ?? .distantFuture)
    }

    private var attendeeNames: [String] {
        [meeting.hostName, "Gurusharan Gupta", "Meera Iyer", "Arjun Nair", "Rohan Mehta"]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center, spacing: 12) {
                Text("Upcoming meetup")
                    .font(LMType.eyebrow)
                    .tracking(LMType.eyebrowTracking)
                    .foregroundStyle(LMColor.accent)
                    .textCase(.uppercase)
                    .lineLimit(1)
                    .minimumScaleFactor(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .layoutPriority(1)
                Spacer(minLength: 8)
                Text(LikemindedDate.countdownUntil(meeting.scheduledAt))
                    .font(LMType.metric.monospacedDigit())
                    .tracking(LMType.metricTracking)
                    .foregroundStyle(LMColor.inkPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .contentTransition(.numericText())
            }

            Text(meeting.title)
                .font(LMType.sectionTitle)
                .tracking(LMType.sectionTitleTracking)
                .foregroundStyle(LMColor.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 6) {
                Label(LikemindedDate.meetHeader(meeting.scheduledAt), systemImage: "calendar")
                Label("The Harbor Room, Bangalore", systemImage: "mappin.and.ellipse")
            }
            .font(LMType.secondary)
            .foregroundStyle(LMColor.inkSecondary)

            if !meeting.compositionSummary.isEmpty {
                Text(meeting.compositionSummary)
                    .font(LMType.body)
                    .lineSpacing(LMType.bodyLineSpacing)
                    .foregroundStyle(LMColor.inkPrimary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 10) {
                LMAttendeeStack(names: attendeeNames, extraCount: max(0, meeting.groupSize - 5))
                if isReserved {
                    LMMonogramAvatar(name: "You", size: 28)
                        .matchedGeometryEffect(id: "rsvp-self", in: rsvpNamespace)
                        .transition(.opacity)
                }
                Text("\(meeting.groupSize + (isReserved ? 1 : 0)) going")
                    .font(LMType.label)
                    .foregroundStyle(LMColor.inkSecondary)
                    .contentTransition(.numericText())
            }

            if canJoin {
                NavigationLink {
                    GroupVideoCallView(meeting: meeting)
                } label: {
                    Text("Join video call")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(LMPrimaryButtonStyle())
                .accessibilityLabel("Join video call")
            } else {
                Button {
                    withAnimation(LMMotion.snappy) {
                        isReserved = true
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
                .sensoryFeedback(.success, trigger: isReserved)

                Button("Can't make it") {
                    isReserved = false
                }
                .font(LMType.button)
                .foregroundStyle(LMColor.inkSecondary)
                .frame(maxWidth: .infinity, minHeight: 44)
                .buttonStyle(.plain)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .lmE1Card()
    }
}

private struct RSVPCard: View {
    let rsvps: MeetingRsvps
    let onChange: (String, Bool) -> Void
    @State private var saturdayAvailable = false
    @State private var sundayAvailable = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text("Available this weekend?")
                    .font(LMType.cardTitle)
                    .foregroundStyle(LMColor.inkPrimary)
                Spacer(minLength: 8)
                Text("Closes Fri midnight")
                    .font(LMType.label)
                    .foregroundStyle(LMColor.inkSecondary)
            }

            RSVPRow(
                icon: "calendar",
                tint: LMColor.accent,
                title: "Saturday",
                subtitle: "Community",
                isAvailable: $saturdayAvailable,
                availableLabel: "Saturday Available",
                unavailableLabel: "Saturday unavailable"
            )
            .onChange(of: saturdayAvailable) { _, value in onChange("community", value) }

            RSVPRow(
                icon: "calendar.badge.clock",
                tint: LMColor.accent,
                title: "Sunday",
                subtitle: "Circle",
                isAvailable: $sundayAvailable,
                availableLabel: "Sunday Available",
                unavailableLabel: "Sunday unavailable"
            )
            .onChange(of: sundayAvailable) { _, value in onChange("circle", value) }
        }
        .padding(16)
        .lmE0Card()
        .sensoryFeedback(.success, trigger: saturdayAvailable)
        .sensoryFeedback(.success, trigger: sundayAvailable)
        .onAppear {
            saturdayAvailable = rsvps.community
            sundayAvailable = rsvps.circle
        }
        .onChange(of: rsvps) { _, next in
            saturdayAvailable = next.community
            sundayAvailable = next.circle
        }
    }
}

private struct RSVPRow: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let icon: String
    let tint: Color
    let title: String
    let subtitle: String
    @Binding var isAvailable: Bool
    let availableLabel: String
    let unavailableLabel: String

    var body: some View {
        HStack(spacing: 12) {
            identity
            Spacer(minLength: 8)
            choices
        }
    }

    private var identity: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(LMType.cardTitle)
                    .foregroundStyle(LMColor.inkPrimary)
                Text(subtitle)
                    .font(LMType.label)
                    .foregroundStyle(LMColor.inkSecondary)
            }
        }
    }

    private var choices: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 4) {
                    availableChoice
                    unavailableChoice
                }
            } else {
                HStack(spacing: 0) {
                    availableChoice
                    unavailableChoice
                }
            }
        }
        .padding(3)
        .background(PrototypePalette.rule.opacity(0.55))
        .clipShape(
            RoundedRectangle(
                cornerRadius: dynamicTypeSize.isAccessibilitySize ? 16 : 999,
                style: .continuous
            )
        )
    }

    private var availableChoice: some View {
        RSVPChoice(title: "Available", accessibilityLabel: availableLabel, isSelected: isAvailable) {
            withAnimation(reduceMotion ? nil : .interactive) {
                isAvailable = true
            }
        }
    }

    private var unavailableChoice: some View {
        RSVPChoice(title: "Unavailable", accessibilityLabel: unavailableLabel, isSelected: !isAvailable) {
            withAnimation(reduceMotion ? nil : .interactive) {
                isAvailable = false
            }
        }
    }
}

private struct RSVPChoice: View {
    let title: String
    let accessibilityLabel: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title == "Unavailable" ? "Not" : title)
                .font(LMType.label)
                .foregroundStyle(isSelected ? LMColor.onAccent : LMColor.inkSecondary)
                .padding(.horizontal, 12)
                .frame(minHeight: 32)
                .background(isSelected ? LMColor.accent : Color.clear)
                .clipShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
    }
}

private struct PastMeetRow: View {
    let meeting: Meeting

    var body: some View {
        HStack(spacing: 12) {
            LMMonogramAvatar(name: meeting.hostName, size: 40)

            VStack(alignment: .leading, spacing: 3) {
                Text(meeting.title)
                    .font(LMType.cardTitle)
                    .foregroundStyle(LMColor.inkPrimary)
                Text("\(LikemindedDate.short(meeting.scheduledAt)) · Host \(meeting.hostName)")
                    .font(LMType.secondary)
                    .foregroundStyle(LMColor.inkSecondary)
            }

            Spacer()
            Image(systemName: "chevron.right")
                .font(PrototypeTypography.caption)
                .foregroundStyle(PrototypePalette.muted)
        }
        .padding(14)
        .lmE0Card()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("past-row")
        .accessibilityLabel("Past meet row")
        .accessibilityValue("\(meeting.title), \(LikemindedDate.short(meeting.scheduledAt))")
    }
}

struct PastMeetDetailView: View {
    @EnvironmentObject private var appState: PrototypeAppState
    let meeting: Meeting
    var onBack: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @State private var showingSoulmateSelection = false
    @State private var messageMatch: SoulmateMatch?
    @State private var reflectionNote = ""
    @State private var noteStatus: String?
    @State private var isSavingNote = false

    var body: some View {
        ScreenContainer(title: "Meet recap", subtitle: meeting.title, caption: "You attended on \(formattedDate).") {
            VStack(alignment: .leading, spacing: 16) {
                Text((meeting.recapNote?.isEmpty == false ? meeting.recapNote : nil) ?? "A small table, a real conversation, and people worth seeing again.")
                    .font(LMType.body)
                    .lineSpacing(LMType.bodyLineSpacing)
                    .foregroundStyle(LMColor.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(22)
            .frame(maxWidth: .infinity, alignment: .leading)
            .lmE1Card()

            FeatureCard(title: "Meeting insights", eyebrow: "Summary") {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
                    RecapMetricCell(value: "\(meeting.groupSize)", label: "People attended")
                    RecapMetricCell(value: "\(appState.soulmateMatches.count)", label: "Mutual matches")
                    RecapMetricCell(value: LikemindedDate.short(meeting.scheduledAt), label: "Meet date")
                    RecapMetricCell(value: meeting.kind.capitalized, label: "Room type")
                }

            }

            FeatureCard(title: "Your notes", eyebrow: "Private") {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Add a private note about how this meet felt.")
                        .font(PrototypeTypography.caption)
                        .foregroundStyle(PrototypePalette.subink)

                    TextField("Add a private note...", text: $reflectionNote, axis: .vertical)
                        .font(PrototypeTypography.caption)
                        .textFieldStyle(.roundedBorder)
                        .lineLimit(3...6)
                        .accessibilityLabel("Reflection note field")

                    HStack {
                        Button {
                            Task { await saveNote() }
                        } label: {
                            Label(isSavingNote ? "Saving" : "Save note", systemImage: "checkmark.circle.fill")
                                .font(PrototypeTypography.button)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(PrototypePalette.accent)
                        .disabled(isSavingNote)
                        .accessibilityLabel("Save note")

                        if let noteStatus {
                            Text(noteStatus)
                                .font(PrototypeTypography.metadata)
                                .foregroundStyle(PrototypePalette.subink)
                        }
                    }
                }
            }

            FeatureCard(title: "People you connected with", eyebrow: "Connections") {
                if appState.soulmateMatches.isEmpty {
                    Text("No mutual matches from seeded meetups yet.")
                        .font(PrototypeTypography.body)
                        .foregroundStyle(PrototypePalette.subink)
                } else {
                    VStack(spacing: 10) {
                        ForEach(appState.soulmateMatches) { match in
                            RecapConnectionRow(match: match) {
                                messageMatch = match
                            }
                        }
                    }
                }
            }

            if appState.soulmateEnabled {
                FeatureCard(title: "Did you connect?", eyebrow: "Soulmate") {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Mutual selection only. They won't see your choice until they choose you too.")
                            .font(PrototypeTypography.caption)
                            .foregroundStyle(PrototypePalette.subink)

                        Button {
                            showingSoulmateSelection = true
                        } label: {
                            PrimaryActionButton(title: "Select connections", systemImage: "heart")
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Select connections")
                        .accessibilityIdentifier("recap-select-connections")
                    }
                }
            }
        }
        .navigationTitle("Recap")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaPadding(.bottom, 28)
        .padding(.bottom, 140)
        // Reserve explicit space for the custom action-backed control instead of overlaying content.
        .toolbar(.hidden, for: .navigationBar)
        .prototypeBackNavigation(label: "Back to meet") {
            appState.pendingPastMeetDetail = false
            if let onBack {
                onBack()
            }
            dismiss()
        }
        .likemindedTabBarHidden()
        .overlay(alignment: .bottom) {
            LMHorizonBottomOverlay()
        }
        .sheet(isPresented: $showingSoulmateSelection) {
            SoulmateSelectionDialog(meetingId: meeting.id)
                .environmentObject(appState)
        }
        // Nested NavigationLink under the floating tab bar often no-ops; push via destination instead.
        .navigationDestination(item: $messageMatch) { match in
            ChatView(match: match)
                .environmentObject(appState)
        }
        .task {
            await appState.fetchSoulmateStatus()
        }
        .onAppear {
            reflectionNote = meeting.recapNote ?? ""
        }
    }

    private var formattedDate: String {
        LikemindedDate.full(meeting.scheduledAt)
    }

    private func saveNote() async {
        isSavingNote = true
        await appState.saveMeetingRecapNote(meetingId: meeting.id, note: reflectionNote)
        noteStatus = appState.meetingError == nil ? "Saved" : appState.meetingError
        isSavingNote = false
    }
}

private struct RecapMetricCell: View {
    let value: String
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(LMType.metric.monospacedDigit())
                .foregroundStyle(PrototypePalette.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label)
                .font(PrototypeTypography.metadata)
                .foregroundStyle(PrototypePalette.subink)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct RecapConnectionRow: View {
    let match: SoulmateMatch
    var onMessage: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            LMMonogramAvatar(name: match.name, size: 40)

            VStack(alignment: .leading, spacing: 3) {
                Text(match.name)
                    .font(PrototypeTypography.bodyStrong)
                    .foregroundStyle(PrototypePalette.ink)
                Text(match.meetingDate.map { "Met \(LikemindedDate.short($0))" } ?? "Seeded mutual match")
                    .font(PrototypeTypography.metadata)
                    .foregroundStyle(PrototypePalette.subink)
            }

            Spacer()

            Button(action: onMessage) {
                Text("Message")
                    .font(PrototypeTypography.metadata.weight(.semibold))
                    .foregroundStyle(LikemindedPalette.inverseText)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(PrototypePalette.accent, in: Capsule(style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Message \(match.name)")
            .accessibilityIdentifier("recap-message-match")
        }
        .padding(12)
        .background(PrototypePalette.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(PrototypePalette.rule, lineWidth: 1))
    }
}

struct GroupVideoCallView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var appState: PrototypeAppState
    @StateObject private var liveKitSession = LiveKitMeetSession()
    @State private var showingParticipants = false
    let meeting: Meeting

    private var isLive: Bool {
        liveKitSession.isConnected
    }

    private var participantCount: Int {
        if liveKitSession.isConnected {
            return liveKitSession.remoteParticipants.count + 1
        }
        return max(meeting.groupSize, callParticipants.count)
    }

    private var showsRetry: Bool {
        !liveKitSession.isConnected && (liveKitSession.errorMessage?.isEmpty == false || liveKitSession.isPrototypeFallback)
    }

    private var selfPreviewName: String {
        appState.basicInfo?.name ?? appState.authSession?.fullName ?? "You"
    }

    private var callParticipants: [String] {
        var names = [meeting.hostName]
        if let profileName = appState.basicInfo?.name {
            names.append(profileName)
        }
        names.append(contentsOf: appState.soulmateMatches.map(\.name))
        names.append(contentsOf: ["Priya", "Arjun", "Meera", "Rohan", "Karan", "Neha", "Vikram"])
        return Array(NSOrderedSet(array: names).compactMap { $0 as? String }.prefix(meeting.groupSize))
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text(isLive ? "● Live" : liveKitSession.statusMessage)
                    .font(LMType.label)
                    .foregroundStyle(Color(red: 0.953, green: 0.937, blue: 0.902))
                    .contentTransition(.opacity)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color(red: 0.141, green: 0.192, blue: 0.173))
                    .clipShape(Capsule(style: .continuous))

                Text("\(participantCount) participants")
                    .font(LMType.label)
                    .foregroundStyle(LikemindedPalette.inverseText)
                    .contentTransition(.numericText())

                Spacer()

                Image(systemName: "shield.lefthalf.filled")
                Image(systemName: "ellipsis")
            }
            .foregroundStyle(LikemindedPalette.inverseText)
            .padding(.horizontal, 14)
            .padding(.top, 12)

            ScrollView {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    if liveKitSession.isConnected {
                        VideoTile(
                            name: "You",
                            index: 0,
                            videoTrack: liveKitSession.localVideoTrack,
                            isMuted: liveKitSession.isMuted,
                            isActiveSpeaker: liveKitSession.localIsSpeaking
                        )
                        ForEach(Array(liveKitSession.remoteParticipants.enumerated()), id: \.element.id) { index, participant in
                            VideoTile(
                                name: participant.displayName,
                                index: index + 1,
                                isHost: participant.displayName == meeting.hostName,
                                videoTrack: participant.videoTrack,
                                isMuted: participant.isMuted,
                                isActiveSpeaker: participant.isSpeaking
                            )
                        }
                    } else {
                        ForEach(Array(callParticipants.enumerated()), id: \.offset) { index, name in
                            VideoTile(
                                name: name,
                                index: index,
                                isHost: name == meeting.hostName
                            )
                        }
                    }
                }
                .padding(.horizontal, 10)
                .accessibilityLabel("Participant tiles grid")
                .accessibilityValue("\(participantCount) participants")

                if liveKitSession.isPrototypeFallback {
                    Text("Video room is offline right now — preview mode")
                        .font(LMType.label)
                        .foregroundStyle(Color(red: 0.953, green: 0.937, blue: 0.902))
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                }

                if let errorMessage = liveKitSession.errorMessage, !errorMessage.isEmpty {
                    Text(errorMessage)
                        .font(LMType.label)
                        .foregroundStyle(Color(red: 0.953, green: 0.937, blue: 0.902))
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                }

                if showsRetry {
                    Button("Retry") {
                        Task { await connectToRoom() }
                    }
                    .font(LMType.button)
                    .foregroundStyle(Color(red: 0.953, green: 0.937, blue: 0.902))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color(red: 0.141, green: 0.192, blue: 0.173))
                    .clipShape(Capsule(style: .continuous))
                    .padding(.top, 8)
                    .accessibilityLabel("Retry")
                }
            }

            HStack {
                Spacer()
                VideoTile(
                    name: "You",
                    index: 0,
                    isSelfPreview: true,
                    monogramName: selfPreviewName,
                    videoTrack: liveKitSession.isConnected ? liveKitSession.localVideoTrack : nil,
                    isMuted: liveKitSession.isMuted
                )
                    .frame(width: 96, height: 128)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(LikemindedPalette.whiteOverlay(alpha: 0.35), lineWidth: 2))
                    .accessibilityLabel("You")
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 4)

            HStack(spacing: 22) {
                Button {
                    Task { await liveKitSession.setMuted(!liveKitSession.isMuted) }
                } label: {
                    CallControl(icon: liveKitSession.isMuted ? "mic.slash.fill" : "mic.fill", title: liveKitSession.isMuted ? "Muted" : "Mute")
                }
                .buttonStyle(.plain)
                .accessibilityLabel(liveKitSession.isMuted ? "Unmute microphone" : "Mute microphone")

                Button {
                    Task { await liveKitSession.setCameraEnabled(!liveKitSession.isCameraEnabled) }
                } label: {
                    CallControl(
                        icon: liveKitSession.isCameraEnabled ? "video.fill" : "video.slash.fill",
                        title: liveKitSession.isCameraEnabled ? "Camera" : "Camera off"
                    )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(liveKitSession.isCameraEnabled ? "Turn camera off" : "Turn camera on")

                Button {
                    Task {
                        await liveKitSession.disconnect()
                        dismiss()
                    }
                } label: {
                    CallControl(icon: "phone.down.fill", title: "Leave", isDestructive: true)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Leave meetup")

                Button {
                    showingParticipants = true
                } label: {
                    CallControl(icon: "person.2.fill", title: "Participants")
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Show participants")
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 16)
            .lmFloatingGlass(in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .padding(.bottom, 22)
        }
        .background(LMColor.callCanvas.ignoresSafeArea())
        .sheet(isPresented: $showingParticipants) {
            NavigationStack {
                List {
                    ForEach(liveKitSession.isConnected ? (["You"] + liveKitSession.remoteParticipants.map(\.displayName)) : callParticipants, id: \.self) { participant in
                        HStack(spacing: 12) {
                            Circle()
                                .fill(PrototypePalette.accent.opacity(0.82))
                                .frame(width: 36, height: 36)
                                .overlay(
                                    Text(String(participant.prefix(1)))
                                        .font(LMType.button)
                                        .foregroundStyle(LikemindedPalette.inverseText)
                                )
                            Text(participant)
                            if participant == meeting.hostName {
                                Text("Host")
                                    .font(PrototypeTypography.caption)
                                    .foregroundStyle(PrototypePalette.accent)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(PrototypePalette.accentSoft)
                                    .clipShape(Capsule(style: .continuous))
                            }
                            Spacer()
                            Image(systemName: "mic.fill")
                                .foregroundStyle(PrototypePalette.accent)
                        }
                    }
                }
                .navigationTitle("Participants")
                .navigationBarTitleDisplayMode(.inline)
            }
            .presentationDetents([.medium, .large])
        }
        .task {
            await connectToRoom()
        }
        .onDisappear {
            Task { await liveKitSession.disconnect() }
        }
    }

    private func connectToRoom() async {
        do {
            let token = try await appState.joinMeeting(id: meeting.id)
            await liveKitSession.connect(url: token.url, token: token.token)
        } catch {
            liveKitSession.errorMessage = error.localizedDescription
            await liveKitSession.connect(url: "", token: "")
            liveKitSession.errorMessage = error.localizedDescription
        }
    }
}

private struct VideoTile: View {
    let name: String
    let index: Int
    var isHost = false
    var isSelfPreview = false
    var monogramName: String? = nil
    var videoTrack: VideoTrack? = nil
    var isMuted = false
    var isActiveSpeaker = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            PrototypePalette.accent.opacity(index.isMultiple(of: 2) ? 0.72 : 0.55),
                            LikemindedPalette.whiteOverlay(alpha: index.isMultiple(of: 3) ? 0.18 : 0.10)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .aspectRatio(isSelfPreview ? nil : 0.78, contentMode: .fit)
                .overlay {
                    if let videoTrack {
                        SwiftUIVideoView(videoTrack)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    } else {
                        Text(String((monogramName ?? name).prefix(1)).uppercased())
                            .font(LikemindedTypography.scaled(size: isSelfPreview ? 28 : 52, weight: .semibold, design: .serif, textStyle: .largeTitle))
                            .foregroundStyle(LikemindedPalette.whiteOverlay(alpha: 0.75))
                    }
                }

            if isHost {
                Text("Host")
                    .font(PrototypeTypography.caption)
                    .foregroundStyle(LikemindedPalette.inverseText)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(PrototypePalette.accent)
                    .clipShape(Capsule(style: .continuous))
                    .padding(8)
            }

            VStack {
                Spacer()
                HStack(spacing: 6) {
                    Text(name)
                        .font(PrototypeTypography.caption)
                        .foregroundStyle(LikemindedPalette.inverseText)
                    if isMuted {
                        Image(systemName: "mic.slash.fill")
                            .font(LikemindedTypography.compact.weight(.bold))
                            .foregroundStyle(LikemindedPalette.inverseText)
                    } else if !isSelfPreview {
                        Image(systemName: "cellularbars")
                            .font(LikemindedTypography.compact.weight(.bold))
                            .foregroundStyle(PrototypePalette.success)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(LikemindedPalette.blackOverlay(alpha: 0.30))
                .clipShape(Capsule(style: .continuous))
                .padding(8)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(isActiveSpeaker ? LMColor.accent : Color.clear, lineWidth: 1.5)
        )
        .accessibilityLabel("\(name) video tile")
        .accessibilityValue(isActiveSpeaker ? "Speaking" : "Silent")
    }
}

private struct LMZoomNavigationModifier<ID: Hashable>: ViewModifier {
    let id: ID
    let namespace: Namespace.ID
    let reduceMotion: Bool

    func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else if #available(iOS 18.0, *) {
            content.navigationTransition(.zoom(sourceID: id, in: namespace))
        } else {
            content
        }
    }
}

private struct CallControl: View {
    let icon: String
    let title: String
    var isDestructive = false

    var body: some View {
        VStack(spacing: 7) {
            Image(systemName: icon)
                .font(LikemindedTypography.scaled(size: 18, weight: .bold, design: .default, textStyle: .body))
                .foregroundStyle(LikemindedPalette.inverseText)
                .frame(width: 50, height: 50)
                .background(isDestructive ? LikemindedPalette.clay : LikemindedPalette.whiteOverlay(alpha: 0.16))
                .clipShape(Circle())

            Text(title)
                .font(PrototypeTypography.caption)
                .foregroundStyle(LikemindedPalette.whiteOverlay(alpha: 0.86))
        }
    }
}
