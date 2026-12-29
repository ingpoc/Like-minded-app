import LiveKit
import SwiftUI
#if os(macOS)
import AppKit
#endif

private struct PersistedProfileInterview: Codable {
    let messages: [ProfileInterviewMessage]
    let answers: [String]
    let readyToComplete: Bool
    let draft: String
    let completionAttemptID: String?
}

private enum MacSettingsPane: String, CaseIterable, Identifiable {
    case account
    case privacy
    case notifications
    case soulmate
    case connectedApps
    case appearance
    case language
    case helpSupport
    case howItWorks

    var id: String { rawValue }

    static var sidebarCases: [MacSettingsPane] {
        allCases.filter { $0 != .howItWorks }
    }

    var title: String {
        switch self {
        case .account: "Account"
        case .privacy: "Privacy & safety"
        case .notifications: "Notifications"
        case .soulmate: "Soulmate"
        case .connectedApps: "Connected apps"
        case .appearance: "Appearance"
        case .language: "Language"
        case .helpSupport: "Help & support"
        case .howItWorks: "How Soulmate works"
        }
    }

    var icon: String {
        switch self {
        case .account: "person.circle"
        case .privacy: "shield"
        case .notifications: "bell"
        case .soulmate: "heart.fill"
        case .connectedApps: "square.grid.2x2"
        case .appearance: "sun.max"
        case .language: "globe"
        case .helpSupport: "questionmark.circle"
        case .howItWorks: "heart.text.square"
        }
    }

    static func fromLaunchArgument() -> MacSettingsPane? {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "--mac-settings-pane"),
              args.indices.contains(index + 1) else { return nil }
        return MacSettingsPane(rawValue: args[index + 1])
    }
}

private enum CommunityResourceDetail: String, Identifiable {
    case guidelines
    case prompts
    case essayThread
    case recommendation

    var id: String { rawValue }

    var title: String {
        switch self {
        case .guidelines: "Community guidelines"
        case .prompts: "Conversation prompts"
        case .essayThread: "Best essay thread"
        case .recommendation: "Most saved recommendation"
        }
    }
}

private struct MacSettingsInfoSection: Identifiable {
    let eyebrow: String
    let icon: String
    let title: String
    let bullets: [String]

    var id: String { eyebrow }
}

private enum MacSettingsInfoContent {
    static let soulmatePrivacyNote =
        "Your choices stay private. A connection appears only when both people choose each other."

    static let howSoulmateWorks: [MacSettingsInfoSection] = [
        MacSettingsInfoSection(
            eyebrow: "Opt in",
            icon: "heart",
            title: "Turn Soulmate on",
            bullets: [
                "Enable Soulmate from Settings.",
                "You can turn it off anytime."
            ]
        ),
        MacSettingsInfoSection(
            eyebrow: "Choose after meetups",
            icon: "person.2",
            title: "Private post-meet selection",
            bullets: [
                "After a meetup, privately choose the people you'd like to connect with.",
                "Nothing is shared unless they choose you too."
            ]
        ),
        MacSettingsInfoSection(
            eyebrow: "Chat when mutual",
            icon: "bubble.left.and.bubble.right",
            title: "Mutual matches create chat",
            bullets: [
                "When both people choose each other, a mutual match appears.",
                "You can then open a private message thread."
            ]
        )
    ]

    static let helpFAQ: [MacSettingsInfoSection] = [
        MacSettingsInfoSection(
            eyebrow: "Voice profile",
            icon: "waveform",
            title: "Build your signals",
            bullets: [
                "Complete onboarding, then start the voice interview from Profile.",
                "Retake it when your circle placement feels off."
            ]
        ),
        MacSettingsInfoSection(
            eyebrow: "Meetups",
            icon: "calendar",
            title: "Saturday and Sunday rooms",
            bullets: [
                "Saturday is community-focused; Sunday is circle-focused.",
                "RSVPs and scheduled rooms sync through the backend."
            ]
        ),
        MacSettingsInfoSection(
            eyebrow: "Troubleshooting",
            icon: "wrench.and.screwdriver",
            title: "When data looks stale",
            bullets: [
                "Sign out and sign back in to refresh your profile.",
                "Use Contact support to send a DB-backed tester note."
            ]
        )
    ]
}

struct MacScreenView: View {
    let screen: MacPrototypeScreen
    @ObservedObject var appState: MacAppState
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    var navigate: ((MacPrototypeScreen) -> Void)?
    @State private var showSignOutConfirm = false
    @State private var selectedCommunityId: String?
    @State private var selectedRecapMeetingId: String?
    @State private var communitySearch = ""
    @State private var communityFilter = "All"
    @State private var joinedCommunityIDs: Set<String> = []
    @State private var communityDetailTab = "Upcoming"
    @State private var circleDetailTab = "About"
    @State private var communityDetailStatus: String?
    @State private var memberSearch = ""
    @State private var memberActivityFilter = "All"
    @State private var circleConcernStatus: String?
    @State private var circleConcernDraft = ""
    @State private var isSubmittingCircleConcern = false
    @State private var isSelectingSecondaryCircle = false
    @State private var showCircleOptions = false
    @State private var recapNote = ""
    @State private var recapNoteStatus: String?
    @State private var isSavingRecapNote = false
    @State private var selectedChatMatchId: String?
    @State private var chatSearch = ""
    @State private var chatFilter = "All"
    @State private var readChatMatchIds: Set<String> = []
    @State private var fixtureChatMessages: [String: [ChatMessage]] = [:]
    @State private var notificationStatus: String?
    @State private var notificationFilter = "All"
    @State private var activityFilter = "All"
    @State private var selectedSoulmateMatchId: String?
    @State private var soulmateMatchDetail: SoulmateMatchDetail?
    @State private var isLoadingSoulmateMatchDetail = false
    @State private var soulmateMatchDetailError: String?
    @State private var deferredSoulmateMatchId: String?
    @State private var showAllInterests = false
    @State private var draftProfileName = ""
    @State private var draftProfileCity = ""
    @State private var draftProfileGender: Gender = .preferNotToSay
    @State private var draftProfileDateOfBirth = Calendar.current.date(byAdding: .year, value: -25, to: Date()) ?? Date()
    @State private var draftProfilePincode = ""
    @State private var isSavingProfileBasics = false
    @State private var profileBasicsStatus: String?
    @State private var customInterestDraft = ""
    @State private var isAddingCustomInterest = false
    @State private var newCommunityName = ""
    @State private var newCommunitySummary = ""
    @State private var newCommunityThemes = ""
    @State private var createCommunityStatus: String?
    @State private var isCreatingCommunity = false
    @State private var eventType = "Meetup"
    @State private var eventName = "Saturday Jazz Listening Session"
    @State private var eventDate = "Sat, Jul 5, 2025"
    @State private var eventTime = "7:00 PM"
    @State private var eventLocation = "The Listening Room, Brooklyn, NY"
    @State private var eventDetails = "Join us for a relaxed afternoon of jazz listening and good conversation. We'll explore classic albums, hidden gems, and stories behind the music."
    @State private var eventCoverAdded = false
    @State private var eventTagsAdded = true
    @State private var createEventStatus: String?
    @State private var isCreatingEvent = false
    @State private var showDeleteAccountConfirm = false
    @State private var isDeletingAccount = false
    @State private var deleteAccountError: String?
    @State private var isCallMuted = false
    @State private var callSidePanel = "Participants"
    @State private var selectedPrivacyPolicySection = 0
    @State private var showPlacementConcernDetails = false
    @State private var selectedSettingsPane: MacSettingsPane = MacScreenView.initialSettingsPane()
    @AppStorage("likeminded.appearance") private var appearancePreference = "system"
    @State private var profileOnboardingStep = Self.initialProfileOnboardingStep()
    @State private var shouldHoldProfileInterviewStep = Self.initialProfileOnboardingStep() == 2

    private static func initialProfileOnboardingStep() -> Int {
        #if DEBUG
        if let forced = forcedProfileOnboardingStep() {
            return forced
        }
        if ProcessInfo.processInfo.arguments.contains("--likeminded-dev-profile-empty") {
            return 2
        }
        #endif
        return 1
    }

    private static func forcedProfileOnboardingStep() -> Int? {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "--likeminded-profile-onboarding-step"),
              args.indices.contains(index + 1),
              let step = Int(args[index + 1]),
              (1...3).contains(step) else {
            return nil
        }
        return step
        #else
        return nil
        #endif
    }
    @State private var soulmatePrefsStatus: String?
    @State private var isSavingSoulmatePrefs = false
    @State private var supportNote = ""
    @State private var isSendingSupport = false
    @State private var supportStatus: String?
    @State private var showCommunityOptions = false
    @State private var communityResourceDetail: CommunityResourceDetail?
    @State private var appleSignInController = AppleSignInController()
    @StateObject private var liveKitSession = LiveKitMeetSession()
    @State private var showChatCallSheet = false
    @State private var showChatConversationInfo = false
    @State private var chatCallMode = "voice"
    @State private var chatActionStatus: String?
    @State private var voiceReflectionDraft = ""
    @State private var voiceReflectionAnswers: [String] = []
    @State private var profileInterviewMessages: [ProfileInterviewMessage] = []
    @State private var profileInterviewReady = false
    @State private var profileCompletionAttemptID = UUID().uuidString
    @State private var voiceReflectionStatus: String?
    @State private var isSavingVoiceReflection = false
    @State private var draftOnboardingInterests: Set<String> = []

    private let onboardingInterestOptions = ["Jazz", "Books", "Design", "Travel", "Coffee", "Writing", "Mindfulness"]

    private var profileAIIsActive: Bool {
        isSavingVoiceReflection || appState.realtimeStatus == RealtimeVoicePhase.speaking.rawValue
    }

    private var profileVoiceIsActive: Bool {
        [RealtimeVoicePhase.connecting, .streaming, .speaking, .stopping]
            .map(\.rawValue)
            .contains(appState.realtimeStatus)
    }

    private var profileVoiceStatusLabel: String {
        switch appState.realtimeStatus {
        case RealtimeVoicePhase.connecting.rawValue: "Connecting…"
        case RealtimeVoicePhase.streaming.rawValue: "Listening now"
        case RealtimeVoicePhase.speaking.rawValue: "AI is responding"
        case RealtimeVoicePhase.stopping.rawValue: "Saving your profile…"
        case RealtimeVoicePhase.failed.rawValue: "Voice needs attention"
        case RealtimeVoicePhase.stopped.rawValue: "Voice profile captured"
        default: "Ready for voice"
        }
    }

    var body: some View {
        Group {
            if screen == .welcome {
                content
            } else if screen == .chat || screen == .messages || screen == .circleDetail || screen == .communityDetail || screen == .communityMembers || screen == .createEvent || screen == .createCommunity || screen == .meetVideoCall || screen == .meetOverview || screen == .meetRecap || screen == .circlesRoom || screen == .profileOnboarding || screen == .notifications || screen == .profileEdit || screen == .soulmateDiscover || screen == .soulmateOverview || screen == .soulmateDetail || screen == .settingsSoulmate {
                content
            } else if screen == .myProfile || screen == .profileSignals {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(dynamicTitle)
                            .font(MacType.title)
                            .foregroundStyle(MacPalette.ink)
                        Spacer(minLength: 8)
                        Text(subtitleText)
                            .font(MacType.small)
                            .foregroundStyle(MacPalette.muted)
                            .frame(maxWidth: 340, alignment: .trailing)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    content
                }
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    header
                    content
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onAppear {
            switch screen {
            case .welcome:
                LikemindedAnalytics.shared.track("Welcome Viewed")
            case .settingsSoulmate:
                LikemindedAnalytics.shared.track("Settings Viewed")
            default:
                break
            }
        }
        .onChange(of: profileOnboardingStep) { _, step in
            if step == 2 {
                appState.markVoiceProfileStarted(mode: "written_reflection")
            }
        }
        // Keep membership AX in sync on every screen (detail deep-link never mounts browse).
        .onReceive(appState.$joinedCommunities) { joinedCommunities in
            joinedCommunityIDs = Set(joinedCommunities.map(\.id))
        }
        .task(id: screen) {
            if screen == .communityDetail || screen == .communitiesBrowse || screen == .communityMembers {
                if appState.joinedCommunities.isEmpty && appState.communities.isEmpty {
                    await appState.fetchCommunities()
                }
                joinedCommunityIDs = Set(appState.joinedCommunities.map(\.id))
            }
        }
    }

    @ViewBuilder
    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 8) {
                Text(screen.eyebrow.uppercased())
                    .font(MacType.eyebrow)
                    .foregroundStyle(MacPalette.accent)
                Text(dynamicTitle)
                    .font(MacType.title)
                    .foregroundStyle(MacPalette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(subtitleText)
                    .font(MacType.body)
                    .foregroundStyle(MacPalette.muted)
                    .frame(maxWidth: 600, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
        }
    }

    private var subtitleText: String {
        if screen == .meetRecap, let meeting = currentRecapMeeting {
            return "You attended \(meeting.title) on \(LikemindedDate.full(meeting.scheduledAt))."
        }
        if screen == .circleDetail, let circle = appState.circleDetail {
            return circle.placementReason
        }
        guard screen == .meetOverview, appState.isSignedIn else { return screen.subtitle }
        if let first = appState.profileFirstName {
            return "Good evening, \(first) 👋"
        }
        return "Your next room is ready."
    }

    private var dynamicTitle: String {
        switch screen {
        case .communityDetail, .communityMembers:
            return selectedCommunity?.name ?? screen.title
        case .circleDetail:
            return appState.circleDetail?.name ?? screen.title
        case .soulmateDetail:
            return screen.title
        default:
            return screen.title
        }
    }

    private var selectedCommunity: Community? {
        let communities = appState.joinedCommunities + appState.communities
        if let selectedCommunityId, let community = communities.first(where: { $0.id == selectedCommunityId }) {
            return community
        }
        return appState.joinedCommunities.first ?? appState.communities.first
    }

    private var profileInfo: BasicInfo? {
        appState.profile?.basicInfo
    }

    private var profileInterests: [Interest] {
        appState.profile?.interests ?? []
    }

    private var currentRecapMeeting: Meeting? {
        if let selectedRecapMeetingId,
           let meeting = (appState.pastMeetings + appState.upcomingMeetings).first(where: { $0.id == selectedRecapMeetingId }) {
            return meeting
        }
        return appState.pastMeetings.first ?? appState.upcomingMeetings.first
    }

    private func displayMemberCount(for circle: PlacementCircle) -> Int {
        if circle.membersCount > 0 { return circle.membersCount }
        if let detailed = appState.circleDetail, detailed.id == circle.id, detailed.membersCount > 0 {
            return detailed.membersCount
        }
        if let catalog = appState.circles.first(where: { $0.id == circle.id }), catalog.membersCount > 0 {
            return catalog.membersCount
        }
        return 0
    }

    @ViewBuilder
    private var content: some View {
        switch screen {
        case .welcome: welcome
        case .meetOverview:
            MacMeetOverviewConceptView(appState: appState, navigate: navigate)
        case .circlesRoom:
            MacCirclesRoomView(appState: appState, navigate: navigate)
        case .profileEdit: profileEdit
        case .chat: chat(title: "Messages", compact: false)
        case .communitiesBrowse: communitiesBrowse
        case .communityDetail: communityDetail(memberMode: false)
        case .meetRecap: meetRecap
        case .meetVideoCall: meetVideoCall
        case .myProfile: myProfile(editing: false)
        case .soulmateOverview, .soulmateDiscover: soulmateDiscover
        case .soulmateDetail: soulmateDetail
        case .communityMembers: communityMembers
        case .createEvent: createEvent
        case .messages: chat(title: "Messages", compact: true)
        case .notifications: notifications
        case .profileOnboarding: profileOnboarding
        case .profileSignals: profileSignals
        case .circleDetail: communityDetail(memberMode: true)
        case .settingsSoulmate: settingsSoulmate
        case .createCommunity: createCommunity
        }
    }

    private var appearanceThemePicker: some View {
        // Size each segment to its full caption so “Match system” is not clipped (UI-15).
        HStack(spacing: 0) {
            ForEach(
                [("system", "Match system"), ("light", "Light"), ("dark", "Dark")],
                id: \.0
            ) { value, title in
                let selected = appearancePreference == value
                Button {
                    appearancePreference = value
                } label: {
                    Text(title)
                        .font(MacType.small.weight(.semibold))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: true)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .foregroundStyle(selected ? MacPalette.onAccent : MacPalette.ink)
                        .background(selected ? MacPalette.accent : Color.clear, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(title)
                .accessibilityAddTraits(selected ? [.isButton, .isSelected] : .isButton)
                .accessibilityIdentifier("appearance-\(value)")
            }
        }
        .padding(3)
        .background(MacPalette.surface, in: Capsule())
        .overlay(Capsule().stroke(MacPalette.line, lineWidth: 1))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Theme")
    }

    // MARK: - 1. welcome

    private var welcome: some View {
        VStack(spacing: 0) {
            MacScrollCanvas(centerContentWhenFits: true) {
                VStack(spacing: 8) {
                    Text("Likeminded")
                        .font(LMType.sectionTitle)
                        .foregroundStyle(LMColor.accent)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    LMVoiceOrb(size: 96)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("When you meet,\nit matters.")
                            .font(LMType.display)
                            .tracking(LMType.displayTracking)
                            .lineSpacing(4)
                            .foregroundStyle(LMColor.inkPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("Start with a two-minute voice profile. Just talk. Nothing is shared without your say.")
                            .font(LMType.body)
                            .lineSpacing(LMType.bodyLineSpacing)
                            .foregroundStyle(LMColor.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    AuthAppleSignInButton(isAuthenticating: appState.isAuthenticating, isActiveProvider: appState.activeAuthProvider == "apple") {
                        Task { await appState.signInWithApple(using: appleSignInController) }
                    }

                    SocialAuthButtonsView(
                        isAuthenticating: appState.isAuthenticating,
                        activeAuthProvider: appState.activeAuthProvider,
                        titleColor: LMColor.inkPrimary,
                        borderColor: LMColor.hairline,
                        onGoogleSignIn: { Task { await appState.signInWithGoogle() } },
                        onMetaMaskSignIn: { Task { await appState.signInWithWallet(.metamask) } },
                        onSolflareSignIn: { Task { await appState.signInWithWallet(.solflare) } }
                    )
                    if appState.isAuthenticating, appState.activeAuthProvider == "apple" {
                        ProgressView("Signing in")
                            .font(LMType.secondary)
                            .foregroundStyle(LMColor.inkSecondary)
                    }

                    if let authError = appState.authError {
                        Text(authError)
                            .font(LMType.secondary)
                            .foregroundStyle(LMColor.destructive)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(width: 460, alignment: .top)
                .frame(maxWidth: .infinity)
                .padding(.top, 20)
                .padding(.bottom, 8)
            }
            .background(LMColor.canvas)

            AuthTermsFooter(
                accent: LMColor.accent,
                muted: LMColor.inkPrimary
            )
            .accessibilityIdentifier("auth-terms-footer")
            .frame(width: 460)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(LMColor.canvas)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LMColor.canvas)
    }

    // MARK: - 2. meetOverview

    private var meetOverview: some View {
        // Legacy plate (unused — production uses MacMeetOverviewConceptView).
        // Notifications live in MacRootView shell overlay only (concept parity).
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 24) {
                if appState.isSignedIn {
                    if let meeting = appState.upcomingMeetings.first {
                        heroCard(meeting)
                            .frame(minWidth: 560)
                    } else {
                        emptyMeetupCard
                            .frame(minWidth: 560)
                    }
                    availabilityPanel
                } else {
                    MacPanel {
                        Text("Sign in to see your meetups")
                            .font(MacType.body)
                            .foregroundStyle(MacPalette.muted)
                    }
                    .frame(height: 250)
                }
            }
            MacPanel(title: "Past meetups") {
                pastMeets
            }
        }
        .task {
            if appState.isSignedIn {
                await appState.refreshProfileDisplay()
                await appState.fetchMeetings()
            }
        }
    }

    private var emptyMeetupCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: "calendar.badge.clock")
                    .font(LikemindedTypography.title2)
                    .foregroundStyle(LikemindedPalette.whiteOverlay(alpha: 0.75))
                Spacer()
            }
            Text("No upcoming meetups")
                .font(MacType.section)
                .foregroundStyle(LikemindedPalette.inverseText)
            Text("RSVP for this weekend to get scheduled.")
                .font(MacType.body)
                .foregroundStyle(LikemindedPalette.whiteOverlay(alpha: 0.8))
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MacPalette.accentDeep, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(MacPalette.coverBorder, lineWidth: 1))
        .frame(height: 250)
    }

    private func heroCard(_ meeting: Meeting) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Upcoming meetup")
                        .font(MacType.small.weight(.semibold))
                        .foregroundStyle(LikemindedPalette.whiteOverlay(alpha: 0.85))
                    Text(LikemindedDate.meetHeader(meeting.scheduledAt))
                        .font(MacType.eyebrow)
                        .foregroundStyle(LikemindedPalette.whiteOverlay(alpha: 0.9))
                }
                Spacer(minLength: 12)
                Text(LikemindedDate.countdownUntil(meeting.scheduledAt))
                    .font(MacType.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(MacPalette.accent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(MacPalette.surfaceTranslucent, in: Capsule())
                    .contentTransition(.numericText())
            }
            Text(meeting.title)
                .font(MacType.coverTitle)
                .foregroundStyle(LikemindedPalette.inverseText)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 8) {
                Label("Host: \(meeting.hostName)", systemImage: "person.circle")
                Label("\(meeting.groupSize) participants", systemImage: "person.2")
                if !meeting.compositionSummary.isEmpty {
                    Label(meeting.compositionSummary, systemImage: "person.3")
                }
            }
            .font(MacType.body)
            .foregroundStyle(LikemindedPalette.whiteOverlay(alpha: 0.88))
            Spacer(minLength: 4)
            Button("Join video call") {
                appState.selectedCallMeetingId = meeting.id
                navigate?(.meetVideoCall)
            }
            .frame(maxWidth: .infinity)
            .buttonStyle(MacPrimaryButtonStyle())
            .accessibilityLabel("Join video call")
            .accessibilityIdentifier("join-meetup")
            .accessibilityAddTraits(.isButton)
        }
        .padding(24)
        .frame(maxWidth: .infinity, minHeight: 280, alignment: .leading)
        .background(
            LinearGradient(
                colors: [MacPalette.coverForestLight, MacPalette.coverForest],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(MacPalette.coverPill, lineWidth: 1))
    }

    // MARK: - 21. meetVideoCall

    private var meetVideoCall: some View {
        let meeting = activeCallMeeting
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(meeting?.title ?? "Sunday Circle Meetup")
                        .font(MacType.section)
                        .foregroundStyle(Color(red: 0.953, green: 0.937, blue: 0.902))
                    Text(meeting.map { LikemindedDate.full($0.scheduledAt) } ?? "Today - 7:00 PM - 8:00 PM")
                        .font(MacType.body)
                        .foregroundStyle(Color(red: 0.765, green: 0.804, blue: 0.784))
                }
                Spacer()
                callStatus(
                    icon: liveKitSession.isConnected ? "dot.radiowaves.left.and.right" : "video.fill",
                    title: liveKitSession.statusMessage,
                    detail: liveKitSession.isPrototypeFallback ? "Using preview tiles" : (liveKitSession.isCameraEnabled ? "Your camera is on" : "Your camera is off")
                )
                callStatus(icon: "person.2", title: "\(liveParticipantCount(for: meeting)) participants", detail: nil)
            }
            .padding(.bottom, 6)

            if liveKitSession.isPrototypeFallback {
                Text("Video room is offline right now — preview mode")
                    .font(MacType.small)
                    .foregroundStyle(Color(red: 0.953, green: 0.937, blue: 0.902))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color(red: 0.141, green: 0.192, blue: 0.173), in: Capsule())
                    .padding(.bottom, 6)
            }

            if let errorMessage = liveKitSession.errorMessage, !errorMessage.isEmpty {
                Text(errorMessage)
                    .font(MacType.small)
                    .foregroundStyle(Color(red: 0.953, green: 0.937, blue: 0.902))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color(red: 0.141, green: 0.192, blue: 0.173), in: Capsule())
                    .padding(.bottom, 6)
            }

            if !liveKitSession.isConnected, liveKitSession.errorMessage != nil || liveKitSession.isPrototypeFallback {
                Button("Retry") {
                    Task { await connectLiveKitIfNeeded(for: meeting) }
                }
                .buttonStyle(.bordered)
                .foregroundStyle(Color(red: 0.953, green: 0.937, blue: 0.902))
                .tint(Color(red: 0.953, green: 0.937, blue: 0.902))
                .accessibilityLabel("Retry")
                .padding(.bottom, 6)
            }

            HStack(alignment: .top, spacing: 20) {
                VStack(spacing: 8) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 2), spacing: 10) {
                        ForEach(Array(callTiles.prefix(4).enumerated()), id: \.offset) { _, tile in
                            callTile(tile.name, videoTrack: tile.videoTrack, isMuted: tile.isMuted, isActiveSpeaker: tile.isSpeaking)
                        }
                    }
                }
                .frame(maxWidth: .infinity)

                VStack(spacing: 8) {
                    MacPanel(compact: true) {
                        HStack(spacing: 12) {
                            ForEach(["Participants", "Agenda"], id: \.self) { panel in
                                Button(panel) { callSidePanel = panel }
                                    .font(MacType.button)
                                    .foregroundStyle(callSidePanel == panel ? MacPalette.accent : MacPalette.muted)
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(panel)
                                    .accessibilityAddTraits(.isButton)
                                    .accessibilityIdentifier(panel == "Agenda" ? "call-agenda-tab" : "call-participants-tab")
                                    .accessibilityValue(callSidePanel == panel ? "Selected" : "Not selected")
                            }
                        }
                        Divider()
                        if callSidePanel == "Participants" {
                            let visible = Array(callParticipants.prefix(7))
                            let overflow = max(0, callParticipants.count - visible.count)
                            ForEach(visible, id: \.self) { participant in
                                HStack(spacing: 10) {
                                    MacAvatar(initials: String(participant.prefix(1)), size: 28)
                                    Text(participant)
                                    if participant == meeting?.hostName {
                                        MacPill(text: "Host", isSelected: true)
                                    }
                                    Spacer()
                                    Image(systemName: participantIsMuted(participant) ? "mic.slash.fill" : "mic.fill")
                                        .foregroundStyle(MacPalette.accent)
                                }
                                .font(MacType.body)
                                .accessibilityLabel(participantIsMuted(participant) ? "\(participant) microphone off" : "\(participant) microphone on")
                            }
                            if overflow > 0 {
                                HStack(spacing: 8) {
                                    HStack(spacing: -8) {
                                        ForEach(Array(callParticipants.dropFirst(visible.count).prefix(3)), id: \.self) { name in
                                            MacAvatar(initials: String(name.prefix(1)), size: 24)
                                                .overlay(Circle().stroke(MacPalette.surface, lineWidth: 2))
                                        }
                                    }
                                    Text("+\(overflow) more")
                                        .font(MacType.small)
                                        .foregroundStyle(MacPalette.muted)
                                    Spacer()
                                }
                                .accessibilityLabel("\(overflow) more participants")
                            }
                        } else {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Opening check-in")
                                Text("Share one useful signal")
                                Text("Pick one follow-up")
                            }
                            .font(MacType.body)
                        }
                    }
                    MacPanel(compact: true) {
                        Label("A safe, respectful space", systemImage: "shield.checkered")
                            .font(MacType.button)
                        Text("Be present, be kind, and listen with an open heart.")
                            .font(MacType.small)
                            .foregroundStyle(LMColor.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .lineLimit(3)
                    }
                }
                .frame(width: 300)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            callControls
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(LMColor.callCanvas)
        .task(id: activeCallMeeting?.id) {
            if appState.upcomingMeetings.isEmpty {
                await appState.fetchMeetings()
            }
            await connectLiveKitIfNeeded(for: activeCallMeeting)
        }
        .onDisappear {
            Task { await liveKitSession.disconnect() }
        }
    }

    private var activeCallMeeting: Meeting? {
        let meetings = appState.upcomingMeetings + appState.pastMeetings
        if let selectedId = appState.selectedCallMeetingId,
           let selected = meetings.first(where: { $0.id == selectedId }) {
            return selected
        }

        let args = ProcessInfo.processInfo.arguments
        if let flagIndex = args.firstIndex(of: "--likeminded-meeting-id"),
           args.indices.contains(flagIndex + 1) {
            let meetingId = args[flagIndex + 1]
            if let selected = meetings.first(where: { $0.id == meetingId }) {
                return selected
            }
        }

        // Deep-link / validation opens the call without a tap; use the same upcoming
        // meeting the Meet hero presents rather than a schedule heuristic.
        return appState.upcomingMeetings.first
    }

    private func connectLiveKitIfNeeded(for meeting: Meeting?) async {
        guard let meeting else { return }
        do {
            let join = try await appState.joinMeeting(id: meeting.id)
            await liveKitSession.connect(url: join.url, token: join.token)
        } catch {
            liveKitSession.errorMessage = error.localizedDescription
            await liveKitSession.connect(url: "", token: "")
            liveKitSession.errorMessage = error.localizedDescription
        }
    }

    private func liveParticipantCount(for meeting: Meeting?) -> Int {
        if liveKitSession.isConnected {
            return liveKitSession.remoteParticipants.count + 1
        }
        return meeting?.groupSize ?? callParticipants.count
    }

    private var callParticipants: [String] {
        if liveKitSession.isConnected {
            let selfName = appState.profile?.basicInfo?.name ?? "You"
            return [selfName] + liveKitSession.remoteParticipants.map(\.displayName)
        }
        var names = [activeCallMeeting?.hostName, appState.profile?.basicInfo?.name]
            .compactMap { $0 }
        names.append(contentsOf: appState.soulmateMatches.map(\.name))
        names.append(contentsOf: ["Arjun", "Meera", "Rohan", "Karan", "Neha"])
        return Array(NSOrderedSet(array: names).compactMap { $0 as? String }.prefix(8))
    }

    private var callTiles: [(name: String, videoTrack: VideoTrack?, isMuted: Bool, isSpeaking: Bool)] {
        if liveKitSession.isConnected {
            let selfName = appState.profile?.basicInfo?.name ?? "You"
            var tiles: [(name: String, videoTrack: VideoTrack?, isMuted: Bool, isSpeaking: Bool)] = [
                (selfName, liveKitSession.localVideoTrack, liveKitSession.isMuted, liveKitSession.localIsSpeaking)
            ]
            tiles.append(contentsOf: liveKitSession.remoteParticipants.map {
                ($0.displayName, $0.videoTrack, $0.isMuted, $0.isSpeaking)
            })
            return tiles
        }
        return callParticipants.map { ($0, nil, false, false) }
    }

    private func participantIsMuted(_ name: String) -> Bool {
        guard liveKitSession.isConnected else { return false }
        let selfName = appState.profile?.basicInfo?.name ?? "You"
        if name == selfName || name == "You" {
            return liveKitSession.isMuted
        }
        return liveKitSession.remoteParticipants.first(where: { $0.displayName == name })?.isMuted ?? false
    }

    private func callTile(_ name: String, videoTrack: VideoTrack? = nil, isMuted: Bool = false, isActiveSpeaker: Bool = false) -> some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: [MacPalette.coverSage, MacPalette.coverForestLight], startPoint: .topLeading, endPoint: .bottomTrailing)
            if let videoTrack {
                SwiftUIVideoView(videoTrack)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                Text(String(name.prefix(1)))
                    .font(LMType.display)
                    .foregroundStyle(LikemindedPalette.whiteOverlay(alpha: 0.75))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            Label(name, systemImage: isMuted ? "mic.slash.fill" : "cellularbars")
                .font(MacType.button)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(MacPalette.photoScrim, in: Capsule())
                .foregroundStyle(LikemindedPalette.inverseText)
                .padding(12)
        }
        .frame(height: 176)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(isActiveSpeaker ? LMColor.accent : Color.clear, lineWidth: 1.5)
        )
        .accessibilityLabel("\(name) video tile")
        .accessibilityValue(isActiveSpeaker ? "Speaking" : "Silent")
    }

    private var callControls: some View {
        HStack(spacing: 22) {
            Button("Chat") { navigate?(.messages) }
                .buttonStyle(.bordered)
                .foregroundStyle(Color(red: 0.765, green: 0.804, blue: 0.784))
                .tint(Color(red: 0.765, green: 0.804, blue: 0.784))
                // Keep title + label aligned so CUA list-buttons / click-label both resolve.
                .accessibilityLabel("Chat")
                .accessibilityHint("Open call chat")
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("call-chat-shortcut")
            Button("Participants") { callSidePanel = "Participants" }
                .buttonStyle(.bordered)
                .foregroundStyle(Color(red: 0.765, green: 0.804, blue: 0.784))
                .tint(Color(red: 0.765, green: 0.804, blue: 0.784))
                .accessibilityLabel("Participants")
                .accessibilityHint("Show call participants")
                .accessibilityAddTraits(.isButton)
            Button {
                Task { await liveKitSession.setMuted(!liveKitSession.isMuted) }
            } label: {
                Label(liveKitSession.isMuted ? "Unmute mic" : "Mute mic", systemImage: liveKitSession.isMuted ? "mic.slash.fill" : "mic.fill")
                    .labelStyle(.iconOnly)
                    .frame(width: 56, height: 56)
                    .background(MacPalette.accent, in: Circle())
                    .foregroundStyle(MacPalette.onAccent)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(liveKitSession.isMuted ? "Unmute microphone" : "Mute microphone")
            .accessibilityValue(liveKitSession.isMuted ? "Muted" : "Unmuted")
            Button {
                Task { await liveKitSession.setCameraEnabled(!liveKitSession.isCameraEnabled) }
            } label: {
                Label(liveKitSession.isCameraEnabled ? "Turn camera off" : "Turn camera on", systemImage: liveKitSession.isCameraEnabled ? "video.fill" : "video.slash.fill")
                    .labelStyle(.iconOnly)
                    .frame(width: 56, height: 56)
                    .background(MacPalette.accent, in: Circle())
                    .foregroundStyle(MacPalette.onAccent)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(liveKitSession.isCameraEnabled ? "Turn camera off" : "Turn camera on")
            .accessibilityValue(liveKitSession.isCameraEnabled ? "Camera on" : "Camera off")
            Label(liveKitSession.isConnected ? "LiveKit connected" : "Preview room", systemImage: "cellularbars")
                .font(MacType.button)
                .foregroundStyle(Color(red: 0.953, green: 0.937, blue: 0.902))
            Button("Leave") {
                Task {
                    await liveKitSession.disconnect()
                    navigate?(.meetOverview)
                }
            }
                .buttonStyle(.borderedProminent)
                .tint(LMColor.destructive)
                .accessibilityLabel("Leave meetup")
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(Color(red: 0.086, green: 0.129, blue: 0.114), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color(red: 0.141, green: 0.192, blue: 0.173), lineWidth: 1))
    }

    private func callStatus(icon: String, title: String, detail: String?) -> some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(MacType.button)
                if let detail {
                    Text(detail)
                        .font(MacType.small)
                        .foregroundStyle(MacPalette.muted)
                }
            }
        } icon: {
            Image(systemName: icon)
                .foregroundStyle(MacPalette.accent)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(MacPalette.line, lineWidth: 1))
    }

    private var availabilityPanel: some View {
        MacPanel(title: "Available this weekend?") {
            VStack(spacing: 12) {
                availabilityRow("Saturday", detail: "Community meetup", available: appState.meetingRsvps.community, kind: "community")
                Divider()
                availabilityRow("Sunday", detail: "Circle meetup", available: appState.meetingRsvps.circle, kind: "circle")
            }
            Label("RSVP closes Friday midnight.", systemImage: "clock")
                .font(MacType.small)
                .foregroundStyle(MacPalette.muted)
        }
        .frame(width: 390)
    }

    private func availabilityRow(_ day: String, detail: String, available: Bool, kind: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(day)
                    .font(MacType.button)
                Text(detail)
                    .font(MacType.small)
                    .foregroundStyle(MacPalette.muted)
            }
            Spacer()
            HStack(spacing: 8) {
                Button {
                    Task { await appState.updateMeetingRSVP(kind: kind, available: true) }
                } label: {
                    MacPill(text: "Available", isSelected: available)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(day) \(detail) available")
                .accessibilityValue(available ? "Selected" : "Not selected")
                Button {
                    Task { await appState.updateMeetingRSVP(kind: kind, available: false) }
                } label: {
                    MacPill(text: "Not", isSelected: !available)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(day) \(detail) not available")
                .accessibilityValue(!available ? "Selected" : "Not selected")
            }
        }
    }

    // MARK: - 4. profileEdit

    private var profileEdit: some View {
        let profile = appState.profile
        let signals = profile?.signals
        let traits = profileTraitRows(from: signals)
        return HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Living profile")
                    .font(MacType.section)
                    .foregroundStyle(LikemindedPalette.inverseText)
                Text("Read-only signals from your voice profile")
                    .font(MacType.small)
                    .foregroundStyle(LikemindedPalette.whiteOverlay(alpha: 0.75))
                HStack(spacing: 10) {
                    ForEach(profileSignalLabels(from: signals), id: \.title) { item in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.title)
                                .font(MacType.small)
                                .foregroundStyle(LikemindedPalette.whiteOverlay(alpha: 0.7))
                            Text(item.value)
                                .font(MacType.button)
                                .foregroundStyle(LikemindedPalette.inverseText)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(MacPalette.coverPill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
                Label(signals?.communicationStyle?.primary.map { "\($0.capitalized) communicator" } ?? "Voice profile signals", systemImage: "message")
                    .font(MacType.coverTitleSmall)
                    .foregroundStyle(LikemindedPalette.inverseText)
                VStack(spacing: 8) {
                    ForEach(traits, id: \.label) { trait in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(trait.left)
                                    .font(MacType.small)
                                    .foregroundStyle(LikemindedPalette.whiteOverlay(alpha: 0.75))
                                Spacer()
                                Text(trait.right)
                                    .font(MacType.small)
                                    .foregroundStyle(LikemindedPalette.whiteOverlay(alpha: 0.75))
                            }
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(MacPalette.coverProgressTrack)
                                    Capsule()
                                        .fill(MacPalette.coverProgressFill)
                                        .frame(width: max(8, geo.size.width * trait.value))
                                }
                            }
                            .frame(height: 8)
                            .accessibilityLabel(trait.label)
                            .accessibilityValue(String(format: "%.0f percent", trait.value * 100))
                        }
                    }
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(MacPalette.accentDeep, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .frame(width: 430)
            MacPanel(title: "Interests", compact: true) {
                let interests = profile?.interests.map(\.label) ?? []
                tagWrap(interests.isEmpty ? ["Interests appear after your voice profile"] : interests)
                Divider()
                Text("Reflection")
                    .font(MacType.section)
                Text("Your read")
                    .font(MacType.caption.weight(.semibold))
                    .foregroundStyle(MacPalette.muted)
                Text(profile?.profileSummary ?? "Complete your voice profile to see your private read.")
                    .font(MacType.body)
                    .foregroundStyle(MacPalette.muted)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 12))
                Button("Back to profile") {
                    navigate?(.myProfile)
                }
                    .buttonStyle(MacPrimaryButtonStyle())
                    .accessibilityLabel("Back to profile")
            }
        }
        .task {
            if appState.isSignedIn {
                await appState.loadCurrentProfile()
            }
        }
    }

    // MARK: - 5. chat / messages (mockup 05 + 15)

    private var chatMatchesSource: [SoulmateMatch] {
        // Preserve an in-flight Soulmate → Messages handoff even when deep-link
        // fixtures own the Messages roster for validation screenshots.
        if let selectedId = selectedChatMatchId,
           let live = appState.soulmateMatches.first(where: { $0.matchId == selectedId }) {
            if MacMessagesFixtures.isActive {
                return [live] + MacMessagesFixtures.matches.filter { $0.matchId != selectedId }
            }
            if MacChatFixtures.isActive {
                return [live] + MacChatFixtures.matches.filter { $0.matchId != selectedId }
            }
        }
        if MacMessagesFixtures.isActive { return MacMessagesFixtures.matches }
        if MacChatFixtures.isActive { return MacChatFixtures.matches }
        if !appState.soulmateMatches.isEmpty { return appState.soulmateMatches }
        return []
    }

    private var chatFixturesActive: Bool {
        MacMessagesFixtures.isActive || MacChatFixtures.isActive
    }

    private var filteredChatMatches: [SoulmateMatch] {
        var matches = chatMatchesSource
        if chatFilter == "Unread" {
            matches = matches.filter { !readChatMatchIds.contains($0.matchId) }
        } else if chatFilter == "Groups" {
            matches = []
        }
        let query = chatSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !query.isEmpty {
            matches = matches.filter { match in
                chatDisplayName(match.name).lowercased().contains(query)
                    || match.name.lowercased().contains(query)
                    || (appState.chatPreviews[match.matchId]?.text.lowercased().contains(query) ?? false)
            }
        }
        return matches.sorted { chatMatchSortIndex($0.name) < chatMatchSortIndex($1.name) }
    }

    private func preferredChatMatchId() -> String? {
        if MacMessagesFixtures.isActive {
            return chatMatchesSource.first(where: { chatDisplayName($0.name) == "Ananya" })?.matchId
                ?? chatMatchesSource.first?.matchId
        }
        if let arjun = chatMatchesSource.first(where: { chatDisplayName($0.name) == "Arjun" }) {
            return arjun.matchId
        }
        return filteredChatMatches.first?.matchId ?? chatMatchesSource.first?.matchId
    }

    private func activeChatMessages(for match: SoulmateMatch?) -> [ChatMessage] {
        guard let match else { return [] }
        if MacMessagesFixtures.isActive, match.matchId.hasPrefix("fixture-") {
            return MacMessagesFixtures.messages(for: match.matchId, currentUserId: appState.authSession?.userId)
                + (fixtureChatMessages[match.matchId] ?? [])
        }
        if MacChatFixtures.isActive, match.matchId.hasPrefix("fixture-") {
            return MacChatFixtures.messages(for: match.matchId, currentUserId: appState.authSession?.userId)
                + (fixtureChatMessages[match.matchId] ?? [])
        }
        return appState.chatMessages
    }

    private func chatPreview(for matchId: String) -> ChatMessage? {
        if MacMessagesFixtures.isActive, let preview = MacMessagesFixtures.previews[matchId] {
            return preview
        }
        return appState.chatPreviews[matchId] ?? MacChatFixtures.previews[matchId]
    }

    private func chat(title: String, compact: Bool) -> some View {
        let selectedMatch = chatMatchesSource.first(where: { $0.matchId == selectedChatMatchId })
            ?? filteredChatMatches.first
            ?? chatMatchesSource.first
        let threadMessages = activeChatMessages(for: selectedMatch)
        let listWidth: CGFloat = compact ? 340 : 360
        return HStack(alignment: .top, spacing: 18) {
            // Conversation list — mockup Messages sidebar
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(title)
                        .font(MacType.section)
                        .foregroundStyle(MacPalette.ink)
                    Spacer()
                    Button {
                        navigate?(.soulmateDiscover)
                    } label: {
                        Image(systemName: "square.and.pencil")
                            .font(MacType.iconSmall)
                            .foregroundStyle(MacPalette.accent)
                            .frame(width: 32, height: 32)
                            .background(MacPalette.accentSoft.opacity(0.55), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Find matches")
                    .help("Open Soulmate discover to find people to message")
                }

                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(MacPalette.muted)
                    TextField(compact ? "Search messages" : "Search conversations", text: $chatSearch)
                        .font(MacType.body)
                        .textFieldStyle(.plain)
                        .accessibilityLabel(compact ? "Search messages" : "Search conversations")
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(MacPalette.background, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(MacPalette.line, lineWidth: 1))

                HStack(spacing: 8) {
                    ForEach(["All", "Unread", "Groups"], id: \.self) { filter in
                        Button(filter) { chatFilter = filter }
                            .font(MacType.small.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(chatFilter == filter ? MacPalette.accent : MacPalette.background, in: Capsule())
                            .foregroundStyle(chatFilter == filter ? MacPalette.onAccent : MacPalette.ink)
                            .overlay(Capsule().stroke(chatFilter == filter ? Color.clear : MacPalette.line, lineWidth: 1))
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(filter) messages filter")
                            .accessibilityValue(chatFilter == filter ? "Selected" : "Not selected")
                    }
                }

                ScrollView {
                    VStack(spacing: 6) {
                        if chatFilter == "Groups" {
                            Text("Group threads are not part of this MVP. Mutual match chats appear under All.")
                                .font(MacType.body)
                                .foregroundStyle(MacPalette.muted)
                                .padding(.vertical, 12)
                        } else if filteredChatMatches.isEmpty {
                            LMEditorialEmptyState(
                                title: chatMatchesSource.isEmpty ? "No conversations yet." : "Nothing in this filter.",
                                message: chatMatchesSource.isEmpty
                                    ? "Mutual matches appear here after meetups."
                                    : chatFilter == "Unread"
                                      ? "No unread conversations."
                                      : "No conversations match “\(chatSearch)”."
                            )
                        }

                        ForEach(filteredChatMatches) { match in
                            Button {
                                selectedChatMatchId = match.matchId
                                readChatMatchIds.insert(match.matchId)
                            } label: {
                                chatListRow(
                                    match,
                                    selected: match.matchId == selectedMatch?.matchId,
                                    unread: !readChatMatchIds.contains(match.matchId)
                                )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Open conversation with \(chatDisplayName(match.name))")
                        }
                    }
                }
            }
            .padding(18)
            .frame(width: listWidth, alignment: .topLeading)
            .frame(maxHeight: .infinity, alignment: .top)
            .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(MacPalette.line, lineWidth: 1))

            // Active thread — mockup right pane
            VStack(spacing: 0) {
                if let selectedMatch {
                    HStack(spacing: 12) {
                        ZStack(alignment: .bottomTrailing) {
                            MacAvatar(initials: String(chatDisplayName(selectedMatch.name).prefix(1)), color: MacPalette.accentSoft, size: 40)
                            Circle()
                                .fill(MacPalette.accent)
                                .frame(width: 10, height: 10)
                                .overlay(Circle().stroke(MacPalette.surface, lineWidth: 2))
                                .offset(x: 1, y: 1)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(chatDisplayName(selectedMatch.name))
                                .font(MacType.button)
                                .foregroundStyle(MacPalette.ink)
                            Text(chatRelationshipLine(for: selectedMatch))
                                .font(MacType.small)
                                .foregroundStyle(MacPalette.muted)
                                .lineLimit(1)
                        }
                        Spacer()
                        chatHeaderAction("phone", label: "Voice call", controlId: "voice-call-header") {
                            chatCallMode = "voice"
                            showChatCallSheet = true
                        }
                        chatHeaderAction("video", label: "Video call", controlId: "video-call-header") {
                            chatCallMode = "video"
                            showChatCallSheet = true
                        }
                        chatHeaderAction("info.circle", label: "Conversation info", controlId: "conversation-info-header") {
                            showChatConversationInfo = true
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                    Divider().overlay(MacPalette.line)

                    if threadMessages.isEmpty {
                        VStack(spacing: 8) {
                            Spacer()
                            Text(appState.messageError ?? "No messages yet. Say hello.")
                                .font(MacType.body)
                                .foregroundStyle(MacPalette.muted)
                            Spacer()
                        }
                        .frame(maxWidth: .infinity)
                    } else {
                        ScrollViewReader { proxy in
                            ScrollView {
                                VStack(spacing: 14) {
                                    Text("Today")
                                        .font(MacType.small.weight(.semibold))
                                        .foregroundStyle(MacPalette.muted)
                                        .frame(maxWidth: .infinity)
                                        .padding(.top, 4)
                                    ForEach(threadMessages) { message in
                                        messageBubble(
                                            message,
                                            mine: isMyChatMessage(message, match: selectedMatch)
                                        )
                                        .id(message.id)
                                        .transition(.opacity)
                                    }
                                }
                                .padding(20)
                            }
                            .onChange(of: threadMessages.count) { _, _ in
                                if let last = threadMessages.last {
                                    withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                                }
                            }
                        }
                    }

                    Divider().overlay(MacPalette.line)
                    MacChatComposer(
                        matchId: selectedMatch.matchId,
                        appState: appState,
                        placeholder: compact ? "Type a message..." : "Message \(chatDisplayName(selectedMatch.name))...",
                        sendOverride: fixtureSendOverride(for: selectedMatch.matchId)
                    )
                } else {
                    VStack(spacing: 10) {
                        Spacer()
                        Image(systemName: "bubble.left.and.bubble.right")
                            .font(MacType.iconLarge)
                            .foregroundStyle(MacPalette.accentSoft)
                        Text("Select a conversation")
                            .font(MacType.section)
                        Text("Mutual match threads from meetups show up here.")
                            .font(MacType.body)
                            .foregroundStyle(MacPalette.muted)
                        Spacer()
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(MacPalette.line, lineWidth: 1))
        }
        .frame(maxWidth: .infinity, minHeight: 520, maxHeight: .infinity, alignment: .top)
        .task {
            if appState.isSignedIn {
                await appState.fetchSoulmateStatus()
                selectedChatMatchId = selectedChatMatchId ?? preferredChatMatchId()
                if let matchId = selectedChatMatchId {
                    readChatMatchIds.insert(matchId)
                    await appState.loadMessages(matchId: matchId)
                }
            }
        }
        .task(id: selectedChatMatchId) {
            if let matchId = selectedChatMatchId {
                readChatMatchIds.insert(matchId)
                if !(chatFixturesActive && matchId.hasPrefix("fixture-")) {
                    await appState.loadMessages(matchId: matchId)
                }
            }
        }
        .sheet(isPresented: $showChatCallSheet) {
            chatCallRequestSheet(match: selectedMatch)
        }
        .sheet(isPresented: $showChatConversationInfo) {
            chatConversationInfoSheet(match: selectedMatch)
        }
    }

    private func fixtureSendOverride(for matchId: String) -> ((String) -> Void)? {
        guard chatFixturesActive, matchId.hasPrefix("fixture-") else { return nil }
        return { text in
            fixtureChatMessages[matchId, default: []].append(
                ChatMessage(
                    id: "fixture-sent-\(UUID().uuidString)",
                    matchId: matchId,
                    senderId: appState.authSession?.userId ?? "validation-self",
                    text: text,
                    createdAt: ISO8601DateFormatter().string(from: Date())
                )
            )
            appState.messageError = nil
        }
    }

    private func chatConversationInfoSheet(match: SoulmateMatch?) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Conversation info")
                .font(MacType.section)
                .accessibilityAddTraits(.isHeader)
            if let match {
                Text(chatDisplayName(match.name))
                    .font(MacType.button)
                Text("Mutual match from \(soulmateMeetingLine(meetingId: match.meetingId, meetingDate: match.meetingDate)). Messages sync through the backend chat thread.")
                    .font(MacType.body)
                    .foregroundStyle(MacPalette.muted)
            }
            Button("Done") { showChatConversationInfo = false }
                .buttonStyle(MacPrimaryButtonStyle())
                .tint(MacPalette.accent)
        }
        .padding(24)
        .frame(width: 420)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Conversation info")
    }

    private func chatCallRequestSheet(match: SoulmateMatch?) -> some View {
        let modeLabel = chatCallMode == "video" ? "video" : "voice"
        let sheetTitle = "Request a \(modeLabel) call"
        return VStack(alignment: .leading, spacing: 18) {
            Text(sheetTitle)
                .font(MacType.section)
                .accessibilityAddTraits(.isHeader)
            Text("1:1 \(modeLabel) calls are not live yet. Send a message to suggest a time and keep chatting here.")
                .font(MacType.body)
                .foregroundStyle(MacPalette.muted)
            if let match {
                Text("With \(chatDisplayName(match.name))")
                    .font(MacType.button)
            }
            HStack(spacing: 12) {
                Button("Cancel") { showChatCallSheet = false }
                    .buttonStyle(.bordered)
                Button("Send request in chat") {
                    guard let matchId = match?.matchId else { return }
                    let text = chatCallMode == "video"
                        ? "Would you be open to a short video call this week?"
                        : "Would you be open to a voice call this week?"
                    Task {
                        do {
                            _ = try await appState.sendMessage(matchId: matchId, text: text)
                            chatActionStatus = "Call request sent."
                            showChatCallSheet = false
                            await appState.loadMessages(matchId: matchId)
                        } catch {
                            chatActionStatus = appState.messageError ?? "Could not send call request."
                        }
                    }
                }
                .buttonStyle(MacPrimaryButtonStyle())
                .tint(MacPalette.accent)
            }
            if let chatActionStatus {
                Text(chatActionStatus)
                    .font(MacType.small)
                    .foregroundStyle(MacPalette.muted)
            }
        }
        .padding(24)
        .frame(width: 420)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(sheetTitle)
    }

    @ViewBuilder
    private func chatHeaderAction(
        _ systemName: String,
        label: String,
        controlId: String? = nil,
        action: @escaping () -> Void
    ) -> some View {
        let button = Button(action: action) {
            Image(systemName: systemName)
                .font(MacType.iconSmall)
                .foregroundStyle(MacPalette.accent)
                .frame(width: 34, height: 34)
                .background(MacPalette.background, in: Circle())
                .overlay(Circle().stroke(MacPalette.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(.isButton)
        // AXPress on plain icon buttons can report success without invoking action;
        // bind the default accessibility action explicitly.
        .accessibilityAction(.default, action)
        if let controlId {
            button.accessibilityIdentifier(controlId)
        } else {
            button
        }
    }

    private func chatHeaderIcon(_ systemName: String, label: String) -> some View {
        Image(systemName: systemName)
            .font(MacType.iconSmall)
            .foregroundStyle(MacPalette.muted.opacity(0.55))
            .frame(width: 34, height: 34)
            .background(MacPalette.background, in: Circle())
            .overlay(Circle().stroke(MacPalette.line, lineWidth: 1))
            .accessibilityLabel(label)
    }

    private func chatListRow(_ match: SoulmateMatch, selected: Bool, unread: Bool) -> some View {
        let preview = chatPreview(for: match.matchId)
        let previewText = preview?.text ?? "No messages yet"
        let stamp = preview.map { chatTimeLabel($0.createdAt) } ?? chatTimeLabel(match.createdAt)
        return HStack(spacing: 12) {
            ZStack(alignment: .bottomTrailing) {
                MacAvatar(initials: String(chatDisplayName(match.name).prefix(1)), color: MacPalette.accentSoft, size: 44)
                if unread {
                    Circle()
                        .fill(MacPalette.accent)
                        .frame(width: 10, height: 10)
                        .overlay(Circle().stroke(MacPalette.surface, lineWidth: 2))
                }
            }
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(chatDisplayName(match.name))
                        .font(MacType.button)
                        .foregroundStyle(MacPalette.ink)
                    Spacer()
                    Text(stamp)
                        .font(MacType.small)
                        .foregroundStyle(MacPalette.muted)
                }
                Text(previewText)
                    .font(MacType.small)
                    .foregroundStyle(unread ? MacPalette.ink : MacPalette.muted)
                    .lineLimit(1)
            }
        }
        .padding(12)
        .background(selected ? MacPalette.accentSoft.opacity(0.45) : Color.clear, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func isMyChatMessage(_ message: ChatMessage, match: SoulmateMatch?) -> Bool {
        if MacMessagesFixtures.isActive, let match, match.matchId.hasPrefix("fixture-") {
            return message.senderId != "fixture-ananya"
        }
        if MacChatFixtures.isActive, let match, match.matchId.hasPrefix("fixture-") {
            return message.senderId != match.userId
        }
        return message.senderId == appState.authSession?.userId
    }

    private func chatTimeLabel(_ iso: String) -> String {
        if let date = LikemindedDate.parse(iso) {
            if Calendar.current.isDateInToday(date) {
                let formatter = DateFormatter()
                formatter.dateFormat = "h:mm a"
                return formatter.string(from: date)
            }
            return LikemindedDate.short(iso)
        }
        return String(iso.prefix(10))
    }

    // MARK: - 6. communitiesBrowse (mockup plate 06: horizontal filters + create tile in grid)

    private func communityBrowseDisplay(for community: Community) -> (name: String, summary: String, members: Int) {
        (community.name, community.summary, community.membersCount)
    }

    private var browseGridCommunities: [Community] {
        let query = communitySearch.trimmingCharacters(in: .whitespacesAndNewlines)
        if !query.isEmpty || communityFilter != "All" {
            return filteredCommunities
        }
        return filteredCommunities
    }

    private var communitiesBrowse: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(MacPalette.muted)
                    .font(MacType.body)
                TextField("Search communities", text: $communitySearch)
                    .font(MacType.body)
                    .textFieldStyle(.plain)
                    .accessibilityLabel("Search communities")
            }
            .padding(12)
            .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(MacPalette.line, lineWidth: 1))

            HStack(spacing: 10) {
                ForEach(["All", "Trending", "Nearby", "New"], id: \.self) { filter in
                    Button {
                        communityFilter = filter
                    } label: {
                        Text(filter)
                            .font(MacType.small.weight(.semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(communityFilter == filter ? MacPalette.accent : MacPalette.surface, in: Capsule())
                            .foregroundStyle(communityFilter == filter ? MacPalette.onAccent : MacPalette.ink)
                            .overlay(Capsule().stroke(communityFilter == filter ? Color.clear : MacPalette.line, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(filter) communities filter")
                    .accessibilityValue(communityFilter == filter ? "Selected" : "Not selected")
                }
                Spacer(minLength: 0)
            }

            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 250, maximum: 300), spacing: 18, alignment: .top)],
                alignment: .leading,
                spacing: 18
            ) {
                Button {
                    navigate?(.createCommunity)
                } label: {
                    VStack(spacing: 0) {
                        createCommunityCard
                        Spacer(minLength: 0)
                    }
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity, minHeight: 248, maxHeight: 248, alignment: .top)
                .accessibilityLabel("Create a community")

                ForEach(Array(browseGridCommunities.enumerated()), id: \.element.id) { index, community in
                    VStack(spacing: 0) {
                        communityTile(community, index: index)
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, minHeight: 248, maxHeight: 248, alignment: .top)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .task {
            await appState.fetchCommunities()
        }
    }

    private var filteredCommunities: [Community] {
        let query = communitySearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        var communities = appState.communities
        switch communityFilter {
        case "Trending":
            communities = communities.filter { $0.membersCount >= 10 }
        case "Nearby":
            communities = communities.filter { $0.themes.contains { ["Jazz", "Trekking", "Mindfulness"].contains($0) } }
        case "New":
            communities = communities.suffix(4).map { $0 }
        default:
            break
        }
        guard !query.isEmpty else { return communities }
        return communities.filter { community in
            let display = communityBrowseDisplay(for: community)
            return display.name.lowercased().contains(query)
                || display.summary.lowercased().contains(query)
                || community.name.lowercased().contains(query)
                || community.summary.lowercased().contains(query)
                || community.themes.contains { $0.lowercased().contains(query) }
        }
    }

    private func isCommunityJoined(_ community: Community) -> Bool {
        joinedCommunityIDs.contains(community.id)
            || appState.joinedCommunities.contains(where: { $0.id == community.id })
    }

    private func communityTile(_ community: Community, index: Int) -> some View {
        let joined = isCommunityJoined(community)
        let display = communityBrowseDisplay(for: community)
        return ZStack(alignment: .topTrailing) {
            Button {
                selectedCommunityId = community.id
                navigate?(.communityDetail)
            } label: {
                communityCard(community, display: display)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open \(display.name) community")
            .accessibilityValue(joined ? "Joined" : "Not joined")

            if joined {
                Button {
                    joinedCommunityIDs.remove(community.id)
                    Task {
                        let succeeded = await appState.leaveCommunity(id: community.id)
                        if !succeeded {
                            joinedCommunityIDs.insert(community.id)
                        }
                    }
                } label: {
                    communityMembershipLabel("Joined")
                }
                .buttonStyle(.plain)
                .id("community-leave-\(community.id)")
                .padding(12)
                .accessibilityLabel("Leave \(display.name) community")
                .accessibilityValue("Joined")
                .accessibilitySortPriority(1)
            } else {
                Button {
                    joinedCommunityIDs.insert(community.id)
                    Task {
                        let succeeded = await appState.joinCommunity(id: community.id)
                        if !succeeded {
                            joinedCommunityIDs.remove(community.id)
                        }
                    }
                } label: {
                    communityMembershipLabel("Join")
                }
                .buttonStyle(.plain)
                .id("community-join-\(community.id)")
                .padding(12)
                .accessibilityLabel("Join \(display.name) community")
                .accessibilityValue("Not joined")
                .accessibilitySortPriority(1)
            }
        }
    }

    private func communityMembershipLabel(_ title: String) -> some View {
        Text(title)
            .font(MacType.small.weight(.semibold))
            .foregroundStyle(MacPalette.accent)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(MacPalette.surfaceTranslucent, in: Capsule())
    }

    private func communityCard(
        _ community: Community,
        display: (name: String, summary: String, members: Int)
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(LMColor.accentTint)
                    .frame(width: 48, height: 48)
                    .overlay(LMMonogramAvatar(name: display.name, size: 32))
                VStack(alignment: .leading, spacing: 4) {
                    Text(display.name)
                        .font(LMType.sectionTitle)
                        .tracking(LMType.sectionTitleTracking)
                        .foregroundStyle(LMColor.inkPrimary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(display.summary)
                        .font(LMType.secondary)
                        .foregroundStyle(LMColor.inkSecondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.trailing, 72)
            }
            Text("\(display.members) members")
                .font(LMType.label)
                .foregroundStyle(LMColor.inkSecondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LMColor.surface)
        .frame(maxWidth: .infinity, alignment: .top)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(MacPalette.line, lineWidth: 1))
    }

    private var createCommunityCard: some View {
        VStack(spacing: 0) {
            ZStack {
                LinearGradient(
                    colors: [MacPalette.sage.opacity(0.55), MacPalette.accentSoft.opacity(0.9)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                ZStack {
                    Circle()
                        .stroke(MacPalette.accent.opacity(0.12), lineWidth: 1)
                        .frame(width: 140, height: 140)
                    Circle()
                        .stroke(MacPalette.accent.opacity(0.18), lineWidth: 1)
                        .frame(width: 96, height: 96)
                    Circle()
                        .stroke(MacPalette.accent.opacity(0.24), lineWidth: 1)
                        .frame(width: 52, height: 52)
                }
                VStack(spacing: 10) {
                    Text("Create a community")
                        .font(MacType.coverTitleSmall)
                        .foregroundStyle(MacPalette.ink)
                    Text("Start a space for people who vibe with your interests.")
                        .font(MacType.small)
                        .foregroundStyle(MacPalette.muted)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16)
                }
                .padding(20)
            }
            .frame(height: 140)
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 18, topTrailingRadius: 18))

            HStack {
                Text("+ Create")
                    .font(MacType.small.weight(.semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(MacPalette.accent, in: Capsule())
                    .foregroundStyle(MacPalette.onAccent)
                Spacer(minLength: 0)
            }
            .padding(16)
        }
        .frame(maxWidth: .infinity, minHeight: 200, alignment: .top)
        .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(MacPalette.line, lineWidth: 1))
    }

    // MARK: - 7. communityDetail / circleDetail

    @ViewBuilder
    private func communityDetail(memberMode: Bool) -> some View {
        if memberMode {
            circleDetailScreen
        } else {
            communityDetailScreen
        }
    }

    private var circleDetailScreen: some View {
        let circle = appState.circleDetail ?? appState.joinedCircles.first
        let themes = circle?.themes ?? []
        let traitLine = themes.prefix(3).joined(separator: " · ")
        let nextMeeting = appState.upcomingMeetings.first(where: { $0.kind == "circle" && $0.targetId == circle?.id })
        let fitBadge = circle.map(circleFitBadge)
        let placementCopy = circle.map(circlePlacementCopy)
        return VStack(alignment: .leading, spacing: 10) {
                ZStack(alignment: .topLeading) {
                ZStack(alignment: .bottomLeading) {
                    DoodleCover(
                        assetName: DoodleArt.circle(circle?.id ?? "reflective-builders"),
                        height: 200,
                        cornerRadius: 18,
                        scrimStyle: .heroOverlay
                    )
                    HStack(alignment: .bottom, spacing: 18) {
                        Image(DoodleArt.circle(circle?.id ?? "reflective-builders"))
                            .resizable()
                            .scaledToFill()
                            .frame(width: 88, height: 88)
                            .clipShape(Circle())
                            .overlay(Circle().stroke(LikemindedPalette.whiteOverlay(alpha: 0.9), lineWidth: 3))
                            .shadow(color: LikemindedPalette.blackOverlay(alpha: 0.18), radius: 8, y: 3)
                            .accessibilityHidden(true)

                        VStack(alignment: .leading, spacing: 10) {
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Text(circle?.name ?? "Your circle")
                                    .font(MacType.coverTitle)
                                    .foregroundStyle(LikemindedPalette.inverseText)
                                if let fitBadge, !fitBadge.isEmpty {
                                    Text(fitBadge)
                                        .font(MacType.small.weight(.semibold))
                                        .foregroundStyle(MacPalette.accent)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(MacPalette.surfaceTranslucent, in: Capsule())
                                }
                            }
                            if !traitLine.isEmpty {
                                Text(traitLine)
                                    .font(MacType.coverMeta)
                                    .foregroundStyle(LikemindedPalette.whiteOverlay(alpha: 0.9))
                            }
                            if let placementCopy, !placementCopy.isEmpty {
                                Text(placementCopy)
                                    .font(MacType.body)
                                    .foregroundStyle(LikemindedPalette.whiteOverlay(alpha: 0.88))
                                    .lineLimit(3)
                            }
                        }
                    }
                    .doodleOverlayText()
                    .padding(16)
                }
                .frame(height: 200)

                Button {
                    navigate?(.circlesRoom)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(MacType.button)
                        .frame(width: 34, height: 34)
                        .background(MacPalette.surfaceTranslucent, in: Circle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(MacPalette.accent)
                .accessibilityLabel("Back to circles")
                .padding(12)

                HStack(spacing: 8) {
                    if let circle, appState.joinedCircles.contains(where: { $0.id == circle.id }) {
                        Text("In circle")
                            .font(MacType.small.weight(.semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(MacPalette.surfaceTranslucent, in: Capsule())
                            .foregroundStyle(MacPalette.accent)
                            .accessibilityLabel("In circle")
                    }

                    Text("Circle chat isn’t available in this MVP yet.")
                        .font(MacType.small.weight(.semibold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(MacPalette.surfaceTranslucent, in: Capsule())
                        .foregroundStyle(MacPalette.accent)
                        .accessibilityLabel("Circle chat isn’t available in this MVP yet.")
                        .accessibilityIdentifier("message-circle")

                    Button {
                        showCircleOptions.toggle()
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(MacType.button)
                            .padding(8)
                            .background(MacPalette.surfaceTranslucent, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(MacPalette.accent)
                    .accessibilityLabel("Circle options")
                    .accessibilityValue(showCircleOptions ? "Expanded" : "Collapsed")
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(12)
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

            if showCircleOptions {
                HStack(alignment: .top) {
                    Spacer()
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Circle options")
                            .font(MacType.section)

                        Text("Placement concern")
                            .font(MacType.small.weight(.semibold))

                        TextField("Circle concern reason", text: $circleConcernDraft, axis: .vertical)
                            .textFieldStyle(.roundedBorder)
                            .accessibilityLabel("Circle concern reason")

                        Button("Submit placement concern") {
                            Task {
                                isSubmittingCircleConcern = true
                                let saved = await appState.reportCircleConcern(circleConcernDraft)
                                if saved {
                                    circleConcernDraft = ""
                                    circleConcernStatus = "Concern registered. Check Profile for re-interview."
                                    showCircleOptions = false
                                } else {
                                    circleConcernStatus = appState.loadError ?? "Concern could not be registered."
                                }
                                isSubmittingCircleConcern = false
                            }
                        }
                        .buttonStyle(.bordered)
                        .disabled(
                            circleConcernDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                || isSubmittingCircleConcern
                        )
                        .accessibilityLabel("Submit placement concern")

                        Button("Copy circle summary") {
                            let summary = circle.map(circleSummary) ?? ""
                            if copyToPasteboard(summary) {
                                circleConcernStatus = "Circle summary copied."
                                showCircleOptions = false
                            } else {
                                circleConcernStatus = "Circle summary could not be copied."
                            }
                        }
                        .buttonStyle(MacSecondaryButtonStyle())
                        .disabled(circle == nil)
                        .accessibilityIdentifier("share-circle")

                        Button("Close") { showCircleOptions = false }
                            .buttonStyle(.plain)
                    }
                    .padding(12)
                    .frame(width: 320, alignment: .leading)
                    .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(MacPalette.line, lineWidth: 1))
                    .accessibilityElement(children: .contain)
                }
            }

            if let circleConcernStatus {
                Text(circleConcernStatus)
                    .font(MacType.small)
                    .foregroundStyle(MacPalette.muted)
                    .accessibilityLabel(circleConcernStatus)
            }

            if let circle {
                statItem("person.2", "\(displayMemberCount(for: circle)) members")
            }

            if let circle {
                secondaryCircleAction(for: circle)
            }

            HStack(spacing: 8) {
                ForEach(["About", "Members", "Events", "Discussions", "Resources"], id: \.self) { tab in
                    Button(tab) { circleDetailTab = tab }
                        .buttonStyle(.plain)
                        .font(MacType.small.weight(.semibold))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(circleDetailTab == tab ? MacPalette.accentSoft : .clear, in: Capsule())
                        .foregroundStyle(circleDetailTab == tab ? MacPalette.accent : MacPalette.muted)
                        .accessibilityLabel(tab)
                        .accessibilityIdentifier("circle-tab-\(tab.lowercased())")
                        .accessibilityAddTraits(.isButton)
                        .accessibilityValue(circleDetailTab == tab ? "Selected" : "Not selected")
                }
            }

            MacPanel(title: circleDetailTab == "About" ? "About this circle" : circleDetailTab, compact: true) {
                circleDetailTabContent(circle: circle, nextMeeting: nextMeeting)
            }
            .frame(maxWidth: .infinity)
        }
        .task {
            await appState.loadCurrentPlacement()
            if let id = appState.circleDetail?.id ?? appState.joinedCircles.first?.id {
                await appState.loadCircleDetail(id: id)
            } else {
                await appState.fetchCircles()
            }
            await appState.fetchMeetings()
        }
    }

    @ViewBuilder
    private func circleDetailTabContent(circle: PlacementCircle?, nextMeeting: Meeting?) -> some View {
        switch circleDetailTab {
        case "Members":
            if let circle {
                VStack(alignment: .leading, spacing: 10) {
                    Label("\(displayMemberCount(for: circle)) members", systemImage: "person.2")
                    Label(circle.socialFormat, systemImage: "bubble.left.and.bubble.right")
                }
                .font(MacType.body)
                .foregroundStyle(MacPalette.muted)
            } else {
                Text("Member information is not available.")
                    .font(MacType.body)
                    .foregroundStyle(MacPalette.muted)
            }
        case "Events":
            circleMeetingContent(nextMeeting)
                .accessibilityIdentifier("circle-tab-events-panel")
        case "Discussions":
            Text("Circle discussions aren’t available in this MVP yet.")
                .font(MacType.body)
                .foregroundStyle(MacPalette.muted)
        case "Resources":
            Text("Circle resources aren’t available in this MVP yet.")
                .font(MacType.body)
                .foregroundStyle(MacPalette.muted)
        default:
            VStack(alignment: .leading, spacing: 14) {
                if let circle {
                    let placementCopy = circlePlacementCopy(circle)
                    if !placementCopy.isEmpty {
                        Text(placementCopy)
                            .font(MacType.body)
                            .foregroundStyle(MacPalette.muted)
                    }
                    if !circle.themes.isEmpty {
                        FlowLayout(spacing: 8) {
                            ForEach(circle.themes, id: \.self) { theme in
                                Text(theme)
                                    .font(MacType.small.weight(.medium))
                                    .foregroundStyle(MacPalette.accent)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(MacPalette.accentSoft, in: Capsule())
                            }
                        }
                    }
                }
                circleMeetingContent(nextMeeting)
            }
        }
    }

    @ViewBuilder
    private func circleMeetingContent(_ meeting: Meeting?) -> some View {
        if let meeting {
            VStack(alignment: .leading, spacing: 4) {
                Text(meeting.title)
                    .font(MacType.button)
                    .foregroundStyle(MacPalette.ink)
                Text(LikemindedDate.meetHeader(meeting.scheduledAt))
                    .font(MacType.small)
                    .foregroundStyle(MacPalette.muted)
                Text("Host \(meeting.hostName)")
                    .font(MacType.small)
                    .foregroundStyle(MacPalette.muted)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(MacPalette.line, lineWidth: 1))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Upcoming circle meetup")
            .accessibilityValue("\(meeting.title), \(LikemindedDate.meetHeader(meeting.scheduledAt)), host \(meeting.hostName)")
        } else {
            Text("No upcoming circle meetup scheduled yet.")
                .font(MacType.body)
                .foregroundStyle(MacPalette.muted)
        }
    }

    private func circleFitBadge(_ circle: PlacementCircle) -> String {
        guard let placement = appState.placement?.placement else { return "" }
        if placement.primaryCircle.id == circle.id {
            return placement.confidenceLabel
        }
        if placement.selectedSecondaryCircleId == circle.id
            || placement.secondaryCircles.contains(where: { $0.id == circle.id }) {
            return "AI suggested"
        }
        return ""
    }

    private func circlePlacementCopy(_ circle: PlacementCircle) -> String {
        if let placement = appState.placement?.placement,
           placement.primaryCircle.id == circle.id,
           !placement.fitReasons.isEmpty {
            return placement.fitReasons.joined(separator: " · ")
        }
        let placementReason = circle.placementReason.trimmingCharacters(in: .whitespacesAndNewlines)
        if !placementReason.isEmpty { return placementReason }
        return circle.shortPromise.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func circleSummary(_ circle: PlacementCircle) -> String {
        let promise = circle.shortPromise.trimmingCharacters(in: .whitespacesAndNewlines)
        let reason = circle.placementReason.trimmingCharacters(in: .whitespacesAndNewlines)
        let detail = promise.isEmpty ? reason : promise
        return detail.isEmpty ? circle.name : "\(circle.name)\n\(detail)"
    }

    private func secondaryCircleAction(for circle: PlacementCircle) -> some View {
        let placement = appState.placement?.placement
        let isPrimary = placement?.primaryCircle.id == circle.id
        let isSelectedSecondary = placement?.selectedSecondaryCircleId == circle.id
        let isSuggestedSecondary = placement?.secondaryCircles.contains(where: { $0.id == circle.id }) == true

        return Group {
            if isSelectedSecondary {
                Label("Your second circle", systemImage: "checkmark.circle.fill")
                    .font(MacType.button)
                    .foregroundStyle(MacPalette.accent)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(MacPalette.accentSoft, in: Capsule())
                    .accessibilityLabel("Your second circle")
            } else if !isPrimary && isSuggestedSecondary {
                Button {
                    Task {
                        isSelectingSecondaryCircle = true
                        let saved = await appState.selectSecondaryCircle(id: circle.id)
                        if saved {
                            circleConcernStatus = "This is now your second circle."
                        } else {
                            circleConcernStatus = appState.loadError ?? "That circle could not be saved. Please retry."
                        }
                        isSelectingSecondaryCircle = false
                    }
                } label: {
                    Text(
                        isSelectingSecondaryCircle
                            ? "Saving second circle"
                            : placement?.actions.secondaryAction ?? "Make this my second circle"
                    )
                        .font(MacType.button)
                }
                .buttonStyle(MacPrimaryButtonStyle())
                .disabled(isSelectingSecondaryCircle)
                .accessibilityLabel("Make this my second circle")
                .accessibilityValue(isSelectingSecondaryCircle ? "Saving second circle" : "Ready")
                .accessibilityIdentifier("make-secondary-circle")
            }
        }
    }

    private var communityDetailScreen: some View {
        let community = selectedCommunity
        let themes = community?.themes ?? []
        let isJoined = community.map(isCommunityJoined) ?? false
        let nextMeeting = appState.upcomingMeetings.first(where: { $0.kind == "community" && $0.targetId == community?.id })
        return HStack(alignment: .top, spacing: 18) {
            VStack(alignment: .leading, spacing: 10) {
                ZStack(alignment: .topTrailing) {
                    ZStack(alignment: .bottomLeading) {
                        DoodleCover(
                            assetName: DoodleArt.community(community?.id ?? "design-craft"),
                            height: 200,
                            cornerRadius: 18,
                            scrimStyle: .heroOverlay
                        )
                        VStack(alignment: .leading, spacing: 8) {
                            Text(community?.name ?? "Community")
                                .font(MacType.coverTitle)
                                .foregroundStyle(LikemindedPalette.inverseText)
                            Text(community?.summary ?? "Listen, share, explore.")
                                .font(MacType.coverMeta)
                                .foregroundStyle(LikemindedPalette.whiteOverlay(alpha: 0.9))
                            FlowLayout(spacing: 6) {
                                ForEach(themes.prefix(4), id: \.self) { tag in
                                    Text(tag)
                                        .font(MacType.small.weight(.medium))
                                        .foregroundStyle(LikemindedPalette.inverseText)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 5)
                                        .background(MacPalette.coverTag, in: Capsule())
                                }
                            }
                        }
                        .doodleOverlayText()
                        .padding(16)
                    }
                    .frame(height: 200)
                    HStack(spacing: 8) {
                        Button(isJoined ? "Joined" : "Join") {
                            guard let community else { return }
                            selectedCommunityId = community.id
                            let leaving = isJoined
                            if leaving {
                                joinedCommunityIDs.remove(community.id)
                            } else {
                                joinedCommunityIDs.insert(community.id)
                            }
                            Task {
                                if leaving {
                                    let ok = await appState.leaveCommunity(id: community.id)
                                    if ok {
                                        communityDetailStatus = "Left \(community.name)."
                                    } else {
                                        joinedCommunityIDs.insert(community.id)
                                        communityDetailStatus = appState.communityError ?? "Could not leave this community."
                                    }
                                } else {
                                    let ok = await appState.joinCommunity(id: community.id)
                                    if ok {
                                        communityDetailStatus = "Joined \(community.name)."
                                    } else {
                                        joinedCommunityIDs.remove(community.id)
                                        communityDetailStatus = appState.communityError ?? "Could not join this community."
                                    }
                                }
                            }
                        }
                        .buttonStyle(.plain)
                        .font(MacType.small.weight(.semibold))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(MacPalette.surfaceTranslucent, in: Capsule())
                        .foregroundStyle(MacPalette.accent)
                        .accessibilityLabel(isJoined ? "Leave community" : "Join community")
                        .accessibilityValue(isJoined ? "Joined" : "Not joined")

                        Button {
                            showCommunityOptions = true
                        } label: {
                            Image(systemName: "ellipsis")
                                .font(MacType.button)
                                .padding(8)
                                .background(MacPalette.surfaceTranslucent, in: Circle())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(MacPalette.accent)
                        .accessibilityLabel("Community options")
                    }
                    .padding(18)
                }
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

                HStack(spacing: 18) {
                    statItem("person.2", "\(community?.membersCount ?? 18) members")
                    if let nextMeeting {
                        statItem("calendar", "Next meetup\n\(LikemindedDate.short(nextMeeting.scheduledAt))")
                        statItem("person.crop.circle", "Host\n\(nextMeeting.hostName)")
                    } else {
                        statItem("calendar", "Next meetup\nSaturday 7:00 PM")
                        statItem("person.crop.circle", "Host\nTBD")
                    }
                }
                .padding(.vertical, 4)

                HStack(spacing: 8) {
                    ForEach(["Upcoming", "Members", "Resources", "Highlights"], id: \.self) { tab in
                        Button(tab) { communityDetailTab = tab }
                            .buttonStyle(.plain)
                            .font(MacType.small.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(communityDetailTab == tab ? MacPalette.accentSoft : .clear, in: Capsule())
                            .foregroundStyle(communityDetailTab == tab ? MacPalette.accent : MacPalette.muted)
                            .accessibilityLabel(tab)
                            .accessibilityAddTraits(.isButton)
                            .accessibilityValue(communityDetailTab == tab ? "Selected" : "Not selected")
                    }
                }

                MacPanel(title: communityDetailTab, compact: true) {
                    communityDetailTabContent
                }
            }
            .frame(maxWidth: .infinity)

            MacPanel(title: "About", compact: true) {
                Text(community?.summary ?? "A seeded community from the validation database.")
                    .font(MacType.body)
                    .foregroundStyle(MacPalette.muted)
                Button("View guidelines") {
                    communityDetailStatus = "Guidelines opened for \(community?.name ?? "this community")."
                }
                .buttonStyle(.bordered)
                Text("You'll fit in if you:")
                    .font(MacType.small.weight(.semibold))
                    .foregroundStyle(MacPalette.ink)
                    .padding(.top, 8)
                VStack(alignment: .leading, spacing: 8) {
                    Label("Love thoughtful conversations", systemImage: "checkmark.circle.fill")
                    Label("Enjoy listening deeply", systemImage: "checkmark.circle.fill")
                    Label("Value different perspectives", systemImage: "checkmark.circle.fill")
                    Label("Share and support others", systemImage: "checkmark.circle.fill")
                }
                .font(MacType.small)
                .foregroundStyle(MacPalette.accent)
                if let communityDetailStatus {
                    Text(communityDetailStatus)
                        .font(MacType.small)
                        .foregroundStyle(MacPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(width: 280)
        }
        .sheet(isPresented: $showCommunityOptions) {
            communityOptionsSheet(community: community)
        }
        .sheet(item: $communityResourceDetail) { detail in
            communityResourceSheet(detail: detail, community: community)
        }
    }

    @ViewBuilder
    private var communityDetailTabContent: some View {
        switch communityDetailTab {
        case "Members":
            Button("View members") {
                if let community = selectedCommunity {
                    selectedCommunityId = community.id
                }
                navigate?(.communityMembers)
            }
            .buttonStyle(MacPrimaryButtonStyle())
        case "Resources":
            resourceRow("Community guidelines", date: "Pinned") {
                communityResourceDetail = .guidelines
            }
            resourceRow("Conversation prompts", date: "Updated weekly") {
                communityResourceDetail = .prompts
            }
        case "Highlights":
            resourceRow("Best essay thread", date: "12 replies") {
                communityResourceDetail = .essayThread
            }
            resourceRow("Most saved recommendation", date: "Vinyl listening") {
                communityResourceDetail = .recommendation
            }
        default:
            let communityId = selectedCommunity?.id
            let communityMeetings = appState.upcomingMeetings.filter {
                $0.kind == "community" && $0.targetId == communityId
            }
            if communityMeetings.isEmpty {
                Button {
                    navigate?(.createEvent)
                } label: {
                    detailEventRow(title: "Community Meetup", subtitle: "Plan an event · Create a listening session")
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Plan an event")
                .accessibilityValue("Community Meetup")
                .accessibilityIdentifier("community-detail-plan-event")
            } else {
                MacPagedCollection(items: communityMeetings, pageSize: 3) { meeting in
                    Button {
                        selectedRecapMeetingId = meeting.id
                        navigate?(.meetOverview)
                    } label: {
                        detailEventRow(
                            title: meeting.title,
                            subtitle: "\(LikemindedDate.meetHeader(meeting.scheduledAt)) · Host \(meeting.hostName)"
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(meeting.title)
                    .accessibilityValue("Upcoming community event")
                    .accessibilityIdentifier("community-detail-event-\(meeting.id)")
                }
            }
        }
    }

    private func statItem(_ icon: String, _ text: String) -> some View {
        Label(text, systemImage: icon)
            .font(MacType.small.weight(.semibold))
            .foregroundStyle(MacPalette.muted)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - 8. meetRecap

    private var meetRecap: some View {
        let meeting = currentRecapMeeting
        let connectedPeople = appState.soulmateMatches
        return ScrollView(.vertical) {
        VStack(alignment: .leading, spacing: 8) {
            Text(meeting.map { LikemindedDate.full($0.scheduledAt) } ?? "Past meetup")
                .font(LMType.eyebrow)
                .tracking(LMType.eyebrowTracking)
                .foregroundStyle(LMColor.accent)
                .textCase(.uppercase)
            Text(meeting?.title ?? "Meet recap")
                .font(LMType.screenTitle)
                .tracking(LMType.screenTitleTracking)
                .foregroundStyle(LMColor.inkPrimary)
            Text((meeting?.recapNote?.isEmpty == false ? meeting?.recapNote : nil) ?? "A small table, a real conversation, and people worth seeing again.")
                .font(LMType.body)
                .lineSpacing(LMType.bodyLineSpacing)
                .foregroundStyle(LMColor.inkPrimary)
                .frame(maxWidth: 620, alignment: .leading)
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                MacPanel(title: "Meeting insights", compact: true) {
                    metricRow([
                        ("\(meeting?.groupSize ?? 0)", "People attended"),
                        ("\(connectedPeople.count)", "Mutual matches"),
                        (meeting.map { LikemindedDate.short($0.scheduledAt) } ?? "No date", "Meet date"),
                        (meeting?.kind.capitalized ?? "Meet", "Room type")
                    ])
                        .padding(.bottom, 4)
                    tagWrap(meeting?.compositionSummary.split(separator: ".").prefix(3).map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) } ?? [])
                }
                MacPanel(title: "Your notes", compact: true) {
                    VStack(alignment: .leading, spacing: 8) {
                        TextField("Add a private note...", text: $recapNote, axis: .vertical)
                            .font(MacType.body)
                            .lineLimit(2...4)
                            .textFieldStyle(.plain)
                            .padding(8)
                            .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(MacPalette.line, lineWidth: 1))
                            .frame(minHeight: 56)
                            .accessibilityLabel("Add a private note")

                        HStack {
                            Button(isSavingRecapNote ? "Saving" : "Save note") {
                                Task { await saveRecapNote(meeting) }
                            }
                            .buttonStyle(MacPrimaryButtonStyle())
                            .accessibilityLabel("Save note")
                            .accessibilityAddTraits(.isButton)
                            .disabled(meeting == nil || isSavingRecapNote)

                            if let recapNoteStatus {
                                Text(recapNoteStatus)
                                    .font(MacType.small)
                                    .foregroundStyle(MacPalette.muted)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)
            MacPanel(title: "People you connected with", compact: true) {
                if connectedPeople.isEmpty {
                    Text("No mutual matches from seeded meetups yet.")
                        .font(MacType.body)
                        .foregroundStyle(MacPalette.muted)
                }
                MacPagedCollection(items: connectedPeople, pageSize: 5) { match in
                    HStack(spacing: 8) {
                        LMMonogramAvatar(name: match.name, size: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(match.name)
                                .font(MacType.button)
                            Text(match.meetingDate.map { "Met \(LikemindedDate.short($0))" } ?? "Seeded mutual match")
                                .font(MacType.small)
                                .foregroundStyle(MacPalette.muted)
                        }
                        Spacer()
                        Button("Message") {
                            selectedChatMatchId = match.matchId
                            navigate?(.chat)
                        }
                            .buttonStyle(MacSecondaryButtonStyle())
                            .accessibilityLabel("Message \(match.name)")
                    }
                    .padding(8)
                    .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(MacPalette.line, lineWidth: 1))
                }
            }
            .frame(width: 340)
        }
        }
        .padding(.bottom, 8)
        }
        .scrollBounceBehavior(.basedOnSize)
        .task {
            if appState.isSignedIn {
                recapNote = meeting?.recapNote ?? ""
                await appState.fetchMeetings()
                await appState.fetchSoulmateStatus()
            }
        }
    }

    // MARK: - 9. myProfile / profileSignals

    private enum ProfileSurfaceMode {
        case view
        case signals
    }

    private var profileSignals: some View {
        profileSurface(mode: .signals)
    }

    private func myProfile(editing: Bool) -> some View {
        profileSurface(mode: editing ? .signals : .view)
    }

    private func profileSurface(mode: ProfileSurfaceMode) -> some View {
        let reviewingSignals = mode == .signals
        return VStack(alignment: .leading, spacing: 8) {
            if !reviewingSignals && appState.concernFlag && appState.profile != nil {
                MacPanel(compact: true) {
                    HStack(spacing: 8) {
                        Label("Circle feels off", systemImage: "arrow.triangle.2.circlepath")
                            .font(MacType.section)
                            .foregroundStyle(MacPalette.ink)
                        Spacer(minLength: 8)
                        Button("Review concern") { showPlacementConcernDetails = true }
                            .buttonStyle(MacSecondaryButtonStyle())
                        Button("Start re-interview") {
                            shouldHoldProfileInterviewStep = true
                            profileOnboardingStep = 2
                            navigate?(.profileOnboarding)
                        }
                        .buttonStyle(MacPrimaryButtonStyle())
                        Button("Open Circles") { navigate?(.circlesRoom) }
                            .buttonStyle(MacSecondaryButtonStyle())
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel("Circle feels off")
                    .accessibilityValue(appState.displayPlacementConcern)
                }
                .sheet(isPresented: $showPlacementConcernDetails) {
                    ScrollView {
                        profilePlacementConcernCard
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(width: 640, height: 300)
                    .safeAreaInset(edge: .bottom) {
                        Button("Done") { showPlacementConcernDetails = false }
                            .buttonStyle(MacPrimaryButtonStyle())
                            .padding(12)
                    }
                }
            }
            HStack(alignment: .top, spacing: 12) {
            if let profile = appState.profile {
                let name = appState.profileDisplayName ?? "You"
                let location = profile.basicInfo?.city ?? "Your location"
                VStack(spacing: 10) {
                    profileCard(name: name, location: location, profile: profile, editing: reviewingSignals)
                    MacPanel(compact: true) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("Top interests")
                                .font(MacType.section)
                                .foregroundStyle(MacPalette.ink)
                            Spacer()
                            let interests = profile.interests.map(\.label)
                            if interests.count > 5 {
                                Button(showAllInterests ? "Show less" : "View all") {
                                    showAllInterests.toggle()
                                }
                                .font(MacType.small.weight(.semibold))
                                .foregroundStyle(MacPalette.accent)
                                .buttonStyle(.plain)
                                .accessibilityLabel(showAllInterests ? "Show less" : "View all")
                            }
                        }
                        let interests = profile.interests.map(\.label)
                        if interests.isEmpty {
                            Text("Interests appear after your voice profile.")
                                .font(MacType.body)
                                .foregroundStyle(MacPalette.muted)
                        } else if showAllInterests {
                            tagWrap(interests)
                        } else {
                            tagWrap(Array(interests.prefix(5)) + (interests.count > 5 ? ["+\(interests.count - 5)"] : []))
                        }
                    }
                }
                .frame(width: 264)
                VStack(spacing: 10) {
                    MacPanel(compact: true) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(alignment: .firstTextBaseline) {
                                Text("What you care about")
                                    .font(MacType.section)
                                    .foregroundStyle(MacPalette.ink)
                                Spacer()
                                if !reviewingSignals {
                                    Button("Review signals") {
                                        navigate?(.profileSignals)
                                    }
                                    .buttonStyle(MacPrimaryButtonStyle())
                                    .accessibilityIdentifier("review-signals")
                                }
                            }
                            Text("Inferences from your interview and activity—not a diagnosis.")
                                .font(MacType.small)
                                .foregroundStyle(MacPalette.muted)
                                .fixedSize(horizontal: false, vertical: true)
                            LazyVGrid(
                                columns: [GridItem(.adaptive(minimum: 170, maximum: 240), spacing: 10, alignment: .top)],
                                spacing: 10
                            ) {
                                ForEach(profileSignalCards(from: profile.signals), id: \.title) { item in
                                    profileSignalPill(item)
                                }
                            }
                        }
                    }
                    if let placement = appState.placement?.placement {
                        MacPanel(compact: true) {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Why this placement")
                                    .font(MacType.section)
                                    .foregroundStyle(MacPalette.ink)
                                Text("You’re placed in \(placement.primaryCircle.name) because:")
                                    .font(MacType.body)
                                    .foregroundStyle(MacPalette.muted)
                                if !placement.fitReasons.isEmpty {
                                    VStack(alignment: .leading, spacing: 6) {
                                        ForEach(Array(placement.fitReasons.prefix(3).enumerated()), id: \.offset) { index, reason in
                                            HStack(alignment: .top, spacing: 10) {
                                                Image(systemName: ["person.2", "target", "mountain.2"][index])
                                                    .font(MacType.iconSmall)
                                                    .foregroundStyle(MacPalette.accent)
                                                    .frame(width: 30, height: 30)
                                                    .background(MacPalette.accentSoft, in: Circle())
                                                    .accessibilityHidden(true)
                                                Text(reason)
                                                    .font(MacType.body)
                                                    .foregroundStyle(MacPalette.ink)
                                                    .fixedSize(horizontal: false, vertical: true)
                                            }
                                        }
                                    }
                                }
                                if !placement.sourceReflectionSignals.isEmpty {
                                    let summary = (profile.profileSummary ?? "")
                                        .trimmingCharacters(in: .whitespacesAndNewlines)
                                    let reflections = placement.sourceReflectionSignals
                                        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                                        .filter { !$0.isEmpty && $0.caseInsensitiveCompare(summary) != .orderedSame }
                                    if !reflections.isEmpty {
                                        VStack(alignment: .leading, spacing: 8) {
                                            Text("Source reflection signals")
                                                .font(MacType.small.weight(.semibold))
                                            tagWrap(reflections)
                                        }
                                    }
                                }
                                if let synthesizedAt = profile.synthesizedAt, !synthesizedAt.isEmpty {
                                    Text("Profile synthesized \(LikemindedDate.short(synthesizedAt))")
                                        .font(MacType.small)
                                        .foregroundStyle(MacPalette.muted)
                                }
                                Text("These reasons explain your circle placement. They are not proof for each individual personality signal.")
                                    .font(MacType.small)
                                    .foregroundStyle(MacPalette.muted)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }

                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            } else if appState.isSignedIn {
                MacPanel(title: appState.isLoading ? "Loading profile..." : "Profile not ready", compact: true) {
                    Text(appState.loadError ?? "Complete your voice profile to see your placement, interests, and private signals here.")
                        .font(MacType.body)
                        .foregroundStyle(MacPalette.muted)
                    Button("Start profile setup") {
                        navigate?(.profileOnboarding)
                    }
                    .buttonStyle(MacPrimaryButtonStyle())
                    .accessibilityLabel("Start profile setup")
                }
            } else {
                Text("Sign in to view your profile")
                    .font(MacType.body)
                    .foregroundStyle(MacPalette.muted)
            }
        }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .task {
            if appState.isSignedIn {
                await appState.loadCurrentProfile()
                await appState.loadCurrentPlacement()
                await appState.fetchCircles()
                await appState.fetchMeetings()
                await appState.fetchSoulmateStatus()
            }
        }
    }

    private func profileCard(name: String, location: String, profile: UserProfile, editing: Bool) -> some View {
        let gender = profile.basicInfo?.gender
        return MacPanel(compact: true) {
            VStack(spacing: 8) {
                MacProfilePortrait(assetName: "", size: 88, displayName: name)
                    .padding(.top, 6)
                Text(name)
                    .font(MacType.title)
                    .foregroundStyle(MacPalette.ink)
                Label(location, systemImage: "mappin")
                    .font(MacType.body)
                    .foregroundStyle(MacPalette.muted)
                            Label("Voice-informed profile", systemImage: "waveform")
                    .font(MacType.small.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .foregroundStyle(MacPalette.accent)
                    .background(MacPalette.accentSoft, in: Capsule())
                if let summary = profile.profileSummary, !summary.isEmpty {
                    Text(summary)
                        .font(MacType.body)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(MacPalette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 4)
                }
                if editing {
                    Button("Done") {
                        navigate?(.myProfile)
                    }
                    .frame(maxWidth: .infinity)
                    .buttonStyle(MacPrimaryButtonStyle())
                    .accessibilityLabel("Done")
                } else {
                    Button {
                        navigate?(.profileEdit)
                    } label: {
                        Label("Edit profile", systemImage: "square.and.pencil")
                            .font(MacType.button)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(MacPrimaryButtonStyle())
                    .accessibilityLabel("Edit profile")

                    Button {
                        shouldHoldProfileInterviewStep = true
                        profileOnboardingStep = 2
                        navigate?(.profileOnboarding)
                    } label: {
                        Label("Re-interview", systemImage: "arrow.clockwise")
                            .font(MacType.button)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(MacSecondaryButtonStyle())
                    .accessibilityLabel("Re-interview to update profile")
                }
            }
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity)
    }

    private func profileSignalPill(_ item: ProfileSignalLabel) -> some View {
        HStack(spacing: 10) {
            Image(systemName: profileSignalIcon(for: item.title))
                .font(LikemindedTypography.title3)
                .foregroundStyle(MacPalette.accent)
                .frame(width: 28, height: 28)
                .background(MacPalette.accentSoft, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(MacType.small.weight(.semibold))
                    .foregroundStyle(MacPalette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(1)
                Text(item.value)
                    .font(MacType.small)
                    .foregroundStyle(MacPalette.muted)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(MacPalette.background, in: Capsule())
        .overlay(Capsule().stroke(MacPalette.line, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    private var profilePlacementConcernCard: some View {
        // Editorial alert — dense, actionable; never a sparse empty panel with harness copy.
        MacPanel(compact: true) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(MacType.iconMedium)
                    .foregroundStyle(MacPalette.accent)
                    .frame(width: 36, height: 36)
                    .background(MacPalette.accentSoft.opacity(0.7), in: Circle())
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Circle feels off")
                        .font(MacType.section)
                        .foregroundStyle(MacPalette.ink)
                    Text(appState.displayPlacementConcern)
                        .font(MacType.body)
                        .foregroundStyle(MacPalette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("A short re-interview refreshes placement signals, or open Circles to request another refresh.")
                        .font(MacType.small)
                        .foregroundStyle(MacPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)

                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: 6) {
                        Button {
                            showPlacementConcernDetails = false
                            shouldHoldProfileInterviewStep = true
                            profileOnboardingStep = 2
                            navigate?(.profileOnboarding)
                        } label: {
                            Label("Re-interview for placement", systemImage: "waveform")
                                .font(MacType.button)
                        }
                        .buttonStyle(MacPrimaryButtonStyle())
                        .accessibilityLabel("Start re-interview")

                        Button {
                            showPlacementConcernDetails = false
                            navigate?(.circlesRoom)
                        } label: {
                            Text("Open Circles")
                                .font(MacType.button)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(MacPalette.background, in: Capsule())
                                .overlay(Capsule().stroke(MacPalette.line, lineWidth: 1))
                                .foregroundStyle(MacPalette.ink)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Open Circles")
                    }

            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Circle feels off")
        .accessibilityValue(appState.displayPlacementConcern)
    }

    private func saveRecapNote(_ meeting: Meeting?) async {
        guard let meeting else { return }
        isSavingRecapNote = true
        await appState.saveMeetingRecapNote(meetingId: meeting.id, note: recapNote)
        recapNoteStatus = appState.meetingError == nil ? "Saved" : appState.meetingError
        isSavingRecapNote = false
    }

    // MARK: - 10. soulmateOverview (legacy route aliases soulmateDiscover)

    // MARK: - 11. soulmateDiscover

    private var soulmateDiscover: some View {
        VStack(alignment: .leading, spacing: 18) {
            if !appState.hasLoadedSoulmateStatus && appState.isLoadingSoulmate {
                MacPanel(compact: true) {
                    HStack(spacing: 12) {
                        ProgressView()
                        Text("Loading Soulmate…")
                            .font(MacType.body)
                            .foregroundStyle(MacPalette.muted)
                    }
                }
            } else if !appState.hasLoadedSoulmateStatus, let error = appState.soulmateError {
                MacPanel(title: "Soulmate unavailable", compact: true) {
                    Text(error)
                        .font(MacType.body)
                        .foregroundStyle(MacPalette.muted)
                    Button("Retry") {
                        Task { await appState.fetchSoulmateStatus() }
                    }
                    .buttonStyle(MacPrimaryButtonStyle())
                    .tint(MacPalette.accent)
                }
            } else if !appState.soulmateEnabled {
                MacPanel(title: "Soulmate is off", compact: true) {
                    Text("Soulmate is off. Turn it on from Profile → Soulmate settings to see mutual connections after meetups.")
                        .font(MacType.body)
                        .foregroundStyle(MacPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("Open Soulmate settings") {
                        appState.requestedSettingsPane = MacSettingsPane.soulmate.rawValue
                        navigate?(.settingsSoulmate)
                    }
                    .buttonStyle(MacPrimaryButtonStyle())
                    .tint(MacPalette.accent)
                    .accessibilityLabel("Open Soulmate settings")
                }
            } else {
                if let error = appState.soulmateError, appState.soulmateMatches.isEmpty {
                    MacPanel(title: "Matches unavailable", compact: true) {
                        Text(error)
                            .font(MacType.body)
                            .foregroundStyle(MacPalette.muted)
                        Button("Retry") {
                            Task { await appState.fetchSoulmateStatus() }
                        }
                        .buttonStyle(MacPrimaryButtonStyle())
                        .tint(MacPalette.accent)
                    }
                } else if appState.soulmateMatches.isEmpty {
                    MacPanel(compact: true) {
                        LMEditorialEmptyState(
                            title: "No mutual matches yet.",
                            message: "After a meetup, a connection appears here only when you both privately choose each other."
                        )
                        if !appState.soulmatePendingSelections.isEmpty {
                            Text("A post-meet choice is waiting. Selection is not available in the Mac app yet; nothing is shared unless both people choose each other.")
                                .font(MacType.small)
                                .foregroundStyle(MacPalette.muted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                } else if let featured = appState.soulmateMatches.first {
                    HStack(alignment: .top, spacing: 12) {
                        Group {
                            if deferredSoulmateMatchId == featured.matchId {
                                soulmateDeferredMatchPlate(featured)
                            } else {
                                soulmateFeaturedMatchPlate(featured)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                        if appState.soulmateMatches.count > 1 {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Other thoughtful possibilities")
                                    .font(MacType.section)
                                    .foregroundStyle(MacPalette.ink)
                                MacPagedCollection(items: Array(appState.soulmateMatches.dropFirst()), pageSize: 4) { match in
                                    soulmateMatchCard(match)
                                        .accessibilityElement(children: .contain)
                                }
                            }
                            .frame(width: 268)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .task {
            if appState.isSignedIn && !appState.hasLoadedSoulmateStatus {
                await appState.fetchSoulmateStatus()
            }
        }
        .task(id: appState.soulmateMatches.first?.matchId) {
            await loadFeaturedSoulmateMatchDetail()
        }
    }

    private func soulmateFeaturedMatchPlate(_ match: SoulmateMatch) -> some View {
        let detail = soulmateMatchDetail?.matchId == match.matchId ? soulmateMatchDetail : nil
        let reasons = soulmateConnectionReasons(for: match, detail: detail)
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("This week's introduction.")
                        .font(LMType.screenTitle)
                        .tracking(LMType.screenTitleTracking)
                        .foregroundStyle(LMColor.inkPrimary)
                    Text("A slower way to meet someone, shaped by how you connect.")
                        .font(LMType.body)
                        .foregroundStyle(LMColor.inkSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                LMMutualReveal(
                    selfName: appState.profile?.basicInfo?.name ?? "You",
                    matchName: match.name
                ) {
                    EmptyView()
                }
                .frame(width: 180)
            }
            HStack(alignment: .top, spacing: 10) {
                LMMonogramAvatar(name: match.name, size: 52)
                VStack(alignment: .leading, spacing: 6) {
                    Text(match.name)
                        .font(LMType.screenTitle)
                        .foregroundStyle(LMColor.inkPrimary)
                    Text(soulmateMeetingLine(meetingId: match.meetingId, meetingDate: match.meetingDate))
                        .font(LMType.secondary)
                        .foregroundStyle(LMColor.inkSecondary)
                    LMVoiceNotePreview()
                    if let detail, !detail.interests.isEmpty {
                        FlowLayout(spacing: 6) {
                            ForEach(Array(detail.interests.prefix(4)), id: \.label) { interest in
                                LMChip(text: interest.label)
                            }
                            if detail.interests.count > 4 {
                                LMChip(text: "+\(detail.interests.count - 4)")
                            }
                        }
                    }
                    Text("Why you may connect")
                        .font(LMType.cardTitle)
                        .foregroundStyle(LMColor.inkPrimary)
                    ForEach(Array(reasons.prefix(2).enumerated()), id: \.offset) { _, reason in
                        Label(reason.text, systemImage: reason.icon)
                            .font(LMType.body)
                            .foregroundStyle(LMColor.inkPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Button {
                        selectedSoulmateMatchId = match.matchId
                        soulmateMatchDetailError = nil
                        navigate?(.soulmateDetail)
                    } label: {
                        Text("View introduction")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(LMPrimaryButtonStyle())
                    .accessibilityLabel("Open introduction with \(match.name)")

                    LMDelayedReveal {
                        LMPairedActionRow {
                            Button {
                                selectedChatMatchId = match.matchId
                                navigate?(.messages)
                            } label: {
                                LMPairedSecondaryLabel(title: "Message", systemImage: "bubble.left")
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Message \(match.name)")
                            .accessibilityIdentifier("soulmate-message-\(match.matchId)")
                        } trailing: {
                            Button { deferredSoulmateMatchId = match.matchId } label: {
                                LMPairedSecondaryLabel(title: "Save", systemImage: "bookmark")
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Save")
                            .accessibilityIdentifier("soulmate-defer-introduction")
                        }
                    }

                    Label("Private until the choice was mutual.", systemImage: "lock")
                        .font(LMType.label)
                        .foregroundStyle(LMColor.inkSecondary)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: 760, alignment: .leading)
        .lmE1Card()
    }

    private func soulmateDeferredMatchPlate(_ match: SoulmateMatch) -> some View {
        HStack(spacing: 14) {
            Image(systemName: "heart")
                .font(MacType.icon)
                .foregroundStyle(MacPalette.accent)
                .frame(width: 44, height: 44)
                .background(MacPalette.accentSoft, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("Saved for later")
                    .font(MacType.button)
                    .foregroundStyle(MacPalette.ink)
                Text("\(match.name) stays available here.")
                    .font(MacType.small)
                    .foregroundStyle(MacPalette.muted)
            }
            Spacer()
            Button("Show introduction") { deferredSoulmateMatchId = nil }
                .font(MacType.button)
                .foregroundStyle(MacPalette.accent)
                .buttonStyle(.plain)
        }
        .padding(18)
        .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(MacPalette.line, lineWidth: 1))
    }

    private func soulmateConnectionReasons(
        for match: SoulmateMatch,
        detail: SoulmateMatchDetail?
    ) -> [(icon: String, text: String)] {
        let theirInterests = detail?.interests.map(\.label) ?? []
        let mine = Set(appState.profile?.interests.map { $0.label.lowercased() } ?? [])
        let shared = theirInterests.filter { mine.contains($0.lowercased()) }
        var reasons: [(String, String)] = []
        if !shared.isEmpty {
            reasons.append(("sparkles", "You both care about \(shared.prefix(2).joined(separator: " and "))."))
        }
        reasons.append(("person.2", "You both privately chose each other."))
        return Array(reasons.prefix(3))
    }

    private func loadFeaturedSoulmateMatchDetail() async {
        guard let match = appState.soulmateMatches.first else {
            soulmateMatchDetail = nil
            return
        }
        if selectedSoulmateMatchId != match.matchId {
            selectedSoulmateMatchId = match.matchId
            soulmateMatchDetail = nil
        }
        await loadSelectedSoulmateMatchDetail()
    }

    private func soulmateMatchCard(_ match: SoulmateMatch) -> some View {
        Button {
            selectedSoulmateMatchId = match.matchId
            soulmateMatchDetail = nil
            soulmateMatchDetailError = nil
            navigate?(.soulmateDetail)
        } label: {
            HStack(spacing: 8) {
                Text(matchInitials(match.name))
                    .font(MacType.roundedInitials)
                    .foregroundStyle(MacPalette.accent)
                    .frame(width: 48, height: 48)
                    .background(MacPalette.accentSoft, in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(match.name)
                        .font(MacType.button)
                        .foregroundStyle(MacPalette.ink)
                    Text(soulmateMeetingLine(meetingId: match.meetingId, meetingDate: match.meetingDate))
                        .font(MacType.small)
                        .foregroundStyle(MacPalette.muted)
                    Text("Mutual choice")
                        .font(MacType.small)
                        .foregroundStyle(MacPalette.muted)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(MacType.iconSmall)
                    .foregroundStyle(MacPalette.muted)
                    .accessibilityHidden(true)
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(MacPalette.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Open match with \(match.name)")
        .accessibilityValue("You both chose to connect after a shared meetup.")
    }

    private func matchInitials(_ name: String) -> String {
        let parts = name.split(separator: " ").prefix(2)
        let initials = parts.compactMap(\.first).map(String.init).joined()
        return initials.isEmpty ? "?" : initials.uppercased()
    }

    private func soulmateMeetingLine(meetingId: String, meetingDate: String?) -> String {
        let meeting = (appState.pastMeetings + appState.upcomingMeetings).first(where: { $0.id == meetingId })
        let title = meeting?.title ?? "Meetup"
        let date = meetingDate ?? meeting?.scheduledAt
        return date.map { "\(title) · \(LikemindedDate.short($0))" } ?? title
    }

    // MARK: - 12. soulmateDetail

    private var soulmateDetail: some View {
        let selectedMatch = selectedSoulmateMatchId.flatMap { selectedId in
            appState.soulmateMatches.first(where: { $0.matchId == selectedId })
        } ?? appState.soulmateMatches.first
        return Group {
            if appState.isLoadingSoulmate || isLoadingSoulmateMatchDetail {
                MacPanel(compact: true) {
                    HStack(spacing: 12) {
                        ProgressView()
                        Text("Loading mutual match…")
                            .font(MacType.body)
                            .foregroundStyle(MacPalette.muted)
                    }
                }
            } else if !appState.hasLoadedSoulmateStatus, let error = appState.soulmateError {
                MacPanel(title: "Match unavailable", compact: true) {
                    Text(error)
                        .font(MacType.body)
                        .foregroundStyle(MacPalette.muted)
                    Button("Retry") {
                        Task {
                            await appState.fetchSoulmateStatus()
                            await loadSelectedSoulmateMatchDetail()
                        }
                    }
                    .buttonStyle(MacPrimaryButtonStyle())
                    .tint(MacPalette.accent)
                }
            } else if !appState.hasLoadedSoulmateStatus {
                MacPanel(title: "Match unavailable", compact: true) {
                    Text("Soulmate status has not loaded yet.")
                        .font(MacType.body)
                        .foregroundStyle(MacPalette.muted)
                }
            } else if let error = soulmateMatchDetailError {
                MacPanel(title: "Match unavailable", compact: true) {
                    Text(error)
                        .font(MacType.body)
                        .foregroundStyle(MacPalette.muted)
                    Button("Retry") {
                        Task { await loadSelectedSoulmateMatchDetail() }
                    }
                    .buttonStyle(MacPrimaryButtonStyle())
                    .tint(MacPalette.accent)
                }
            } else if let match = selectedMatch {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 10) {
                        MacPagedCollection(items: appState.soulmateMatches, pageSize: 6) { item in
                            Button {
                                selectedSoulmateMatchId = item.matchId
                                soulmateMatchDetail = nil
                            } label: {
                                HStack(spacing: 10) {
                                    LMMonogramAvatar(name: item.name, size: 36)
                                    Text(item.name)
                                        .font(LMType.cardTitle)
                                        .foregroundStyle(LMColor.inkPrimary)
                                    Spacer()
                                }
                                .padding(10)
                                .background(item.matchId == match.matchId ? LMColor.accentTint : LMColor.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .frame(width: 240)

                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .center, spacing: 10) {
                            LMMonogramAvatar(name: match.name, size: 72)
                            VStack(alignment: .leading, spacing: 6) {
                                Text(match.name)
                                    .font(LMType.screenTitle)
                                    .foregroundStyle(LMColor.inkPrimary)
                                Text(soulmateMeetingLine(meetingId: match.meetingId, meetingDate: match.meetingDate))
                                    .font(LMType.secondary)
                                    .foregroundStyle(LMColor.inkSecondary)
                            }
                        }
                        LMVoiceNotePreview()
                        Text("You met in the same meetup and both selected each other privately. That mutual choice created this match.")
                            .font(LMType.body)
                            .lineSpacing(LMType.bodyLineSpacing)
                            .foregroundStyle(LMColor.inkPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        soulmateInterestsPanel(
                            detail: soulmateMatchDetail?.matchId == match.matchId ? soulmateMatchDetail : nil
                        )
                        LMPairedActionRow {
                            Button {
                                selectedChatMatchId = match.matchId
                                navigate?(.messages)
                            } label: {
                                LMPairedPrimaryLabel(title: "Message", systemImage: "bubble.left")
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Message \(match.name)")
                        } trailing: {
                            Button {} label: {
                                LMPairedSecondaryLabel(title: "Save", systemImage: "bookmark")
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Save")
                        }
                    }
                    .frame(maxWidth: 580, alignment: .leading)
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)
            } else {
                MacPanel(title: "Match unavailable", compact: true) {
                    Text("This mutual match is no longer available. Return to your matches and choose another connection.")
                        .font(MacType.body)
                        .foregroundStyle(MacPalette.muted)
                    Button("Back to matches") {
                        navigate?(.soulmateDiscover)
                    }
                    .buttonStyle(.bordered)
                }
            }
        }
        .task(id: "\(appState.isSignedIn)-\(selectedSoulmateMatchId ?? "")-\(appState.soulmateMatches.map(\.matchId).joined(separator: ","))") {
            guard appState.isSignedIn else { return }
            await appState.fetchSoulmateStatus()
            if selectedSoulmateMatchId == nil
                || !appState.soulmateMatches.contains(where: { $0.matchId == selectedSoulmateMatchId }) {
                selectedSoulmateMatchId = appState.soulmateMatches.first?.matchId
            }
            await loadSelectedSoulmateMatchDetail()
        }
    }

    @ViewBuilder
    private func soulmateInterestsPanel(detail: SoulmateMatchDetail?) -> some View {
        if let detail {
            let theirInterests = detail.interests.map(\.label)
            if !theirInterests.isEmpty {
                MacPanel(title: "Their interests") {
                    tagWrap(theirInterests)
                }
            } else {
                MacPanel(title: "Interests") {
                    Text("Interests are not available for this match.")
                        .font(MacType.body)
                        .foregroundStyle(MacPalette.muted)
                }
            }
        } else {
            MacPanel(title: "Interests") {
                Text("Interests are not available for this match.")
                    .font(MacType.body)
                    .foregroundStyle(MacPalette.muted)
            }
        }
    }

    private func loadSelectedSoulmateMatchDetail() async {
        let matchId = selectedSoulmateMatchId ?? appState.soulmateMatches.first?.matchId
        guard let matchId,
              appState.soulmateMatches.contains(where: { $0.matchId == matchId }) else {
            soulmateMatchDetail = nil
            soulmateMatchDetailError = nil
            return
        }
        if selectedSoulmateMatchId != matchId {
            selectedSoulmateMatchId = matchId
        }
        isLoadingSoulmateMatchDetail = true
        soulmateMatchDetailError = nil
        defer { isLoadingSoulmateMatchDetail = false }
        do {
            let detail = try await appState.fetchSoulmateMatchDetail(id: matchId)
            guard detail.matchId == matchId else {
                soulmateMatchDetail = nil
                soulmateMatchDetailError = "The selected match could not be verified."
                return
            }
            soulmateMatchDetail = detail
        } catch {
            soulmateMatchDetail = nil
            soulmateMatchDetailError = "This mutual match could not be loaded."
        }
    }

    private func chatDisplayName(_ raw: String) -> String {
        if MacMessagesFixtures.isActive {
            if raw.localizedCaseInsensitiveContains("gurusharan") { return "Arjun" }
            if raw.localizedCaseInsensitiveContains("priya") { return "Meera" }
            if raw.localizedCaseInsensitiveContains("vivek") { return "Vikram" }
        }
        if raw.contains("&") || raw.contains("'") {
            return raw
        }
        return raw.components(separatedBy: " ").first ?? raw
    }

    private func chatRelationshipLine(for match: SoulmateMatch) -> String {
        let meetLine = soulmateMeetingLine(meetingId: match.meetingId, meetingDate: match.meetingDate)
        if meetLine.contains("·") {
            let title = meetLine.split(separator: "·").first.map { String($0).trimmingCharacters(in: .whitespaces) } ?? meetLine
            return "Met in \(title)"
        }
        if !meetLine.isEmpty { return "Met in \(meetLine)" }
        return "Mutual match from a meetup"
    }

    private func chatMatchSortIndex(_ raw: String) -> Int {
        let display = chatDisplayName(raw)
        let order = MacMessagesFixtures.isActive
            ? ["Ananya", "Jazz & Music Community", "Meera", "Rohan", "Writers' Corner", "Arjun"]
            : ["Arjun", "Meera", "Rohan", "Ananya", "Vikram", "Priya"]
        return order.firstIndex(of: display) ?? 99
    }

    // MARK: - 13. communityMembers

    private var communityMembers: some View {
        let community = communityMembersCommunity
        let rosterCount = displayedCommunityMemberCount(for: community)
        return HStack(alignment: .top, spacing: 0) {
            communityMembersSidebar(community: community, rosterCount: rosterCount)
                .frame(width: 320)
            communityMembersRoster(community: community, rosterCount: rosterCount)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(.leading, 24)
                .padding(.trailing, 8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .task(id: "\(selectedCommunityId ?? "auto")-\(appState.isSignedIn)-\(appState.joinedCommunities.count)-\(appState.communities.count)") {
            #if DEBUG
            if !appState.isSignedIn {
                await appState.signInForLocalValidationIfNeeded()
            }
            #endif
            guard appState.isSignedIn else { return }
            if appState.joinedCommunities.isEmpty && appState.communities.isEmpty {
                await appState.fetchCommunities()
            }
            if selectedCommunityId == nil
                || !appState.joinedCommunities.contains(where: { $0.id == selectedCommunityId }) {
                selectedCommunityId = preferredCommunityMembersId
            }
            let communityId = selectedCommunityId ?? preferredCommunityMembersId
            await appState.fetchCommunityMembers(id: communityId)
        }
    }

    private var preferredCommunityMembersId: String {
        if appState.joinedCommunities.contains(where: { $0.id == "jazz-music" }) {
            return "jazz-music"
        }
        return appState.joinedCommunities.first?.id
            ?? appState.communities.first?.id
            ?? "jazz-music"
    }

    private var communityMembersCommunity: Community {
        if let selectedCommunity {
            return selectedCommunity
        }
        if let preferred = (appState.joinedCommunities + appState.communities)
            .first(where: { $0.id == preferredCommunityMembersId }) {
            return preferred
        }
        return Community(
            id: "jazz-music",
            name: "Jazz Music",
            summary: "Listeners and players exploring jazz records, history, and taste.",
            themes: ["Jazz", "Listening", "Music"],
            meetingFormat: "Saturday listening session",
            membersCount: 18
        )
    }

    private func displayedCommunityMemberCount(for community: Community) -> Int {
        let loaded = appState.communityMembers.count
        if loaded > 0 { return loaded }
        return community.membersCount
    }

    private func communityMembersSidebar(community: Community?, rosterCount: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                Text(community?.name ?? "Community")
                    .font(MacType.section)
                    .foregroundStyle(MacPalette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Label("\(rosterCount) members · Private", systemImage: "lock.fill")
                    .font(MacType.small)
                    .foregroundStyle(MacPalette.muted)
            }
            .padding(.bottom, 22)

            VStack(alignment: .leading, spacing: 4) {
                communitySidebarNavRow("About", icon: "info.circle") {
                    openCommunitySection("Upcoming")
                }
                communitySidebarNavRow("Events", icon: "calendar") {
                    openCommunitySection("Upcoming")
                }
                communitySidebarNavRow("Members", icon: "person.3.fill", isSelected: true) {}
                communitySidebarNavRow("Resources", icon: "folder") {
                    openCommunitySection("Resources")
                }
                communitySidebarNavRow("Highlights", icon: "star") {
                    openCommunitySection("Highlights")
                }
                communitySidebarNavRow("Settings", icon: "gearshape") {
                    showCommunityOptions = true
                }
            }

            Spacer(minLength: 20)

            ZStack(alignment: .bottomLeading) {
                DoodleCover(
                    assetName: DoodleArt.community(community?.id ?? "jazz-music"),
                    height: 128,
                    cornerRadius: 14,
                    scrimStyle: .bottomBand
                )
                Text("Good music. Great people.\nMeaningful connections.")
                    .font(MacType.small.weight(.semibold))
                    .foregroundStyle(LikemindedPalette.inverseText)
                    .doodleOverlayText()
                    .padding(14)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(22)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(MacPalette.line, lineWidth: 1)
        )
        .accessibilityLabel("Members section")
    }

    private func communitySidebarNavRow(
        _ title: String,
        icon: String,
        isSelected: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(MacType.button)
                .foregroundStyle(isSelected ? MacPalette.accent : MacPalette.ink)
                .padding(.vertical, 9)
                .padding(.horizontal, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    isSelected ? MacPalette.accentSoft.opacity(0.55) : Color.clear,
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
    }

    private func openCommunitySection(_ tab: String) {
        if let community = selectedCommunity {
            selectedCommunityId = community.id
        }
        communityDetailTab = tab
        navigate?(.communityDetail)
    }

    private func communityMembersRoster(community: Community?, rosterCount: Int) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Members")
                .font(MacType.section)
                .foregroundStyle(MacPalette.ink)

            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(MacPalette.muted)
                    TextField("Search members", text: $memberSearch)
                        .font(MacType.body)
                        .textFieldStyle(.plain)
                        .accessibilityLabel("Search members")
                }
                .padding(10)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(MacPalette.line, lineWidth: 1))

                HStack(spacing: 6) {
                    ForEach(["All", "Active now", "Most active"], id: \.self) { filter in
                        Button { memberActivityFilter = filter } label: {
                            MacPill(text: filter, isSelected: memberActivityFilter == filter)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(filter) members filter")
                        .accessibilityValue(memberActivityFilter == filter ? "Selected" : "Not selected")
                    }
                    Spacer(minLength: 8)
                }

                Text("\(rosterCount) member\(rosterCount == 1 ? "" : "s")")
                    .font(MacType.small.weight(.semibold))
                    .foregroundStyle(MacPalette.muted)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(MacPalette.surface, in: Capsule())
                    .overlay(Capsule().stroke(MacPalette.line, lineWidth: 1))
                    .accessibilityLabel("All members")

                Button {
                    memberActivityFilter = "All"
                    memberSearch = ""
                } label: {
                    Image(systemName: "line.3.horizontal.decrease.circle")
                        .font(MacType.button)
                        .foregroundStyle(MacPalette.muted)
                        .padding(8)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Filter reset")
                .accessibilityHint("Clears member search and activity filter")
            }

            VStack(spacing: 8) {
                if appState.communityMembers.isEmpty {
                    Text("No members have joined this community yet.")
                        .font(MacType.body)
                        .foregroundStyle(MacPalette.muted)
                        .padding(.vertical, 12)
                } else if filteredCommunityMembers.isEmpty {
                    Text("No members match “\(memberSearch)”.")
                        .font(MacType.body)
                        .foregroundStyle(MacPalette.muted)
                        .padding(.vertical, 12)
                } else {
                    ForEach(Array(filteredCommunityMembers.enumerated()), id: \.element.userId) { index, member in
                        communityMemberRow(member, index: index, community: community)
                    }
                }
            }
        }
        .sheet(isPresented: $showCommunityOptions) {
            communityOptionsSheet(community: community)
        }
    }

    private func communityMemberRow(_ member: CommunityMember, index: Int, community: Community?) -> some View {
        let roleLine = communityMemberRoleLine(member, community: community)
        let activity = communityMemberActivityLabel(index: index)
        let isOnline = index < 2
        return HStack(spacing: 12) {
            DoodlePortrait(assetName: "", size: 40, displayName: member.name)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(member.name)
                        .font(MacType.button)
                    if isOnline {
                        Circle()
                            .fill(MacPalette.accent)
                            .frame(width: 7, height: 7)
                            .accessibilityHidden(true)
                    }
                }
                Text(roleLine)
                    .font(MacType.small)
                    .foregroundStyle(MacPalette.muted)
            }
            Spacer()
            Text(activity)
                .font(MacType.small)
                .foregroundStyle(MacPalette.muted)
        }
        .padding(10)
        .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(MacPalette.line, lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(member.name), \(roleLine), \(activity)")
    }

    private func communityMemberRoleLine(_ member: CommunityMember, community: Community?) -> String {
        let theme = community?.themes.first ?? "Member"
        let gender = member.gender.map { $0.capitalized } ?? "Member"
        return "\(theme) · \(gender)"
    }

    private func communityMemberActivityLabel(index: Int) -> String {
        switch index {
        case 0, 1: return "Active now"
        case 2: return "Active 1h ago"
        default: return "Active \(index)h ago"
        }
    }

    private var filteredCommunityMembers: [CommunityMember] {
        let query = memberSearch.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return appState.communityMembers.enumerated().compactMap { index, member in
            switch memberActivityFilter {
            case "Active now" where index >= 2:
                return nil
            case "Most active" where index >= 3:
                return nil
            default:
                break
            }
            if !query.isEmpty {
                let matchesName = member.name.lowercased().contains(query)
                let matchesGender = member.gender?.lowercased().contains(query) ?? false
                if !matchesName && !matchesGender { return nil }
            }
            return member
        }
    }

    private func memberRow(_ name: String, gender: String?, role: String) -> some View {
        HStack(spacing: 12) {
            DoodlePortrait(assetName: "", size: 32, displayName: name)
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(MacType.button)
                Text(role)
                    .font(MacType.small)
                    .foregroundStyle(MacPalette.muted)
            }
            Spacer()
        }
        .padding(8)
        .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(MacPalette.line, lineWidth: 1))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(name), \(role)")
    }

    // MARK: - 14. createEvent

    private var createEvent: some View {
        VStack(alignment: .leading, spacing: 0) {
        ScrollView(.vertical) {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    Text(screen.title)
                        .font(MacType.title)
                        .foregroundStyle(MacPalette.ink)
                    Text(screen.subtitle)
                        .font(MacType.body)
                        .foregroundStyle(MacPalette.muted)
                        .frame(maxWidth: 520, alignment: .leading)
                    Spacer(minLength: 0)
                }
                HStack(spacing: 10) {
                    compactEventTypePill("Meetup", icon: "person.3")
                    compactEventTypePill("Listening Session", icon: "waveform")
                    compactEventTypePill("Jam Session", icon: "music.note")
                }
            }

            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    labeledTextField("Event name", text: $eventName, placeholder: "Saturday Jazz Listening Session")
                    HStack(spacing: 8) {
                        labeledTextField("Date", text: $eventDate, placeholder: "Sat, Jul 5, 2025")
                        labeledTextField("Time", text: $eventTime, placeholder: "7:00 PM")
                            .frame(width: 150)
                    }
                    labeledTextField("Location", text: $eventLocation, placeholder: "Location")
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Details")
                            .font(MacType.small.weight(.semibold))
                        TextField("What should people know?", text: $eventDetails, axis: .vertical)
                            .lineLimit(3...5)
                            .font(MacType.body)
                            .textFieldStyle(.plain)
                            .padding(8)
                            .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(MacPalette.line, lineWidth: 1))
                            .accessibilityLabel("Event details")
                    }
                    HStack(spacing: 8) {
                        eventSecondaryButton(eventCoverAdded ? "Cover added" : "Add cover", icon: "photo") {
                            eventCoverAdded = true
                            createEventStatus = "Jazz listening cover added to preview."
                        }
                        eventSecondaryButton(eventTagsAdded ? "Tags added" : "Add tags", icon: "tag") {
                            eventTagsAdded = true
                            createEventStatus = "Tags added from event type."
                        }
                    }
                    if let createEventStatus {
                        Text(createEventStatus)
                            .font(MacType.small)
                            .foregroundStyle(MacPalette.muted)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .topLeading)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Live preview")
                        .font(MacType.section)
                        .foregroundStyle(MacPalette.ink)
                    VStack(alignment: .leading, spacing: 8) {
                        DoodleCover(
                            assetName: eventPreviewCoverAsset,
                            height: 128,
                            cornerRadius: 14,
                            scrim: false
                        )
                        Text(eventName.isEmpty ? "Event name" : eventName)
                            .font(MacType.section)
                            .foregroundStyle(MacPalette.ink)
                        Label(eventDate.isEmpty ? "Date" : eventDate, systemImage: "calendar")
                            .font(MacType.small)
                            .foregroundStyle(MacPalette.muted)
                        Label(eventTime.isEmpty ? "Time" : eventTime, systemImage: "clock")
                            .font(MacType.small)
                            .foregroundStyle(MacPalette.muted)
                        Label(eventLocation.isEmpty ? "Location" : eventLocation, systemImage: "mappin.and.ellipse")
                            .font(MacType.small)
                            .foregroundStyle(MacPalette.muted)
                        if !eventDetails.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Divider()
                            Text(eventDetails)
                                .font(MacType.body)
                                .foregroundStyle(MacPalette.muted)
                                .lineLimit(5)
                        }
                        if eventTagsAdded {
                            HStack(spacing: 8) {
                                eventPreviewTag(eventType, filled: true)
                                eventPreviewTag("Community hosted", filled: false)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(MacPalette.line, lineWidth: 1)
                    )
                }
                .frame(width: 340)
                .frame(maxHeight: .infinity, alignment: .top)
            }
        }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        LMStickyFooter {
            Button(isCreatingEvent ? "Creating…" : "Create event") {
                submitEvent()
            }
            .buttonStyle(LMPrimaryButtonStyle())
            .disabled(isCreatingEvent || eventName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .accessibilityLabel("Create event")
        }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var eventPreviewCoverAsset: String {
        guard eventCoverAdded else { return DoodleArt.eventJazzListening }
        return DoodleArt.eventCover(eventType: eventType)
    }

    private func eventSecondaryButton(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: icon)
                .font(MacType.button)
                .foregroundStyle(MacPalette.ink)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(MacPalette.surface, in: Capsule())
                .overlay(Capsule().stroke(MacPalette.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    private func eventPreviewTag(_ title: String, filled: Bool) -> some View {
        HStack(spacing: 4) {
            if filled, title == "Meetup" {
                Image(systemName: "person.3")
            } else if !filled {
                Image(systemName: "star.fill")
            }
            Text(title)
        }
        .font(MacType.small.weight(.semibold))
        .foregroundStyle(filled ? MacPalette.onAccent : MacPalette.accent)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(filled ? MacPalette.accent : MacPalette.accentSoft.opacity(0.55), in: Capsule())
    }

    private func compactEventTypePill(_ title: String, icon: String) -> some View {
        Button { eventType = title } label: {
            Label(title, systemImage: icon)
                .font(MacType.button)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .foregroundStyle(eventType == title ? MacPalette.onAccent : MacPalette.ink)
                .background(eventType == title ? MacPalette.accent : MacPalette.surface, in: Capsule())
                .overlay(Capsule().stroke(eventType == title ? MacPalette.accent : MacPalette.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(eventType == title ? "Selected" : "Not selected")
    }

    private func eventTypeButton(_ title: String, icon: String, detail: String) -> some View {
        Button { eventType = title } label: {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(MacType.button)
                    Text(detail)
                        .font(MacType.small)
                        .foregroundStyle(MacPalette.muted)
                }
                Spacer()
            }
            .padding(12)
            .background(eventType == title ? MacPalette.accentSoft.opacity(0.7) : MacPalette.surface, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(eventType == title ? MacPalette.accent : MacPalette.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityValue(eventType == title ? "Selected" : "Not selected")
    }

    private func tagPill(_ title: String) -> some View {
        Text(title)
            .font(MacType.small.weight(.semibold))
            .foregroundStyle(MacPalette.accent)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(MacPalette.accentSoft.opacity(0.55), in: Capsule())
    }

    private func labeledTextField(_ label: String, text: Binding<String>, placeholder: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(MacType.small.weight(.semibold))
            TextField(placeholder, text: text)
                .font(MacType.body)
                .textFieldStyle(.plain)
                .padding(8)
                .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(MacPalette.line, lineWidth: 1))
                .accessibilityLabel(label)
        }
    }

    private func submitEvent() {
        let title = eventName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else {
            createEventStatus = "Add an event name before creating."
            return
        }
        isCreatingEvent = true
        createEventStatus = nil
        let targetId = selectedCommunity?.id ?? appState.joinedCommunities.first?.id ?? "community"
        Task {
            if let meeting = await appState.createMeeting(
                kind: "community",
                targetId: targetId,
                title: title,
                scheduledAt: buildEventScheduledAt(date: eventDate, time: eventTime),
                location: eventLocation,
                details: "\(eventType): \(eventDetails)"
            ) {
                selectedRecapMeetingId = meeting.id
                createEventStatus = "\(meeting.title) was created."
            } else {
                createEventStatus = appState.meetingError ?? "Event could not be created."
            }
            isCreatingEvent = false
        }
    }

    private func buildEventScheduledAt(date: String, time: String) -> String {
        if date.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil {
            let normalizedTime = time.contains(" ") ? "19:00" : (time.count == 5 ? time : "19:00")
            return "\(date)T\(normalizedTime):00+05:30"
        }
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.dateFormat = "EEE, MMM d, yyyy"
        guard let parsedDate = dateFormatter.date(from: date) else {
            return "2026-07-05T19:00:00+05:30"
        }
        let timeFormatter = DateFormatter()
        timeFormatter.locale = Locale(identifier: "en_US_POSIX")
        timeFormatter.dateFormat = "h:mm a"
        let parsedTime = timeFormatter.date(from: time) ?? parsedDate
        var parts = Calendar.current.dateComponents([.year, .month, .day], from: parsedDate)
        let timeParts = Calendar.current.dateComponents([.hour, .minute], from: parsedTime)
        parts.hour = timeParts.hour
        parts.minute = timeParts.minute
        guard let combined = Calendar.current.date(from: parts) else {
            return "2026-07-05T19:00:00+05:30"
        }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]
        iso.timeZone = TimeZone(secondsFromGMT: 19_800)
        return iso.string(from: combined)
    }

    private var createCommunity: some View {
        VStack(spacing: 0) {
        ScrollView(.vertical) {
        HStack(alignment: .top, spacing: 10) {
            MacPanel(title: "Community details", compact: true) {
                VStack(alignment: .leading, spacing: 8) {
                    // Same labeledTextField path as create-event so AX type/set-value
                    // binds SwiftUI state (plain TextField + mismatched label was flaky).
                    labeledTextField("Community name", text: $newCommunityName, placeholder: "Slow Sundays")
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Community summary")
                            .font(MacType.small.weight(.semibold))
                        TextField("What should this community help people do?", text: $newCommunitySummary, axis: .vertical)
                            .font(MacType.body)
                            .lineLimit(2...4)
                            .textFieldStyle(.plain)
                            .padding(8)
                            .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(MacPalette.line, lineWidth: 1))
                            .accessibilityLabel("Community summary")
                    }
                    labeledTextField("Community themes", text: $newCommunityThemes, placeholder: "Books, Rituals, Reflection")
                    if let createCommunityStatus {
                        Text(createCommunityStatus)
                            .font(MacType.small)
                            .foregroundStyle(MacPalette.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            MacPanel(title: "Preview", compact: true) {
                VStack(alignment: .leading, spacing: 10) {
                    DoodleCover(assetName: DoodleArt.community("draft"), height: 128, cornerRadius: 18, scrimStyle: .bottomBand)
                        .overlay(alignment: .bottomLeading) {
                            // Keep placeholder distinct from the form field AX label
                            // ("Community name") so CUA focus/type hits the TextField.
                            Text(newCommunityName.isEmpty ? "Untitled community" : newCommunityName)
                                .font(MacType.coverTitleSmall)
                                .foregroundStyle(LikemindedPalette.inverseText)
                                .doodleOverlayText()
                                .padding(16)
                                .accessibilityHidden(true)
                        }
                    Text(newCommunitySummary.isEmpty ? "Summary appears here as members browse communities." : newCommunitySummary)
                        .font(MacType.body)
                        .foregroundStyle(MacPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                    tagWrap(draftCommunityThemes)
                    HStack {
                        Label("Member-led discussion", systemImage: "person.2")
                            .font(MacType.small)
                            .foregroundStyle(MacPalette.muted)
                        Spacer()
                        MacPill(text: "Joined", isSelected: true)
                    }
                }
            }
        }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxWidth: .infinity, alignment: .leading)
        LMStickyFooter {
            Button(isCreatingCommunity ? "Creating" : "Create community") {
                submitCommunity()
            }
            .buttonStyle(LMPrimaryButtonStyle())
            .disabled(isCreatingCommunity || newCommunityName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || newCommunitySummary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .opacity(1)
            .accessibilityLabel("Create community")
            .accessibilityValue(createCommunityStatus ?? "Ready")
        }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var draftCommunityThemes: [String] {
        let themes = newCommunityThemes
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return themes.isEmpty ? ["Community", "Discussion"] : Array(themes.prefix(3))
    }

    private func submitCommunity() {
        let name = newCommunityName.trimmingCharacters(in: .whitespacesAndNewlines)
        let summary = newCommunitySummary.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !summary.isEmpty else {
            createCommunityStatus = "Add a name and summary before creating the community."
            return
        }
        isCreatingCommunity = true
        createCommunityStatus = nil
        Task {
            if let community = await appState.createCommunity(name: name, summary: summary, themes: draftCommunityThemes) {
                selectedCommunityId = community.id
                newCommunityName = ""
                newCommunitySummary = ""
                newCommunityThemes = ""
                createCommunityStatus = "\(community.name) was created and added to your communities."
                navigate?(.communityDetail)
            } else {
                createCommunityStatus = appState.communityError ?? "Community could not be created."
            }
            isCreatingCommunity = false
        }
    }

    // MARK: - 15. notifications (mockup plate 16: split Notifications + Activity panels)

    private var notifications: some View {
        HStack(alignment: .top, spacing: 18) {
            notificationsPanel
            activityPanel
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .task {
            await appState.fetchNotifications()
        }
    }

    private var notificationsPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Notifications")
                    .font(MacType.section)
                    .foregroundStyle(MacPalette.ink)
                Spacer()
                Button {
                    navigate?(.settingsSoulmate)
                } label: {
                    Image(systemName: "gearshape")
                        .font(MacType.iconSmall)
                        .foregroundStyle(MacPalette.accent)
                        .frame(width: 32, height: 32)
                        .background(MacPalette.accentSoft.opacity(0.55), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Notification settings")
            }

            HStack(spacing: 8) {
                ForEach(["All", "Unread", "Mentions"], id: \.self) { filter in
                    Button { notificationFilter = filter } label: {
                        MacPill(text: filter, isSelected: notificationFilter == filter)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(filter) notifications filter")
                    .accessibilityValue(notificationFilter == filter ? "Selected" : "Not selected")
                }
                Spacer()
            }

            ScrollView {
                if filteredNotifications.isEmpty {
                    LMEditorialEmptyState(
                        title: "All quiet.",
                        message: appState.notificationError ?? "No notifications in this filter."
                    )
                } else {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(groupedNotificationSections, id: \.title) { section in
                            VStack(alignment: .leading, spacing: 8) {
                                Text(section.title)
                                    .font(MacType.small.weight(.semibold))
                                    .foregroundStyle(MacPalette.muted)
                                ForEach(section.items) { item in
                                    Button {
                                        openNotification(item)
                                    } label: {
                                        notificationRow(item)
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(item.title)
                                }
                            }
                        }
                    }
                }
            }

            Spacer(minLength: 0)

            Button("Mark all as read") {
                appState.markNotificationsRead()
                notificationStatus = "All notifications marked read in this view."
            }
                .font(MacType.small.weight(.semibold))
                .foregroundStyle(MacPalette.accent)
                .buttonStyle(.plain)
                .underline()
                .accessibilityLabel("Mark all notifications as read")
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(MacPalette.line, lineWidth: 1))
    }

    private var activityPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Activity")
                .font(MacType.section)
                .foregroundStyle(MacPalette.ink)

            HStack(spacing: 8) {
                ForEach(["All", "Circles", "Communities"], id: \.self) { filter in
                    Button { activityFilter = filter } label: {
                        MacPill(text: filter, isSelected: activityFilter == filter)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(filter) activity filter")
                    .accessibilityValue(activityFilter == filter ? "Selected" : "Not selected")
                }
                Spacer()
            }

            // CTA above the activity list so it stays in CUA inventory (max ~50–80)
            // and on-screen hit targets — list rows were crowding it out of AX/--max.
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: "bell")
                        .font(LikemindedTypography.title2)
                        .foregroundStyle(MacPalette.accent)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Stay in the loop")
                            .font(MacType.button)
                        Text("Turn on desktop notifications so you never miss important updates.")
                            .font(MacType.small)
                            .foregroundStyle(MacPalette.muted)
                    }
                }
                HStack(spacing: 10) {
                    Button {
                        notificationStatus = "Desktop notifications enabled for this Mac session."
                    } label: {
                        Text("Enable desktop notifications")
                            .font(MacType.small.weight(.semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(MacPalette.accentSoft, in: Capsule())
                            .foregroundStyle(MacPalette.accent)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Enable desktop notifications")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityIdentifier("desktop-notif-cta")
                    .accessibilityValue(
                        notificationStatus?.contains("Desktop notifications enabled") == true
                            ? "Enabled"
                            : "Off"
                    )
                    Button("Refresh") {
                        Task {
                            await appState.fetchNotifications()
                            notificationStatus = "Notifications refreshed from backend."
                        }
                    }
                    .buttonStyle(MacSecondaryButtonStyle())
                    .accessibilityLabel("Refresh notifications")
                }
                if let notificationStatus {
                    Text(notificationStatus)
                        .font(MacType.small)
                        .foregroundStyle(MacPalette.muted)
                        .accessibilityLabel(notificationStatus)
                        .accessibilityIdentifier("desktop-notif-status")
                }
            }

            Divider()

            ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    if !filteredActivityItems.isEmpty {
                        Text("This week")
                            .font(MacType.small.weight(.semibold))
                            .foregroundStyle(MacPalette.muted)
                    }
                    if filteredActivityItems.isEmpty {
                        Text("No activity in this filter yet.")
                            .font(MacType.body)
                            .foregroundStyle(MacPalette.muted)
                            .padding(.vertical, 20)
                    } else {
                        VStack(spacing: 4) {
                            ForEach(filteredActivityItems) { item in
                                Button {
                                    openActivityItem(item)
                                } label: {
                                    activityRow(item)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(item.title)
                            }
                        }
                    }
                    Color.clear
                        .frame(height: 1)
                        .id("mac-activity-end")
                }
                .padding(.bottom, 36)
            }
            .onAppear {
                guard ProcessInfo.processInfo.arguments.contains("--likeminded-scroll-end") else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    proxy.scrollTo("mac-activity-end", anchor: .bottom)
                }
            }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(MacPalette.line, lineWidth: 1))
    }

    private struct NotificationSection {
        let title: String
        let items: [MacNotificationItem]
    }

    private var groupedNotificationSections: [NotificationSection] {
        let items = filteredNotifications
        let upcoming = items.filter { notificationSectionLabel(for: $0.createdAt) == "Upcoming" }
        let today = items.filter { notificationSectionLabel(for: $0.createdAt) == "Today" }
        let yesterday = items.filter { notificationSectionLabel(for: $0.createdAt) == "Yesterday" }
        let earlier = items.filter {
            let label = notificationSectionLabel(for: $0.createdAt)
            return label != "Upcoming" && label != "Today" && label != "Yesterday"
        }
        var sections: [NotificationSection] = []
        if !upcoming.isEmpty { sections.append(NotificationSection(title: "Upcoming", items: upcoming)) }
        if !today.isEmpty { sections.append(NotificationSection(title: "Today", items: today)) }
        if !yesterday.isEmpty { sections.append(NotificationSection(title: "Yesterday", items: yesterday)) }
        if !earlier.isEmpty { sections.append(NotificationSection(title: "Earlier", items: earlier)) }
        return sections
    }

    private func notificationSectionLabel(for iso: String?) -> String {
        guard let date = LikemindedDate.parse(iso) else { return "Earlier" }
        if date > Date() && !Calendar.current.isDateInToday(date) { return "Upcoming" }
        if Calendar.current.isDateInToday(date) { return "Today" }
        if Calendar.current.isDateInYesterday(date) { return "Yesterday" }
        return "Earlier"
    }

    private var filteredNotifications: [MacNotificationItem] {
        appState.notifications.filter { item in
            switch notificationFilter {
            case "Unread":
                return !appState.readNotificationIds.contains(item.id)
            case "Mentions":
                return item.kind == "mention"
            default:
                return true
            }
        }
    }

    private var filteredActivityItems: [MacNotificationItem] {
        appState.activityItems.filter { item in
            switch activityFilter {
            case "Circles":
                return item.kind == "meeting" || item.title.localizedCaseInsensitiveContains("circle")
            case "Communities":
                return item.kind == "community"
            default:
                return true
            }
        }
    }

    private func openNotification(_ item: MacNotificationItem) {
        appState.readNotificationIds.insert(item.id)
        switch item.kind {
        case "meeting":
            navigate?(.meetOverview)
        case "soulmate", "message":
            navigate?(.messages)
        default:
            break
        }
    }

    private func openActivityItem(_ item: MacNotificationItem) {
        switch item.kind {
        case "meeting":
            navigate?(.meetOverview)
        case "community":
            navigate?(.communitiesBrowse)
        default:
            break
        }
    }

    private func notificationRow(_ item: MacNotificationItem) -> some View {
        let unread = !appState.readNotificationIds.contains(item.id)
        return HStack(spacing: 12) {
            Image(systemName: item.kind == "mention" ? "at" : "bell")
                .font(LikemindedTypography.title3)
                .foregroundStyle(MacPalette.accent)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(MacType.button)
                    .foregroundStyle(unread ? MacPalette.ink : MacPalette.muted)
                if let detail = item.detail {
                    Text(detail)
                        .font(MacType.small)
                        .foregroundStyle(MacPalette.muted)
                        .lineLimit(1)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text(notificationTimeLabel(item.createdAt))
                    .font(MacType.small)
                    .foregroundStyle(MacPalette.muted)
                if unread {
                    Circle()
                        .fill(MacPalette.accent)
                        .frame(width: 7, height: 7)
                }
            }
        }
        .padding(10)
        .background(MacPalette.background, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(MacPalette.line, lineWidth: 1))
    }

    private func activityRow(_ item: MacNotificationItem) -> some View {
        HStack(spacing: 12) {
            MacAvatar(initials: activityAvatarInitials(for: item))
                .frame(width: 28, height: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.title)
                    .font(MacType.small.weight(.semibold))
                    .lineLimit(2)
                if let detail = item.detail {
                    Text(detail)
                        .font(MacType.small)
                        .foregroundStyle(MacPalette.muted)
                        .lineLimit(1)
                }
            }
            Spacer()
            Text(activityTimeLabel(item.createdAt))
                .font(MacType.small)
                .foregroundStyle(MacPalette.muted)
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 8)
    }

    private func activityAvatarInitials(for item: MacNotificationItem) -> String {
        if let detail = item.detail, let first = detail.first {
            return String(first).uppercased()
        }
        return String(item.title.prefix(1)).uppercased()
    }

    private func notificationTimeLabel(_ iso: String?) -> String {
        guard let iso else { return "Now" }
        if let date = LikemindedDate.parse(iso) {
            if Calendar.current.isDateInToday(date) {
                let formatter = DateFormatter()
                formatter.dateFormat = "h:mm a"
                return formatter.string(from: date)
            }
            if Calendar.current.isDateInYesterday(date) { return "Yesterday" }
        }
        return LikemindedDate.short(iso)
    }

    private func activityTimeLabel(_ iso: String?) -> String {
        guard let iso else { return "" }
        return LikemindedDate.short(iso)
    }

    // MARK: - 16. profileOnboarding

    private var profileOnboarding: some View {
        ScrollView(.vertical) {
        VStack(alignment: .leading, spacing: 10) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(LMColor.surfaceMuted)
                    Capsule()
                        .fill(LMColor.accent)
                        .frame(width: proxy.size.width * CGFloat(profileOnboardingStep) / 3)
                }
            }
            .frame(height: 3)

            Text(profileOnboardingStep == 2 ? "Tell us how you connect." : profileOnboardingStep == 3 ? "Join your first circle." : "What should we call you?")
                .font(LMType.screenTitle)
                .tracking(LMType.screenTitleTracking)
                .foregroundStyle(LMColor.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)

            Group {
                switch profileOnboardingStep {
                case 2:
                    profileVoiceStepPanel
                case 3:
                    profileJoinCircleStepPanel
                default:
                    profileBasicsStepPanel
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .scrollBounceBehavior(.basedOnSize)
        .task {
            if appState.isSignedIn {
                await appState.loadCurrentProfile()
                seedProfileDraftsFromAppState()
                await appState.loadCurrentPlacement()
                if let forced = Self.forcedProfileOnboardingStep() {
                    profileOnboardingStep = forced
                } else if shouldHoldProfileInterviewStep {
                    profileOnboardingStep = 2
                } else if ProcessInfo.processInfo.arguments.contains("--likeminded-force-onboarding") {
                    profileOnboardingStep = 1
                } else {
                    advanceOnboardingToPersistedProgress()
                }
            }
        }
        .onChange(of: appState.profile?.basicInfo?.name) { _, _ in
            seedProfileDraftsFromAppState()
        }
        .onChange(of: appState.isSignedIn) { _, signedIn in
            if signedIn {
                Task {
                    await appState.loadCurrentProfile()
                    seedProfileDraftsFromAppState()
                    await appState.loadCurrentPlacement()
                    if let forced = Self.forcedProfileOnboardingStep() {
                        profileOnboardingStep = forced
                    } else if shouldHoldProfileInterviewStep {
                        profileOnboardingStep = 2
                    } else if ProcessInfo.processInfo.arguments.contains("--likeminded-force-onboarding") {
                        profileOnboardingStep = 1
                    } else {
                        advanceOnboardingToPersistedProgress()
                    }
                }
            }
        }
        .onChange(of: appState.didPersistVoiceProfile) { _, didPersist in
            guard didPersist else { return }
            clearPersistedProfileInterview()
            profileOnboardingStep = 3
            voiceReflectionStatus = "Voice profile saved. Your circle is ready."
        }
        .task(id: screen) {
            guard screen == .profileOnboarding else { return }
            if let forced = Self.forcedProfileOnboardingStep() {
                profileOnboardingStep = forced
            } else if ProcessInfo.processInfo.arguments.contains("--likeminded-dev-profile-empty")
                || MacAppState.devProfileEmptyPreview {
                profileOnboardingStep = 2
            } else if ProcessInfo.processInfo.arguments.contains("--likeminded-force-onboarding") {
                profileOnboardingStep = 1
            }
            if appState.isSignedIn {
                appState.applyDevProfileEmptyPreviewIfNeeded()
            }
        }
        .onChange(of: screen) { _, destination in
            if destination != .profileOnboarding {
                shouldHoldProfileInterviewStep = false
            }
        }
    }

    private var profileBasicsStepPanel: some View {
        MacPanel(compact: true) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("About you")
                        .font(MacType.section)
                        .foregroundStyle(MacPalette.ink)
                    Text("Share a bit about yourself.")
                        .font(MacType.small)
                        .foregroundStyle(MacPalette.muted)
                }
                Spacer(minLength: 0)
                MacAvatar(initials: profileBasicsAvatarInitials, size: 44)
            }
            profileField(label: "What should we call you?", text: $draftProfileName, prompt: "Your name")
                .onChange(of: draftProfileName) { _, value in
                    if value.count > 80 { draftProfileName = String(value.prefix(80)) }
                }
            profileField(
                label: "Where are you based?",
                text: $draftProfileCity,
                prompt: "City",
                trailingIcon: "mappin"
            )
            .onChange(of: draftProfileCity) { _, value in
                if value.count > 80 { draftProfileCity = String(value.prefix(80)) }
            }
            VStack(alignment: .leading, spacing: 7) {
                Text("Birthday")
                    .font(MacType.small.weight(.semibold))
                HStack {
                    DatePicker(
                        "",
                        selection: $draftProfileDateOfBirth,
                        in: profileBirthDateRange,
                        displayedComponents: .date
                    )
                        .datePickerStyle(.compact)
                        .labelsHidden()
                        .accessibilityLabel("Birthday")
                    Spacer(minLength: 0)
                    Image(systemName: "calendar")
                        .font(MacType.body)
                        .foregroundStyle(MacPalette.muted)
                }
                .padding(12)
                .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(MacPalette.line, lineWidth: 1))
            }
            VStack(alignment: .leading, spacing: 10) {
                Text("What are you into? (Pick a few)")
                    .font(MacType.small.weight(.semibold))
                FlowLayout(spacing: 8) {
                    ForEach(onboardingInterestOptions, id: \.self) { interest in
                        onboardingInterestChip(interest)
                    }
                    ForEach(customOnboardingInterests, id: \.self) { interest in
                        onboardingInterestChip(interest)
                    }
                    Button {
                        isAddingCustomInterest.toggle()
                        if !isAddingCustomInterest { customInterestDraft = "" }
                    } label: {
                        Image(systemName: "plus")
                            .font(MacType.small.weight(.semibold))
                            .foregroundStyle(MacPalette.muted)
                            .frame(width: 34, height: 34)
                            .background(MacPalette.surface, in: Circle())
                            .overlay(Circle().stroke(MacPalette.line, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Add interest")
                }
                if isAddingCustomInterest {
                    HStack(spacing: 8) {
                        TextField("Add an interest", text: $customInterestDraft)
                            .textFieldStyle(.roundedBorder)
                            .onSubmit { addCustomInterest() }
                            .onChange(of: customInterestDraft) { _, value in
                                if value.count > 40 { customInterestDraft = String(value.prefix(40)) }
                            }
                            .accessibilityLabel("Custom interest")
                        Button("Add") { addCustomInterest() }
                            .buttonStyle(MacPrimaryButtonStyle())
                            .tint(MacPalette.accent)
                            .disabled(normalizedCustomInterest.isEmpty || isDuplicateCustomInterest || draftOnboardingInterests.count >= 20)
                    }
                    if isDuplicateCustomInterest {
                        Text("That interest is already selected.")
                            .font(MacType.small)
                            .foregroundStyle(MacPalette.clay)
                    }
                }
            }
            if let validationMessage = profileBasicsValidationMessage {
                Text(validationMessage)
                    .font(MacType.small)
                    .foregroundStyle(MacPalette.clay)
                    .accessibilityLabel("Profile details issue: \(validationMessage)")
            }
            if let profileBasicsStatus {
                Text(profileBasicsStatus)
                    .font(MacType.small)
                    .foregroundStyle(MacPalette.muted)
            }
            Button {
                Task { await saveProfileBasicsAndContinue() }
            } label: {
                HStack(spacing: 8) {
                    Text(isSavingProfileBasics ? "Saving…" : "Continue")
                    if !isSavingProfileBasics {
                        Image(systemName: "arrow.right")
                    }
                }
                .font(MacType.button)
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(MacPrimaryButtonStyle())
            .disabled(isSavingProfileBasics || !isProfileBasicsValid)
            .accessibilityLabel("Continue")
        }
        .frame(maxWidth: 720)
    }

    private var profileBasicsAvatarInitials: String {
        let trimmed = draftProfileName.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "?" }
        let parts = trimmed.split(separator: " ")
        if parts.count >= 2 {
            return String(parts[0].prefix(1) + parts[1].prefix(1)).uppercased()
        }
        return String(trimmed.prefix(1)).uppercased()
    }

    private var profileBirthDateRange: ClosedRange<Date> {
        let calendar = Calendar.current
        let oldest = calendar.date(byAdding: .year, value: -100, to: Date()) ?? .distantPast
        let youngest = calendar.date(byAdding: .year, value: -18, to: Date()) ?? Date()
        return oldest...youngest
    }

    private var normalizedCustomInterest: String {
        customInterestDraft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var customOnboardingInterests: [String] {
        draftOnboardingInterests
            .filter { interest in !onboardingInterestOptions.contains { $0.caseInsensitiveCompare(interest) == .orderedSame } }
            .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    private var isDuplicateCustomInterest: Bool {
        draftOnboardingInterests.contains { $0.caseInsensitiveCompare(normalizedCustomInterest) == .orderedSame }
    }

    private var profileBasicsValidationMessage: String? {
        let name = draftProfileName.trimmingCharacters(in: .whitespacesAndNewlines)
        let city = draftProfileCity.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.count < 2 { return "Enter the name you want people to call you." }
        if city.count < 2 { return "Enter your city so we can place you locally." }
        if !profileBirthDateRange.contains(draftProfileDateOfBirth) { return "You must be 18 or older to use Likeminded." }
        if draftOnboardingInterests.count < 2 { return "Choose at least two interests so we have a useful starting point." }
        if draftOnboardingInterests.count > 20 { return "Choose no more than 20 interests." }
        return nil
    }

    private var isProfileBasicsValid: Bool { profileBasicsValidationMessage == nil }

    private var canEnterProfileInterview: Bool {
        isProfileBasicsValid && appState.profile?.basicInfo != nil
    }

    private func addCustomInterest() {
        guard !normalizedCustomInterest.isEmpty, !isDuplicateCustomInterest else { return }
        draftOnboardingInterests.insert(normalizedCustomInterest)
        customInterestDraft = ""
        isAddingCustomInterest = false
    }

    private func onboardingInterestChip(_ interest: String) -> some View {
        let selected = draftOnboardingInterests.contains(interest)
        return Button {
            if selected {
                draftOnboardingInterests.remove(interest)
            } else {
                draftOnboardingInterests.insert(interest)
            }
        } label: {
            HStack(spacing: 6) {
                if selected {
                    Image(systemName: "checkmark")
                        .font(MacType.iconSmall)
                }
                Text(interest)
                    .font(MacType.small.weight(.semibold))
            }
            .foregroundStyle(selected ? MacPalette.onAccent : MacPalette.ink)
            .padding(.horizontal, 13)
            .padding(.vertical, 8)
            .background(selected ? MacPalette.accent : MacPalette.surface, in: Capsule())
            .overlay(Capsule().stroke(MacPalette.line, lineWidth: selected ? 0 : 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(interest)
        .accessibilityValue(selected ? "Selected" : "Not selected")
    }

    private var profileVoiceStepPanel: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
        return layout {
            VStack(spacing: 10) {
            VStack(spacing: 8) {
                LMVoiceOrb(
                    size: 120,
                    isRecording: profileVoiceIsActive,
                    audioLevel: appState.realtimeInputLevel,
                    showsWaveform: true
                )
                Text("2:00")
                    .font(LMType.metric.monospacedDigit())
                    .foregroundStyle(LMColor.inkPrimary)
                Text(profileVoiceStatusLabel)
                    .font(LMType.sectionTitle)
                    .foregroundStyle(LMColor.inkPrimary)
                Text("Two minutes. Speak or type. Your answers stay private.")
                    .font(LMType.body)
                    .foregroundStyle(LMColor.inkSecondary)
                    .multilineTextAlignment(.center)
                VStack(spacing: 6) {
                    Button {
                        Task { await appState.startVoiceProfile() }
                    } label: {
                        Text(appState.isStartingVoice ? "Opening…" : "Start speaking")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(LMPrimaryButtonStyle())
                    .accessibilityLabel("Start voice profile")
                    .disabled(appState.isStartingVoice || profileVoiceIsActive)
                    .sensoryFeedback(.impact(flexibility: .soft), trigger: profileVoiceIsActive)
                    .sensoryFeedback(.success, trigger: appState.didPersistVoiceProfile)
                    if profileVoiceIsActive {
                        Button("Finish & save") {
                            Task { await appState.stopVoiceProfile() }
                        }
                        .buttonStyle(LMPrimaryButtonStyle())
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(14)
            .lmE1Card()

            if !MacAppState.devProfileEmptyPreview {
            MacPanel(dark: false, compact: true) {
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Or type your answers")
                            .font(LMType.cardTitle)
                            .foregroundStyle(LMColor.inkPrimary)
                        if let message = appState.realtimeMessage {
                            Text(message)
                                .font(MacType.small)
                                .foregroundStyle(LMColor.inkSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                            if message.localizedCaseInsensitiveContains("System Settings") {
                                Button("Open Microphone Settings") {
                                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") {
                                        NSWorkspace.shared.open(url)
                                    }
                                }
                                .buttonStyle(.bordered)
                                .tint(LMColor.accent)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    ProfileAIActivityField(
                        isActive: profileAIIsActive || profileVoiceIsActive,
                        audioLevel: appState.realtimeInputLevel,
                        exposesAudioLevel: appState.realtimeStatus == RealtimeVoicePhase.streaming.rawValue
                    )
                        .frame(width: 72, height: 64)
                }
                .frame(maxWidth: .infinity)
            }
            }
            }
            .frame(width: dynamicTypeSize.isAccessibilitySize ? nil : (MacAppState.devProfileEmptyPreview ? 450 : 260))
            if !MacAppState.devProfileEmptyPreview {
            MacPanel(title: "AI profile interview", compact: true) {
                Text("Reply by typing below, or use voice. Your answers stay private and shape your placement.")
                    .font(MacType.small)
                    .foregroundStyle(MacPalette.muted)
                Text("A few thoughtful answers are enough.")
                    .font(MacType.button)
                    .foregroundStyle(MacPalette.ink)
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(profileInterviewMessages) { message in
                            HStack(alignment: .bottom, spacing: 8) {
                                if message.role == "user" { Spacer(minLength: 50) }
                                if message.role != "user" {
                                    ProfileAIActivityField(isActive: profileAIIsActive)
                                        .frame(width: 30, height: 30)
                                        .accessibilityHidden(true)
                                }
                                Text(message.content)
                                    .font(MacType.body)
                                    .foregroundStyle(message.role == "user" ? MacPalette.onAccent : MacPalette.ink)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 9)
                                    .background(
                                        message.role == "user" ? MacPalette.accent : MacPalette.surface,
                                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    )
                                if message.role == "user" {
                                    Image(systemName: "person.fill")
                                        .font(MacType.small)
                                        .foregroundStyle(MacPalette.onAccent)
                                        .frame(width: 28, height: 28)
                                        .background(MacPalette.accent, in: Circle())
                                        .accessibilityHidden(true)
                                } else {
                                    Spacer(minLength: 50)
                                }
                            }
                        }
                    }
                }
                .frame(minHeight: 120, maxHeight: 160)
                VStack(alignment: .leading, spacing: 10) {
                    TextField("Reply to the AI…", text: $voiceReflectionDraft, axis: .vertical)
                        .lineLimit(2...4)
                        .font(MacType.body)
                        .textFieldStyle(.plain)
                        .padding(8)
                        .accessibilityLabel("Reply to the AI")
                    HStack(spacing: 8) {
                        Button {
                            Task {
                                if appState.realtimeStatus == RealtimeVoicePhase.streaming.rawValue
                                    || appState.realtimeStatus == RealtimeVoicePhase.speaking.rawValue {
                                    await appState.stopVoiceProfile()
                                } else {
                                    await appState.startVoiceProfile()
                                }
                            }
                        } label: {
                            Label(
                                appState.realtimeStatus == RealtimeVoicePhase.streaming.rawValue
                                    || appState.realtimeStatus == RealtimeVoicePhase.speaking.rawValue
                                    ? "Stop voice" : "Voice mode",
                                systemImage: "mic"
                            )
                        }
                        .buttonStyle(.bordered)
                        Spacer(minLength: 8)
                        Button(isSavingVoiceReflection ? "Thinking…" : "Send reply") {
                            Task { await sendProfileInterviewReply() }
                        }
                        .buttonStyle(MacPrimaryButtonStyle())
                        .tint(MacPalette.accent)
                        .accessibilityLabel("Send reply")
                        .disabled(isSavingVoiceReflection || profileInterviewReady || voiceReflectionDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    Text("Voice and typed replies are equally powerful.")
                        .font(MacType.small)
                        .foregroundStyle(MacPalette.muted)
                }
                .padding(8)
                .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(MacPalette.line, lineWidth: 1))
                if let voiceReflectionStatus {
                    Text(voiceReflectionStatus)
                        .font(MacType.small)
                        .foregroundStyle(voiceReflectionStatus.localizedCaseInsensitiveContains("couldn't") || voiceReflectionStatus.localizedCaseInsensitiveContains("could not") ? .red : MacPalette.muted)
                }
                if profileInterviewMessages.isEmpty && !isSavingVoiceReflection {
                    Button("Retry AI interview") {
                        Task { await startProfileInterviewIfNeeded() }
                    }
                    .buttonStyle(.bordered)
                }
                HStack(spacing: 8) {
                    if profileInterviewReady {
                        Button(isSavingVoiceReflection ? "Saving…" : "Complete profile") {
                            Task { await completeProfileInterview() }
                        }
                        .buttonStyle(.bordered)
                        .disabled(isSavingVoiceReflection)
                        .accessibilityLabel("Complete profile")
                        .accessibilityIdentifier("complete-profile-interview")
                    }
                }
            }
            .task {
                restoreProfileInterviewIfAvailable()
                await startProfileInterviewIfNeeded()
            }
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private var profileJoinCircleStepPanel: some View {
        MacPanel(title: appState.placement?.placement == nil ? "Your circle comes next" : "Your circle is ready", compact: true) {
            Text(appState.placement?.placement == nil
                ? "Complete your AI profile and we'll explain the circle chosen for you."
                : "Your interview shaped this placement. Open your circle when you're ready to meet the people in it.")
                .font(MacType.small)
                .foregroundStyle(MacPalette.muted)
            if let placement = appState.placement?.placement {
                let circle = placement.primaryCircle
                formLine("Suggested circle", value: circle.name)
                formLine("Fit", value: circle.fitLabel)
                Text(circle.placementReason)
                    .font(MacType.body)
                    .foregroundStyle(MacPalette.muted)
            }
            Button("Open your circle") {
                navigate?(.circlesRoom)
            }
            .buttonStyle(LMPrimaryButtonStyle())
            .accessibilityLabel("Open your assigned circle")
            .disabled(appState.placement?.placement == nil)
            .opacity(1)
        }
        .frame(maxWidth: 720)
        .task {
            if appState.isSignedIn {
                await appState.loadCurrentPlacement()
                await appState.fetchCircles()
            }
        }
    }

    private func startProfileInterviewIfNeeded() async {
        guard profileInterviewMessages.isEmpty else { return }
        isSavingVoiceReflection = true
        do {
            let turn = try await appState.continueProfileInterview([])
            profileInterviewMessages = [ProfileInterviewMessage(role: "assistant", content: turn.assistantMessage)]
            profileInterviewReady = turn.readyToComplete
            voiceReflectionStatus = turn.synthesisMode == "model_backed" ? "AI interview connected." : "Local interview mode."
            persistProfileInterview()
        } catch {
            voiceReflectionStatus = appState.onboardingErrorMessage(
                for: error,
                fallback: "AI interview could not connect. Check the connection and try again."
            )
        }
        isSavingVoiceReflection = false
    }

    private func sendProfileInterviewReply() async {
        let trimmed = voiceReflectionDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !profileInterviewReady else { return }
        profileInterviewMessages.append(ProfileInterviewMessage(role: "user", content: trimmed))
        voiceReflectionDraft = ""
        isSavingVoiceReflection = true
        do {
            let turn = try await appState.continueProfileInterview(profileInterviewMessages)
            voiceReflectionAnswers.append(trimmed)
            profileInterviewMessages.append(ProfileInterviewMessage(role: "assistant", content: turn.assistantMessage))
            profileInterviewReady = turn.readyToComplete
            voiceReflectionStatus = turn.readyToComplete ? "I have enough to build your private profile." : nil
            persistProfileInterview()
        } catch {
            if profileInterviewMessages.last?.role == "user" { profileInterviewMessages.removeLast() }
            voiceReflectionDraft = trimmed
            voiceReflectionStatus = appState.onboardingErrorMessage(
                for: error,
                fallback: "I couldn't continue just now. Your reply is still here—try Send reply again."
            )
            persistProfileInterview()
        }
        isSavingVoiceReflection = false
    }

    private func completeProfileInterview() async {
        guard profileInterviewReady, !voiceReflectionAnswers.isEmpty else { return }
        isSavingVoiceReflection = true
        let saved = await appState.refreshProfileFromReflection(
            voiceReflectionAnswers,
            idempotencyKey: "typed-profile-\(profileCompletionAttemptID)"
        )
        isSavingVoiceReflection = false
        if saved {
            voiceReflectionStatus = "Voice profile refreshed."
            profileOnboardingStep = 3
            clearPersistedProfileInterview()
            await appState.refreshProfileDisplay()
        } else {
            voiceReflectionStatus = appState.loadError ?? "Voice profile could not be saved."
        }
    }

    private var persistedProfileInterviewKey: String? {
        appState.authSession.map { "likeminded.profile-interview.\($0.userId)" }
    }

    private func persistProfileInterview() {
        guard let key = persistedProfileInterviewKey,
              let data = try? JSONEncoder().encode(PersistedProfileInterview(
                messages: profileInterviewMessages,
                answers: voiceReflectionAnswers,
                readyToComplete: profileInterviewReady,
                draft: voiceReflectionDraft,
                completionAttemptID: profileCompletionAttemptID
              )) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }

    private func restoreProfileInterviewIfAvailable() {
        guard profileInterviewMessages.isEmpty,
              let key = persistedProfileInterviewKey,
              let data = UserDefaults.standard.data(forKey: key),
              let persisted = try? JSONDecoder().decode(PersistedProfileInterview.self, from: data) else { return }
        profileInterviewMessages = persisted.messages
        voiceReflectionAnswers = persisted.answers
        profileInterviewReady = persisted.readyToComplete
        voiceReflectionDraft = persisted.draft
        if let attemptID = persisted.completionAttemptID { profileCompletionAttemptID = attemptID }
        voiceReflectionStatus = persisted.readyToComplete ? "Your interview is ready to complete." : "Your interview was restored."
    }

    private func clearPersistedProfileInterview() {
        guard let key = persistedProfileInterviewKey else { return }
        UserDefaults.standard.removeObject(forKey: key)
    }

    private func profileField(label: String, text: Binding<String>, prompt: String, trailingIcon: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(label)
                .font(MacType.small.weight(.semibold))
            HStack(spacing: 8) {
                TextField(prompt, text: text)
                    .font(MacType.body)
                    .textFieldStyle(.plain)
                    .accessibilityLabel(label)
                if let trailingIcon {
                    Image(systemName: trailingIcon)
                        .font(MacType.body)
                        .foregroundStyle(LMColor.inkSecondary)
                        .frame(width: 20, height: 20)
                        .padding(.trailing, 2)
                        .accessibilityHidden(true)
                }
            }
            .padding(12)
            .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(MacPalette.line, lineWidth: 1))
        }
    }

    private func seedProfileDraftsFromAppState() {
        draftProfileName = profileInfo?.name ?? ""
        draftProfileCity = profileInfo?.city ?? ""
        draftProfileGender = profileInfo?.gender ?? .preferNotToSay
        draftProfilePincode = profileInfo?.pincode ?? ""
        if let dob = profileInfo?.dateOfBirth, let parsed = LikemindedDate.parse(dob) {
            draftProfileDateOfBirth = parsed
        }
        draftOnboardingInterests = Set(appState.profile?.interests.map(\.label) ?? [])
        profileBasicsStatus = nil
    }

    private func advanceOnboardingToPersistedProgress() {
        if appState.placement?.placement != nil {
            profileOnboardingStep = 3
        } else if appState.profile?.basicInfo != nil && isProfileBasicsValid {
            profileOnboardingStep = 2
        }
    }

    private func saveProfileBasicsAndContinue() async {
        isSavingProfileBasics = true
        profileBasicsStatus = nil
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let saved = await appState.updateProfileBasics(
            name: draftProfileName,
            city: draftProfileCity,
            gender: nil,
            dateOfBirth: formatter.string(from: draftProfileDateOfBirth),
            pincode: nil,
            interests: Array(draftOnboardingInterests).sorted()
        )
        isSavingProfileBasics = false
        if saved {
            profileBasicsStatus = "Saved"
            profileOnboardingStep = 2
            await appState.refreshProfileDisplay()
        } else {
            profileBasicsStatus = appState.loadError ?? "Profile could not be saved."
        }
    }

    private func stepRow(number: String, title: String, subtitle: String? = nil, selected: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle()
                    .fill(selected ? MacPalette.accent : MacPalette.surface)
                    .frame(width: 28, height: 28)
                Text(number)
                    .font(MacType.small.weight(.bold))
                    .foregroundStyle(selected ? MacPalette.onAccent : MacPalette.muted)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(MacType.button)
                    .foregroundStyle(selected ? MacPalette.accent : MacPalette.ink)
                if let subtitle {
                    Text(subtitle)
                        .font(MacType.small)
                        .foregroundStyle(MacPalette.muted)
                }
            }
        }
    }

    // MARK: - 17. settingsSoulmate

    private var settingsSoulmate: some View {
        HStack(alignment: .top, spacing: 14) {
            MacPanel(title: "Settings", compact: true) {
                VStack(alignment: .leading, spacing: 4) {
                    settingsNavButton(.account)
                    settingsNavButton(.privacy)
                    settingsNavButton(.notifications)
                    settingsNavButton(.soulmate)
                    settingsNavButton(.connectedApps)
                    settingsNavButton(.appearance)
                    settingsNavButton(.language)
                    settingsNavButton(.helpSupport)
                    Divider().padding(.vertical, 4)
                    Button {
                        showSignOutConfirm = true
                    } label: {
                        settingsItem("Log out", icon: "rectangle.portrait.and.arrow.right")
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Log out")
                    .accessibilityAddTraits(.isButton)
                    Button {
                        showDeleteAccountConfirm = true
                    } label: {
                        settingsItem(isDeletingAccount ? "Deleting account" : "Delete account", icon: "trash")
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Delete account")
                    .accessibilityAddTraits(.isButton)
                    .disabled(isDeletingAccount)
                }
            }
            .frame(width: 248)
            settingsDetailPanel
        }
        .task {
            if appState.isSignedIn {
                await appState.fetchSoulmateStatus()
            }
            applyRequestedSettingsPaneIfNeeded()
        }
        .onChange(of: appState.requestedSettingsPane) { _, _ in
            applyRequestedSettingsPaneIfNeeded()
        }
        .onChange(of: appState.isSignedIn) { _, signedIn in
            guard signedIn else { return }
            applyValidationSettingsInfoPaneIfNeeded()
        }
        .onAppear {
            applyValidationSettingsInfoPaneIfNeeded()
        }
        .confirmationDialog(
            "Sign out of Likeminded?",
            isPresented: $showSignOutConfirm,
            titleVisibility: .visible
        ) {
            Button("Sign out", role: .destructive) {
                appState.signOut()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You will need to sign in again to restore your profile and placement.")
        }
        .overlay {
            if showDeleteAccountConfirm {
                MacBrandDialog(
                    title: "Delete your account?",
                    message: "This permanently deletes your Likeminded profile, circles and messages, and signs you out. This can't be undone.",
                    confirmTitle: "Delete account",
                    confirmDestructive: true,
                    cancelTitle: "Cancel",
                    onConfirm: {
                        showDeleteAccountConfirm = false
                        Task {
                            isDeletingAccount = true
                            let deleted = await appState.deleteAccount()
                            isDeletingAccount = false
                            if !deleted {
                                deleteAccountError = appState.authError ?? "Your account wasn't deleted. Check your connection and try again."
                                appState.authError = nil
                            }
                        }
                    },
                    onCancel: { showDeleteAccountConfirm = false }
                )
            } else if let deleteAccountError {
                MacBrandDialog(
                    title: "Account not deleted",
                    message: deleteAccountError,
                    cancelTitle: "OK",
                    onCancel: { self.deleteAccountError = nil }
                )
            }
        }
    }

    private func settingsNavButton(_ pane: MacSettingsPane) -> some View {
        Button {
            selectedSettingsPane = pane
        } label: {
            settingsItem(
                pane.title,
                icon: pane.icon,
                selected: selectedSettingsPane == pane,
                detail: settingsPaneDetail(pane),
                interactive: true
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(pane.title)
        .accessibilityValue(settingsPaneDetail(pane) ?? "")
        .accessibilityAddTraits(.isButton)
    }

    private func settingsPaneDetail(_ pane: MacSettingsPane) -> String? {
        switch pane {
        case .account:
            return appState.profile?.basicInfo?.name
        case .soulmate:
            return appState.soulmateEnabled ? "Enabled" : "Off"
        default:
            return nil
        }
    }

    @ViewBuilder
    private var settingsDetailPanel: some View {
        switch selectedSettingsPane {
        case .account:
            MacPanel(title: "Account", compact: true) {
                formLine("Name", value: appState.profile?.basicInfo?.name ?? "Not set")
                formLine("City", value: appState.profile?.basicInfo?.city ?? "Not set")
                formLine("Gender", value: appState.profile?.basicInfo?.gender?.label ?? "Not set")
                Text("Edit name, city, and gender from Profile → Edit profile.")
                    .font(MacType.small)
                    .foregroundStyle(MacPalette.muted)
                    .padding(.top, 8)
            }
        case .privacy:
            MacPanel(title: "Privacy & safety", compact: true) {
                Toggle("Share product analytics", isOn: Binding(
                    get: { !LikemindedAnalytics.shared.isOptedOut },
                    set: { LikemindedAnalytics.shared.setOptedOut(!$0) }
                ))
                .toggleStyle(.switch)
                .tint(MacPalette.accent)
                .accessibilityIdentifier("settings-analytics-toggle")
                Text("Helps us see whether onboarding and meetups work. No email, name, or transcripts.")
                    .font(MacType.small)
                    .foregroundStyle(MacPalette.muted)
                macPrivacyPolicyContent
            }
        case .notifications:
            MacPanel(title: "Notifications", compact: true) {
                Toggle("Meet reminders", isOn: .constant(true))
                    .toggleStyle(.switch)
                    .tint(MacPalette.accent)
                Toggle("New match messages", isOn: .constant(true))
                    .toggleStyle(.switch)
                    .tint(MacPalette.accent)
                Toggle("Community activity", isOn: .constant(false))
                    .toggleStyle(.switch)
                    .tint(MacPalette.accent)
                Text("Push delivery is planned for TestFlight. In-app notifications are live under Meet.")
                    .font(MacType.small)
                    .foregroundStyle(MacPalette.muted)
            }
        case .connectedApps:
            MacPanel(title: "Connected apps", compact: true) {
                Text("No integrations connected yet.")
                    .font(MacType.body)
                    .foregroundStyle(MacPalette.muted)
                Label("Sign in with Apple", systemImage: "applelogo")
                Label("LiveKit group meets (when scheduled)", systemImage: "video")
            }
        case .appearance:
            MacPanel(title: "Appearance", compact: true) {
                appearanceThemePicker
                Text("Choose light, dark, or match your Mac.")
                    .font(MacType.small)
                    .foregroundStyle(MacPalette.muted)
            }
        case .language:
            MacPanel(title: "Language", compact: true) {
                Picker("App language", selection: .constant("en")) {
                    Text("English").tag("en")
                    Text("Hindi").tag("hi")
                }
                Text("Additional locales are planned after TestFlight.")
                    .font(MacType.small)
                    .foregroundStyle(MacPalette.muted)
            }
        case .helpSupport:
            MacPanel(title: "Help & support", compact: true) {
                settingsInfoPanel(
                    title: "Help & FAQ",
                    sections: MacSettingsInfoContent.helpFAQ
                )
                Divider().padding(.vertical, 4)
                Text("Send a tester support note. It is saved through the authenticated feedback API.")
                    .font(MacType.small)
                    .foregroundStyle(MacPalette.muted)
                HStack(alignment: .bottom, spacing: 8) {
                TextField("What needs help?", text: $supportNote, axis: .vertical)
                    .lineLimit(2...4)
                    .textFieldStyle(.plain)
                    .padding(8)
                    .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(MacPalette.line, lineWidth: 1))
                    .accessibilityLabel("What needs help?")
                Button(isSendingSupport ? "Sending…" : "Send support note") {
                    Task {
                        let trimmed = supportNote.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        isSendingSupport = true
                        let sent = await appState.submitFeedback(rating: 3, message: "Support request: \(trimmed)")
                        isSendingSupport = false
                        supportStatus = sent ? "Support note saved." : appState.loadError ?? "Could not send."
                        if sent { supportNote = "" }
                    }
                }
                .buttonStyle(MacPrimaryButtonStyle())
                .tint(MacPalette.accent)
                .accessibilityLabel("Send support note")
                .disabled(isSendingSupport || supportNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                if let supportStatus {
                    Text(supportStatus)
                        .font(MacType.small)
                        .foregroundStyle(MacPalette.accent)
                }
            }
        case .soulmate:
            soulmateSettingsPanel
        case .howItWorks:
            MacPanel(title: "How Soulmate works", compact: true) {
                settingsInfoPanel(
                    title: "How Soulmate works",
                    sections: MacSettingsInfoContent.howSoulmateWorks,
                    privacyNote: MacSettingsInfoContent.soulmatePrivacyNote
                )
            }
        }
    }

    private var macPrivacyPolicyContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(LikemindedPrivacyPolicy.title)
                .font(MacType.section)
                .foregroundStyle(MacPalette.ink)
                .accessibilityIdentifier("privacy-policy-title")
            Picker("Privacy policy section", selection: $selectedPrivacyPolicySection) {
                Text("Overview").tag(0)
                ForEach(Array(LikemindedPrivacyPolicy.sections.enumerated()), id: \.offset) { index, section in
                    Text(section.title).tag(index + 1)
                }
            }
            .pickerStyle(.menu)
            if selectedPrivacyPolicySection == 0 {
                Text(LikemindedPrivacyPolicy.intro)
                    .font(MacType.body)
                    .fixedSize(horizontal: false, vertical: true)
            } else if LikemindedPrivacyPolicy.sections.indices.contains(selectedPrivacyPolicySection - 1) {
                let section = LikemindedPrivacyPolicy.sections[selectedPrivacyPolicySection - 1]
                Text(section.title)
                    .font(MacType.cardTitle)
                ForEach(section.items, id: \.self) { item in
                    Text("•  \(item)")
                        .font(MacType.body)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Text(LikemindedPrivacyPolicy.footer)
                .font(MacType.small)
                .foregroundStyle(MacPalette.muted)
                .fixedSize(horizontal: false, vertical: true)
            Link("Open public privacy policy", destination: LikemindedPrivacyPolicy.publicURL)
                .font(MacType.body.weight(.semibold))
                .foregroundStyle(MacPalette.accent)
        }
    }

    private var soulmateSettingsPanel: some View {
        MacPanel(compact: true) {
            VStack(alignment: .leading, spacing: 8) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Soulmate")
                            .font(MacType.subheading)
                            .foregroundStyle(MacPalette.ink)
                        Spacer(minLength: 8)
                    Toggle("Enable Soulmate", isOn: Binding(
                        get: { appState.soulmateEnabled },
                        set: { enabled in
                            Task { await appState.setSoulmateEnabled(enabled) }
                        }
                    ))
                    .toggleStyle(.switch)
                    .tint(MacPalette.accent)
                    .font(MacType.button)
                    .accessibilityLabel("Enable Soulmate")
                    .accessibilityValue(appState.soulmateEnabled ? "On" : "Off")
                    }
                    Text("Soulmate currently creates connections only after people attend the same meetup and privately choose each other.")
                        .font(MacType.body)
                        .foregroundStyle(MacPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Text("These preferences are saved to your account. The current MVP does not yet use them to filter a browsing feed; matches still come from mutual choices after a meetup.")
                    .font(MacType.small)
                    .foregroundStyle(MacPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(MacPalette.accentSoft.opacity(0.45), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                VStack(alignment: .leading, spacing: 8) {
                    Text("Discovery")
                        .font(MacType.small.weight(.semibold))
                    Picker("Who can discover you", selection: soulmateDiscoveryBinding) {
                        Text("People in my circles").tag("circles")
                        Text("People in my circles + circle of circles").tag("circles_extended")
                        Text("People in my communities").tag("communities")
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .accessibilityLabel("Who can discover you")
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Age range")
                        .font(MacType.small.weight(.semibold))
                    MacAgeRangeSlider(
                        minAge: soulmateAgeMinBinding,
                        maxAge: soulmateAgeMaxBinding,
                        bounds: 18...80
                    )
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Visibility")
                        .font(MacType.small.weight(.semibold))
                    VStack(alignment: .leading, spacing: 6) {
                        MacRadioCard(
                            title: "Circles only",
                            detail: "Saved visibility preference: circles only.",
                            selected: appState.soulmatePreferences.visibility == "circles_only"
                        ) {
                            appState.soulmatePreferences.visibility = "circles_only"
                        }
                        MacRadioCard(
                            title: "Circles and communities",
                            detail: "Saved visibility preference: circles and communities.",
                            selected: appState.soulmatePreferences.visibility == "circles_communities"
                        ) {
                            appState.soulmatePreferences.visibility = "circles_communities"
                        }
                        MacRadioCard(
                            title: "Mutual matches only",
                            detail: "Saved visibility preference: mutual matches only.",
                            selected: appState.soulmatePreferences.visibility == "matches_only"
                        ) {
                            appState.soulmatePreferences.visibility = "matches_only"
                        }
                    }
                }

                HStack(spacing: 12) {
                    Button(isSavingSoulmatePrefs ? "Saving…" : "Save preferences") {
                    Task {
                        isSavingSoulmatePrefs = true
                        let saved = await appState.saveSoulmatePreferences(appState.soulmatePreferences)
                        isSavingSoulmatePrefs = false
                        soulmatePrefsStatus = saved ? "Preferences saved." : appState.soulmateError
                    }
                }
                .buttonStyle(MacPrimaryButtonStyle())
                .tint(MacPalette.accent)
                .accessibilityLabel("Save preferences")
                .accessibilityAddTraits(.isButton)
                .disabled(isSavingSoulmatePrefs)
                    Spacer(minLength: 0)
                    Button("How Soulmate works") {
                    selectedSettingsPane = .howItWorks
                }
                .font(MacType.button)
                .foregroundStyle(MacPalette.accent)
                .buttonStyle(.plain)
                .accessibilityLabel("How Soulmate works")
                .accessibilityAddTraits(.isButton)
                .underline()
                }
                if let soulmatePrefsStatus {
                    Text(soulmatePrefsStatus)
                        .font(MacType.small)
                        .foregroundStyle(MacPalette.muted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
    }

    private var soulmateDiscoveryBinding: Binding<String> {
        Binding(
            get: { appState.soulmatePreferences.discovery },
            set: { appState.soulmatePreferences.discovery = $0 }
        )
    }

    private var soulmateAgeMinBinding: Binding<Int> {
        Binding(
            get: { appState.soulmatePreferences.ageMin },
            set: { appState.soulmatePreferences.ageMin = min($0, appState.soulmatePreferences.ageMax) }
        )
    }

    private var soulmateAgeMaxBinding: Binding<Int> {
        Binding(
            get: { appState.soulmatePreferences.ageMax },
            set: { appState.soulmatePreferences.ageMax = max($0, appState.soulmatePreferences.ageMin) }
        )
    }

    private func settingsItem(
        _ title: String,
        icon: String,
        selected: Bool = false,
        detail: String? = nil,
        interactive: Bool = false
    ) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
            Text(title)
            Spacer()
            if let detail {
                Text(detail)
                    .font(MacType.small)
                    .foregroundStyle(MacPalette.muted)
            }
        }
        .font(MacType.button)
        .foregroundStyle(selected ? MacPalette.accent : (interactive || detail == nil ? MacPalette.ink : MacPalette.muted))
        .padding(.vertical, 8)
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(selected ? MacPalette.accentSoft.opacity(0.5) : .clear, in: RoundedRectangle(cornerRadius: 10))
    }

    private func applyRequestedSettingsPaneIfNeeded() {
        guard let raw = appState.requestedSettingsPane,
              let pane = MacSettingsPane(rawValue: raw) else { return }
        selectedSettingsPane = pane
        appState.requestedSettingsPane = nil
    }

    private func applyValidationSettingsInfoPaneIfNeeded() {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let pane = MacSettingsPane.fromLaunchArgument() {
            selectedSettingsPane = pane
            return
        }
        if args.contains("--likeminded-start-settings-info") {
            selectedSettingsPane = .howItWorks
        }
        #endif
    }

    @ViewBuilder
    private func settingsInfoPanel(
        title: String,
        sections: [MacSettingsInfoSection],
        privacyNote: String? = nil
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(sections.enumerated()), id: \.element.id) { index, section in
                if index > 0 {
                    Divider()
                        .overlay(MacPalette.line)
                        .padding(.vertical, 6)
                }
                HStack(alignment: .top, spacing: 5) {
                    ZStack {
                        Circle()
                            .fill(MacPalette.accentSoft)
                            .frame(width: 32, height: 32)
                        Image(systemName: section.icon)
                            .font(MacType.icon)
                            .foregroundStyle(MacPalette.accent)
                    }
                    VStack(alignment: .leading, spacing: 5) {
                        Text(section.eyebrow.uppercased())
                            .font(MacType.eyebrow)
                            .foregroundStyle(MacPalette.accent)
                        Text(section.title)
                            .font(MacType.serifCallout)
                            .foregroundStyle(MacPalette.ink)
                        ForEach(section.bullets, id: \.self) { bullet in
                            HStack(alignment: .top, spacing: 5) {
                                Text("•")
                                Text(bullet)
                                    .font(MacType.body)
                                    .foregroundStyle(MacPalette.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
            }
            if let privacyNote {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "lock")
                        .font(MacType.small)
                        .foregroundStyle(MacPalette.muted)
                    Text(privacyNote)
                        .font(MacType.small)
                        .foregroundStyle(MacPalette.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 8)
            }
        }
    }

    private func featureCard(icon: String, title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon)
                .font(LikemindedTypography.title3)
                .foregroundStyle(MacPalette.accent)
            Text(title)
                .font(MacType.button)
            Text(detail)
                .font(MacType.small)
                .foregroundStyle(MacPalette.muted)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(MacPalette.line, lineWidth: 1))
    }

    private func featureRow(icon: String, title: String, detail: String, accessibilityLabel: String? = nil) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(LikemindedTypography.title3)
                .foregroundStyle(MacPalette.accent)
                .frame(width: 44, height: 44)
                .background(MacPalette.accentSoft.opacity(0.55), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(MacType.button)
                Text(detail)
                    .font(MacType.small)
                    .foregroundStyle(MacPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel ?? title)
    }

    // MARK: - Shared Helpers

    private var pastMeets: some View {
        VStack(spacing: 8) {
            if appState.pastMeetings.isEmpty {
                Text("No past meetups yet.")
                    .font(MacType.body)
                    .foregroundStyle(MacPalette.muted)
                    .padding(.vertical, 10)
            } else {
                ForEach(appState.pastMeetings) { meeting in
                    Button {
                        selectedRecapMeetingId = meeting.id
                        navigate?(.meetRecap)
                    } label: {
                        pastMeetRow(meeting)
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Past meet row")
                    .accessibilityValue(meeting.title)
                }
            }
        }
    }

    private func tagWrap(_ tags: [String]) -> some View {
        FlowLayout(spacing: 8) {
            ForEach(tags, id: \.self) { MacPill(text: $0, isSelected: false) }
        }
    }

    private func profileSignalIcon(for title: String) -> String {
        switch title {
        case "Communication": "bubble.left.and.bubble.right.fill"
        case "Energy": "bolt.fill"
        case "Trust": "shield.fill"
        case "Mindset": "leaf.fill"
        case "Humor": "face.smiling"
        default: "sparkle"
        }
    }

    private struct ProfileSignalLabel: Hashable {
        let title: String
        let value: String
    }

    private struct ProfileTraitRow: Hashable {
        let label: String
        let left: String
        let right: String
        let value: Double
    }

    private func profileSignalLabels(from signals: ProfileSignals?) -> [ProfileSignalLabel] {
        [
            ProfileSignalLabel(title: "Communication", value: displaySignal(signals?.communicationStyle?.primary)),
            ProfileSignalLabel(title: "Energy", value: displaySignal(signals?.socialEnergy)),
            ProfileSignalLabel(title: "Trust", value: displaySignal(signals?.trustPattern))
        ]
    }

    private func profileSignalGridLabels(from signals: ProfileSignals) -> [ProfileSignalLabel] {
        [
            ProfileSignalLabel(title: "Communication", value: displaySignal(signals.communicationStyle?.primary)),
            ProfileSignalLabel(title: "Energy", value: displaySignal(signals.socialEnergy)),
            ProfileSignalLabel(title: "Trust", value: displaySignal(signals.trustPattern)),
            ProfileSignalLabel(title: "Mindset", value: displaySignal(signals.attachment))
        ]
    }

    private func profileSignalCards(from signals: ProfileSignals) -> [ProfileSignalLabel] {
        profileSignalGridLabels(from: signals) + [
            ProfileSignalLabel(title: "Humor", value: displaySignal(signals.humorStyle))
        ]
    }

    private func profileTraitRows(from signals: ProfileSignals?) -> [ProfileTraitRow] {
        let bigFive = signals?.bigFive ?? ProfileSignals.BigFive()
        return [
            ProfileTraitRow(label: "Reserved / Outgoing", left: "Reserved", right: "Outgoing", value: bigFive.extraversion),
            ProfileTraitRow(label: "Analytical / Intuitive", left: "Analytical", right: "Intuitive", value: bigFive.openness),
            ProfileTraitRow(label: "Steady / Spontaneous", left: "Steady", right: "Spontaneous", value: 1 - bigFive.conscientiousness),
            ProfileTraitRow(label: "Guarded / Warm", left: "Guarded", right: "Warm", value: bigFive.agreeableness),
            ProfileTraitRow(label: "Steady mood / Reactive", left: "Steady mood", right: "Reactive", value: bigFive.neuroticism)
        ]
    }

    private func displaySignal(_ value: String?) -> String {
        guard let value, !value.isEmpty else { return "From voice profile" }
        switch value.lowercased() {
        case "slowtrust": return "Slow trust"
        case "fasttrust": return "Fast trust"
        default: break
        }
        return value
            .replacingOccurrences(of: "([a-z])([A-Z])", with: "$1 $2", options: .regularExpression)
            .capitalized
    }

    private func messageBubble(_ message: ChatMessage, mine: Bool) -> some View {
        HStack(alignment: .bottom, spacing: 8) {
            if mine { Spacer(minLength: 48) }
            VStack(alignment: mine ? .trailing : .leading, spacing: 4) {
                Text(message.text)
                    .font(MacType.body)
                    .foregroundStyle(mine ? MacPalette.onAccent : MacPalette.ink)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(
                        mine ? MacPalette.accent : MacPalette.background,
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                    )
                    .overlay(
                        !mine
                            ? RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(MacPalette.line, lineWidth: 1)
                            : nil
                    )
                HStack(spacing: 4) {
                    Text(chatTimeLabel(message.createdAt))
                        .font(MacType.caption.weight(.medium))
                        .foregroundStyle(MacPalette.muted)
                    if mine {
                        Image(systemName: "checkmark.circle.fill")
                            .font(MacType.iconSmall)
                            .foregroundStyle(MacPalette.accent.opacity(0.7))
                    }
                }
                .padding(.horizontal, 4)
            }
            .frame(maxWidth: 420, alignment: mine ? .trailing : .leading)
            if !mine { Spacer(minLength: 48) }
        }
    }

    private func detailEventRow(title: String, subtitle: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(MacType.button)
                    .foregroundStyle(MacPalette.ink)
                Text(subtitle)
                    .font(MacType.small)
                    .foregroundStyle(MacPalette.muted)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .foregroundStyle(MacPalette.muted)
        }
        .padding(14)
        .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(MacPalette.line, lineWidth: 1))
        .accessibilityLabel(title)
    }

    private func pastMeetRow(_ meeting: Meeting) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(meeting.title)
                    .font(MacType.button)
                    .foregroundStyle(MacPalette.ink)
                Text("\(LikemindedDate.short(meeting.scheduledAt)) · Host \(meeting.hostName)")
                    .font(MacType.small)
                    .foregroundStyle(MacPalette.muted)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .foregroundStyle(MacPalette.muted)
        }
        .padding(14)
        .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(MacPalette.line, lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(meeting.title), \(LikemindedDate.short(meeting.scheduledAt)), host \(meeting.hostName)")
    }

    private func copyToPasteboard(_ text: String) -> Bool {
        guard !text.isEmpty else { return false }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        return pasteboard.setString(text, forType: .string)
    }

    private func resourceRow(_ title: String, date: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(MacType.button)
                    Text(date)
                        .font(MacType.small)
                        .foregroundStyle(MacPalette.muted)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(MacPalette.muted)
            }
        }
        .buttonStyle(.plain)
        .padding(14)
        .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(MacPalette.line, lineWidth: 1))
        .accessibilityLabel(title)
    }

    private func resourceSummaryRow(_ title: String, detail: String) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(MacType.button)
                Text(detail)
                    .font(MacType.small)
                    .foregroundStyle(MacPalette.muted)
            }
            Spacer()
        }
        .padding(14)
        .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(MacPalette.line, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    private func communityOptionsSheet(community: Community?) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Community options")
                .font(MacType.section)
            Button("View guidelines") {
                showCommunityOptions = false
                communityResourceDetail = .guidelines
            }
            .buttonStyle(.bordered)
            Button("Share community") {
                if copyToPasteboard("Join me in \(community?.name ?? "this community") on Likeminded.") {
                    communityDetailStatus = "Community invitation copied."
                    showCommunityOptions = false
                } else {
                    communityDetailStatus = "Community invitation could not be copied."
                }
            }
            .buttonStyle(.bordered)
            Button("Report a concern") {
                showCommunityOptions = false
                guard let community else { return }
                Task {
                    if await appState.reportCommunity(id: community.id, reason: "Reported from macOS community options") {
                        communityDetailStatus = "Report saved for moderator review."
                    } else {
                        communityDetailStatus = appState.communityError ?? "Could not report this community."
                    }
                }
            }
            .buttonStyle(.bordered)
            Button("Close") { showCommunityOptions = false }
                .buttonStyle(.plain)
        }
        .padding(24)
        .frame(width: 360)
    }

    private func communityResourceSheet(detail: CommunityResourceDetail, community: Community?) -> some View {
        let name = community?.name ?? "this community"
        return VStack(alignment: .leading, spacing: 14) {
            Text(detail.title)
                .font(MacType.section)
            switch detail {
            case .guidelines:
                Text("Be kind, stay curious, and keep conversations constructive in \(name).")
                Text("No harassment, spam, or off-topic promotion.")
            case .prompts:
                Text("This week's prompts for \(name):")
                Text("• What piece of art changed how you see the world?\n• Share a recommendation that surprised your circle.\n• What are you reading or listening to right now?")
            case .essayThread:
                Text("Best essay thread — 12 replies")
                Text("Members discussed long-form reading habits and favorite essay collections.")
            case .recommendation:
                Text("Most saved recommendation — Vinyl listening")
                Text("A member shared a Saturday listening session playlist and cafe meetup notes.")
            }
            Button("Done") { communityResourceDetail = nil }
                .buttonStyle(MacPrimaryButtonStyle())
                .tint(MacPalette.accent)
        }
        .font(MacType.body)
        .foregroundStyle(MacPalette.ink)
        .padding(24)
        .frame(width: 420)
    }

    private func eventRow(_ title: String, date: String, detail: String? = nil) -> some View {
        Button {
            if title.localizedCaseInsensitiveContains("Meetup") || title.localizedCaseInsensitiveContains("Night") {
                navigate?(.createEvent)
            }
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(MacType.button)
                    Text([date, detail].compactMap { $0 }.joined(separator: "\n"))
                        .font(MacType.small)
                        .foregroundStyle(MacPalette.muted)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(MacPalette.muted)
            }
        }
        .buttonStyle(.plain)
        .padding(14)
        .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(MacPalette.line, lineWidth: 1))
        .accessibilityLabel(title)
    }

    private func metricRow(_ items: [(String, String)]) -> some View {
        HStack(spacing: 4) {
            ForEach(items, id: \.0) { value, label in
                VStack(alignment: .leading, spacing: 2) {
                    Text(value)
                        .font(MacType.metricValue)
                        .foregroundStyle(MacPalette.accent)
                    Text(label)
                        .font(MacType.small)
                        .foregroundStyle(MacPalette.muted)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func formLine(_ label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(label)
                .font(MacType.small.weight(.semibold))
            Text(value)
                .font(MacType.body)
                .foregroundStyle(MacPalette.muted)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(MacPalette.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(MacPalette.line, lineWidth: 1))
        }
    }

    private static func initialSettingsPane() -> MacSettingsPane {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let index = args.firstIndex(of: "--mac-settings-pane"),
           index + 1 < args.count,
           let pane = MacSettingsPane(rawValue: args[index + 1]) {
            return pane
        }
        #endif
        return .soulmate
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let intrinsicWidth = sizes.reduce(CGFloat.zero) { $0 + $1.width }
            + spacing * CGFloat(max(0, sizes.count - 1))
        let maxWidth = proposal.width ?? intrinsicWidth
        var x: CGFloat = 0
        var y: CGFloat = 0
        var lineHeight: CGFloat = 0

        for size in sizes {
            if x + size.width > maxWidth, x > 0 {
                x = 0
                y += lineHeight + spacing
                lineHeight = 0
            }
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }

        return CGSize(width: maxWidth, height: y + lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var lineHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX {
                x = bounds.minX
                y += lineHeight + spacing
                lineHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
    }
}

/// Keep fixed panels bounded without dropping any live rows. Growing collection
/// views elsewhere retain their ordinary native scroll surfaces.
private struct MacPagedCollection<Item: Identifiable, Row: View>: View {
    let items: [Item]
    let pageSize: Int
    @ViewBuilder var row: (Item) -> Row
    @State private var page = 0

    init(items: [Item], pageSize: Int, @ViewBuilder row: @escaping (Item) -> Row) {
        precondition(pageSize > 0)
        self.items = items
        self.pageSize = pageSize
        self.row = row
    }

    private var pageCount: Int { max(1, (items.count + pageSize - 1) / pageSize) }
    private var currentPage: Int { min(page, pageCount - 1) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(items.dropFirst(currentPage * pageSize).prefix(pageSize))) { item in
                row(item)
            }
            if pageCount > 1 {
                HStack(spacing: 8) {
                    Button {
                        page = max(0, currentPage - 1)
                    } label: {
                        Image(systemName: "chevron.left")
                    }
                    .accessibilityLabel("Previous page")
                    .disabled(currentPage == 0)
                    Spacer(minLength: 0)
                    Text("\(currentPage + 1) of \(pageCount)")
                        .font(MacType.small)
                        .foregroundStyle(MacPalette.muted)
                    Spacer(minLength: 0)
                    Button {
                        page = min(pageCount - 1, currentPage + 1)
                    } label: {
                        Image(systemName: "chevron.right")
                    }
                    .accessibilityLabel("Next page")
                    .disabled(currentPage + 1 >= pageCount)
                }
                .buttonStyle(.bordered)
            }
        }
        .onChange(of: pageCount) { _, count in
            page = min(page, count - 1)
        }
    }
}

private struct MacChatComposer: View {
    let matchId: String
    @ObservedObject var appState: MacAppState
    var placeholder: String = "Type a message..."
    var sendOverride: ((String) -> Void)?
    @State private var text = ""
    @State private var isSending = false

    var body: some View {
        HStack(spacing: 12) {
            TextField(placeholder, text: $text, axis: .vertical)
                .font(MacType.body)
                .textFieldStyle(.plain)
                .lineLimit(1...4)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(MacPalette.background, in: Capsule())
                .overlay(Capsule().stroke(MacPalette.line, lineWidth: 1))
                .accessibilityLabel("Message input")
                .onSubmit(send)
            Button(action: send) {
                Image(systemName: "arrow.up")
                    .font(MacType.iconSmall.weight(.bold))
                    .foregroundStyle(canSend ? MacPalette.onAccent : MacPalette.muted)
                    .frame(width: 40, height: 40)
                    .background(canSend ? MacPalette.accent : MacPalette.accentSoft, in: Circle())
            }
            .buttonStyle(.plain)
            .disabled(!canSend)
            .accessibilityLabel("Send")
            .accessibilityValue(canSend ? "Ready" : "Disabled")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
    }

    private var canSend: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isSending && !matchId.isEmpty
    }

    private func send() {
        guard canSend else { return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if let sendOverride {
            sendOverride(trimmed)
            text = ""
            return
        }
        isSending = true
        text = ""
        Task {
            do {
                _ = try await appState.sendMessage(matchId: matchId, text: trimmed)
                await appState.loadMessages(matchId: matchId)
            } catch {
                await MainActor.run {
                    appState.messageError = "Message could not be sent."
                    text = trimmed
                }
            }
            await MainActor.run { isSending = false }
        }
    }
}
