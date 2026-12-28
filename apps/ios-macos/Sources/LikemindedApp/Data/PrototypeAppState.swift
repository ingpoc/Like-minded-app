import Foundation
import SwiftUI

@MainActor
final class PrototypeAppState: ObservableObject {
    init() {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        let env = ProcessInfo.processInfo.environment
        if args.contains("--likeminded-start-past-meet-detail")
            || env["LIKEMINDED_VALIDATION_SCREEN"] == "past-meet-detail" {
            validationDirectCommunityMembers = false
        } else if args.contains("--likeminded-start-community-members")
            || UserDefaults.standard.string(forKey: "LIKEMINDED_VALIDATION_SCREEN") == "communityMembers" {
            validationDirectCommunityMembers = true
        }
        if args.contains("--likeminded-dev-community-error") {
            communityError = "Community could not be joined."
        }
        #endif
        if let userId = AuthSessionStore.load()?.userId {
            LikemindedAnalytics.shared.identifyRestoredSession(userId: userId)
        }
    }

    @Published var authSession = AuthSessionStore.load()
    @Published var isAuthenticating = false
    @Published private(set) var activeAuthProvider: String?
    @Published var authError: String?
    @Published var slice: ReflectPlaceConnectSlice?
    @Published var placementId: String?
    @Published var isLoading = false
    @Published var sourceLabel = "Loading"
    @Published var loadError: String?
    @Published var profileUpdateConfirmation: String?
    @Published var hasConfirmedConnection = false
    @Published var editedReflection = PrototypeData.reflectPlaceConnectSlice.profile.reflection.summary
    @Published var reflectionDraft = PrototypeAppState.defaultReflectionAnswers.joined(separator: "\n")
    @Published var realtimeSession: RealtimeSessionEnvelope?
    @Published var realtimeStatus = "Ready"
    @Published var realtimeInputLevel = 0.0
    @Published var realtimeError: String?
    @Published var isStartingVoice = false
    @Published var capturedVoiceSignals: [String] = []
    @Published var didPersistVoiceProfile = false
    var voiceProfileStartedAt: Date?
    @Published var isSynthesizingPlacement = false
    @Published var realtimeTranscript = ""
    @Published var basicInfo: BasicInfo?
    @Published var concernFlag = false
    @Published var placementConcern = ""
    @Published var communities: [Community] = []
    @Published var joinedCommunities: [Community] = []
    @Published var isLoadingCommunities = false
    @Published var communityError: String?
    @Published var communityMembers: [CommunityMember] = []
    @Published private(set) var communityMembersCommunityId: String?
    @Published var isLoadingCommunityMembers = false
    @Published var circles: [PlacementCircle] = []
    @Published var joinedCircles: [PlacementCircle] = []
    @Published var isLoadingCircles = false
    @Published var circleError: String?
    @Published var meetingRsvps = MeetingRsvps(circle: false, community: false)
    @Published var upcomingMeetings: [Meeting] = []
    @Published var pastMeetings: [Meeting] = []
    @Published var isLoadingMeetings = false
    @Published var meetingError: String?
    @Published var soulmateEnabled = false
    @Published var soulmatePendingSelections: [SoulmatePendingSelection] = []
    @Published var soulmateMatches: [SoulmateMatch] = []
    @Published var chatPreviews: [String: ChatMessage] = [:]
    @Published var soulmateError: String?
    @Published var isLoadingSoulmate = false
    @Published var soulmatePreferences = SoulmatePreferences.defaults
    /// Bumps on each soulmate fetch/enable write so stale in-flight GETs cannot clobber newer state.
    private var soulmateStatusGeneration = 0
    @Published var notifications: [NotificationItem] = []
    @Published var activityItems: [NotificationItem] = []
    @Published var notificationError: String?
    @Published var readNotificationIds: Set<String> = []
    @Published var requestedTab: AppTab?
    @Published var validationDirectCommunityMembers = false
    @Published var pendingPastMeetDetail = false

    private var voiceClientStorage: RealtimeVoiceClient?
    private var voiceClient: RealtimeVoiceClient {
        if let voiceClientStorage { return voiceClientStorage }
        let client = RealtimeVoiceClient()
        voiceClientStorage = client
        return client
    }
    private let walletSignInController = WalletSignInController()

    private var client: LikemindedAPIClient {
        LikemindedAPIClient(authToken: authSession?.token)
    }

    static let defaultReflectionAnswers = [
        "Slow, honest conversations.",
        "Warm, direct friendships.",
        "I want closeness with clear pacing and room to reflect."
    ]

    static let defaultPlacementConcernCopy = "This circle doesn't match how I connect with people."

    var displayPlacementConcern: String {
        let trimmed = placementConcern.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? Self.defaultPlacementConcernCopy : trimmed
    }

    var activeSlice: ReflectPlaceConnectSlice {
        slice ?? PrototypeData.reflectPlaceConnectSlice
    }

    var isSignedIn: Bool {
        authSession != nil
    }

    #if DEBUG
    static var devProfileEmptyPreview: Bool {
        ProcessInfo.processInfo.arguments.contains("--likeminded-dev-profile-empty")
    }
    #else
    static var devProfileEmptyPreview: Bool { false }
    #endif

    func applyDevProfileEmptyPreviewIfNeeded() {
        guard Self.devProfileEmptyPreview else { return }
        if let info = slice?.profile.basicInfo ?? basicInfo {
            basicInfo = info
        }
        slice = nil
        placementId = nil
        sourceLabel = "Ready"
        loadError = nil
    }

    var currentPlacement: CirclePlacement {
        activeSlice.placement
    }

    var canOpenConnection: Bool {
        switch currentPlacement.userState {
        case .accepted, .swapped:
            return true
        case .proposed, .deferred:
            return false
        }
    }

    var visibleMatches: [MatchRecommendation] {
        switch currentPlacement.userState {
        case .accepted, .swapped:
            return PrototypeData.matches
        case .proposed:
            return Array(PrototypeData.matches.prefix(1))
        case .deferred:
            return []
        }
    }

    var visibleChats: [ChatPreview] {
        canOpenConnection ? PrototypeData.chats : []
    }

    var connectionsGateMessage: String {
        switch currentPlacement.userState {
        case .accepted:
            return "Your circle is live with member and meetup details."
        case .swapped:
            return "Your secondary circle is set."
        case .proposed:
            return "Open a suggested circle to make it your second circle."
        case .deferred:
            return "Connections paused until placement resumes."
        }
    }

    var currentReflectionAnswers: [String] {
        reflectionDraft
            .split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    var voiceIsReady: Bool {
        realtimeSession?.isReady == true
    }

    var hasCapturedVoiceSignals: Bool {
        !capturedVoiceSignals.isEmpty
    }

    var isVoiceStreaming: Bool {
        realtimeStatus == RealtimeVoicePhase.streaming.rawValue || realtimeStatus == RealtimeVoicePhase.stopping.rawValue
    }

    /// When true, `--likeminded-dev-auth-bypass` must not re-login after an explicit sign-out/delete.
    /// Reset only by process relaunch (validation always uses `--likeminded-reset-auth-session`).
    private var suppressDevAuthBypass = false

    private func applyDevCommunityErrorIfNeeded() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--likeminded-dev-community-error") {
            communityError = "Community could not be joined."
        }
        #endif
    }

    func signInForLocalValidationIfNeeded() async {

        #if DEBUG
        let environment = ProcessInfo.processInfo.environment
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("--likeminded-start-community-members") {
            validationDirectCommunityMembers = true
        }
        if arguments.contains("--likeminded-start-past-meet-detail")
            || environment["LIKEMINDED_VALIDATION_SCREEN"] == "past-meet-detail" {
            validationDirectCommunityMembers = false
            UserDefaults.standard.set("past-meet-detail", forKey: "LIKEMINDED_VALIDATION_SCREEN")
        }
        if arguments.contains("--likeminded-start-chat")
            || environment["LIKEMINDED_VALIDATION_SCREEN"] == "chat" {
            UserDefaults.standard.set("chat", forKey: "LIKEMINDED_VALIDATION_SCREEN")
        }
        guard environment["LIKEMINDED_DEV_AUTH_BYPASS"] == "1" || arguments.contains("--likeminded-dev-auth-bypass") else { return }
        // User signed out (or deleted) in this process — stay on AuthGate for settings-sign-out proof.
        guard !suppressDevAuthBypass, !isSignedIn else { return }
        guard !isAuthenticating else { return }
        let shouldSeedVoicePlacement = arguments.contains("--likeminded-dev-voice-placement")
        isAuthenticating = true
        activeAuthProvider = "apple"
        defer { isAuthenticating = false; activeAuthProvider = nil }
        authError = nil
        let devToken = Self.argumentValue(after: "--likeminded-dev-auth-token", in: arguments)
            ?? environment["LIKEMINDED_DEV_AUTH_TOKEN"]
            ?? "local-simulator-tester"
        let devName = Self.argumentValue(after: "--likeminded-dev-auth-name", in: arguments)
            ?? environment["LIKEMINDED_DEV_AUTH_NAME"]
            ?? "Simulator Tester"
        do {
            let response = try await client.authenticateWithApple(
                identityToken: devToken,
                authorizationCode: nil,
                fullName: devName
            )
            await saveSessionAndLoadPlacement(response, authProvider: "apple")
            if shouldSeedVoicePlacement {
                await createProfileFromInterview(
                    transcript: environment["LIKEMINDED_DEV_TRANSCRIPT"] ?? "I want honest conversations, small warm circles, steady trust, books, design, and people who communicate directly."
                )
            }
            applyDevProfileConcernLaunchArg(from: arguments)
            applyDevTabLaunchArg(from: arguments)
        } catch {
            authError = AuthErrorMessage.userFacing(error)
        }
        #endif
    }

    func signInWithApple(using controller: AppleSignInController) async {
        guard !isAuthenticating else { return }
        LikemindedAnalytics.shared.track("Sign In Started", ["auth_method": "apple"])
        isAuthenticating = true
        activeAuthProvider = "apple"
        defer { isAuthenticating = false; activeAuthProvider = nil }
        authError = nil
        let result = await controller.signIn()
        guard case .success(let payload) = result else {
            if case .failure(let error) = result {
                authError = AuthErrorMessage.bannerMessage(for: error)
                if authError != nil {
                    LikemindedAnalytics.shared.track(
                        "Sign In Failed",
                        ["auth_method": "apple", "error_code": LikemindedAnalytics.errorCode(for: error)]
                    )
                }
            }
            return
        }
        do {
            let response = try await client.authenticateWithApple(
                identityToken: payload.identityToken,
                authorizationCode: payload.authorizationCode,
                fullName: payload.fullName,
                nonce: payload.rawNonce
            )
            await saveSessionAndLoadPlacement(response, authProvider: "apple", appleUserIdentifier: payload.userIdentifier)
        } catch {
            authError = AuthErrorMessage.bannerMessage(for: error)
            if authError != nil {
                LikemindedAnalytics.shared.track(
                    "Sign In Failed",
                    ["auth_method": "apple", "error_code": LikemindedAnalytics.errorCode(for: error)]
                )
            }
        }
    }

    func signInWithGoogle() async {
        guard !isAuthenticating else { return }
        LikemindedAnalytics.shared.track("Sign In Started", ["auth_method": "google"])
        isAuthenticating = true
        activeAuthProvider = "google"
        defer { isAuthenticating = false; activeAuthProvider = nil }
        authError = nil
        do {
            AuthDiagnostics.log("Google sign-in started")
            let idToken = try await GoogleSignInSupport.signIn()
            AuthDiagnostics.log("Google SDK sign-in result received")
            let response = try await client.authenticateWithGoogle(idToken: idToken)
            AuthDiagnostics.log("Google API authentication succeeded")
            await saveSessionAndLoadPlacement(response, authProvider: "google")
        } catch {
            let nsError = error as NSError
            AuthDiagnostics.log("Google sign-in failed domain=\(nsError.domain) code=\(nsError.code)")
            authError = AuthErrorMessage.userFacing(error)
            LikemindedAnalytics.shared.track(
                "Sign In Failed",
                ["auth_method": "google", "error_code": LikemindedAnalytics.errorCode(for: error)]
            )
        }
    }

    func signInWithWallet(_ wallet: WalletProvider) async {
        guard !isAuthenticating else { return }
        LikemindedAnalytics.shared.track("Sign In Started", ["auth_method": "wallet"])
        isAuthenticating = true
        activeAuthProvider = wallet == .metamask ? "metamask" : "solflare"
        defer { isAuthenticating = false; activeAuthProvider = nil }
        authError = nil
        do {
            try await WalletAvailability.check(baseURL: LikemindedAPIClient.defaultBaseURL())
            let callback = try await walletSignInController.signIn(baseURL: LikemindedAPIClient.defaultBaseURL(), wallet: wallet)
            let response = AppleAuthResponse(
                user: APIUser(id: callback.userId, email: nil, fullName: callback.fullName),
                sessionToken: callback.sessionToken,
                expiresIn: 60 * 60 * 24 * 30
            )
            await saveSessionAndLoadPlacement(response, authProvider: "wallet")
        } catch {
            authError = "Wallet sign-in isn't available yet. Use Sign in with Apple for now."
            LikemindedAnalytics.shared.track(
                "Sign In Failed",
                ["auth_method": "wallet", "error_code": LikemindedAnalytics.errorCode(for: error)]
            )
        }
    }

    func completeWalletSignIn(_ response: AppleAuthResponse) async {
        await saveSessionAndLoadPlacement(response, authProvider: "wallet")
    }

    func validateStoredAppleCredentialIfNeeded() async {
        guard authSession?.authProvider == "apple" else { return }
        guard let appleUserIdentifier = authSession?.appleUserIdentifier else { return }
        switch await AppleSignInSupport.credentialState(for: appleUserIdentifier) {
        case .authorized, .unavailable:
            return
        case .revoked, .notFound, .transferred:
            handleAppleCredentialRevoked()
        }
    }

    func handleAppleCredentialRevoked() {
        guard authSession?.authProvider == "apple" else { return }
        signOut()
        authError = "Your Apple sign-in is no longer valid. Please sign in again."
    }

    private func saveSessionAndLoadPlacement(
        _ response: AppleAuthResponse,
        authProvider: String,
        appleUserIdentifier: String? = nil
    ) async {
        let session = AuthSession(
            userId: response.user.id,
            token: response.sessionToken,
            email: response.user.email,
            fullName: response.user.fullName,
            appleUserIdentifier: appleUserIdentifier,
            authProvider: authProvider
        )
        AuthSessionStore.save(session)
        authSession = session
        if authProvider == "google" { AuthDiagnostics.log("Google session saved") }
        let method = LikemindedAnalytics.normalizedAuthMethod(authProvider)
        LikemindedAnalytics.shared.setUserId(session.userId)
        LikemindedAnalytics.shared.setUserProperty("auth_method", value: method)
        LikemindedAnalytics.shared.setUserProperty("app_platform", value: LikemindedAnalytics.currentPlatform)
        LikemindedAnalytics.shared.track("Sign In Completed", ["auth_method": method])
        await loadCurrentPlacement()
        applyDevProfileEmptyPreviewIfNeeded()
    }

    func signOut() {
        #if DEBUG
        suppressDevAuthBypass = true
        #endif
        AuthSessionStore.clear()
        LikemindedAnalytics.shared.resetIdentity()
        authSession = nil
        slice = nil
        placementId = nil
        realtimeSession = nil
        authError = nil
        loadError = nil
        voiceClientStorage?.disconnect()
    }

    func deleteAccount() async -> Bool {
        guard authSession != nil else { return false }
        let userId = authSession?.userId
        do {
            try await client.deleteAccount()
            if let userId {
                UserDefaults.standard.removeObject(forKey: "likeminded.profile-interview.\(userId)")
            }
            signOut()
            return true
        } catch {
            if (error as? AuthHTTPError)?.statusCode == 409 {
                authError = "We couldn't finish deleting your account. Log out, sign in with Apple again, then delete it."
            } else {
                authError = "Your account wasn't deleted. Check your connection and try again."
            }
            return false
        }
    }

    func deleteAccountErrorMessage() -> String? { authError }

    @discardableResult
    func loadCurrentPlacement() async -> Bool {
        guard isSignedIn else { return false }
        isLoading = true
        do {
            let result = try await client.fetchMyPlacement()
            applyProfileResult(result, source: "Saved placement")
            loadError = nil
            applyDevProfileEmptyPreviewIfNeeded()
            applyValidationLaunchOverrides()
            isLoading = false
            return true
        } catch {
            if slice == nil {
                sourceLabel = "Ready"
            }
            loadError = nil
            applyValidationLaunchOverrides()
            isLoading = false
            return false
        }
    }

    func markVoiceProfileStarted(mode: String) {
        voiceProfileStartedAt = Date()
        LikemindedAnalytics.shared.track("Voice Profile Started", ["voice_mode": mode])
    }

    func voiceProfileDurationSeconds() -> Int {
        guard let started = voiceProfileStartedAt else { return 0 }
        return max(0, Int(Date().timeIntervalSince(started)))
    }

    func startVoiceSession() async {
        guard isSignedIn else {
            authError = "Sign in before starting a voice profile."
            return
        }
        guard !isStartingVoice,
              ![RealtimeVoicePhase.connecting, .streaming, .speaking, .stopping]
                .map(\.rawValue)
                .contains(realtimeStatus) else { return }
        profileUpdateConfirmation = nil
        isStartingVoice = true
        realtimeStatus = "Opening"
        realtimeError = nil
        didPersistVoiceProfile = false
        voiceProfileStartedAt = Date()
        LikemindedAnalytics.shared.track("Voice Profile Started", ["voice_mode": "realtime_voice"])
        voiceClient.authToken = authSession?.token
        voiceClient.baseURL = client.baseURL
        voiceClient.basicInfo = basicInfo

        do {
            NSLog("[RealtimeVoice] requesting ephemeral session")
            let session = try await client.createRealtimeSession(
                reinterviewContext: concernFlag ? placementConcernContext : nil
            )
            guard let ephemeralKey = session.clientSecret.value else {
                throw URLError(.userAuthenticationRequired)
            }
            realtimeSession = session
            NSLog("[RealtimeVoice] ephemeral session ready model=%@", session.model)
            try await voiceClient.start(
                sdpOffer: "",
                model: session.model,
                voice: session.voice,
                ephemeralKey: ephemeralKey,
                onAudioLevel: { [weak self] level in
                    Task { @MainActor in
                        self?.realtimeInputLevel = level
                    }
                }
            ) { [weak self] update in
                self?.applyVoiceUpdate(update)
            }
        } catch {
            realtimeStatus = RealtimeVoicePhase.failed.rawValue
            realtimeError = error.localizedDescription
            let step = realtimeSession == nil ? "session_request" : "stream_connect"
            LikemindedAnalytics.shared.track(
                "Voice Profile Failed",
                [
                    "voice_mode": "realtime_voice",
                    "step": step,
                    "error_code": LikemindedAnalytics.errorCode(for: error)
                ]
            )
        }

        isStartingVoice = false
    }

    func stopVoiceSession() async {
        await voiceClientStorage?.stop()
    }

    func resetVoiceSession() {
        voiceClientStorage?.disconnect()
        realtimeSession = nil
        realtimeStatus = RealtimeVoicePhase.idle.rawValue
        realtimeInputLevel = 0
        realtimeError = nil
        realtimeTranscript = ""
        capturedVoiceSignals = []
        didPersistVoiceProfile = false
    }

    func seedVoiceSessionPreviewIfNeeded() {
        #if DEBUG
        guard ProcessInfo.processInfo.arguments.contains("--likeminded-dev-voice-preview") else { return }
        profileUpdateConfirmation = nil
        realtimeStatus = RealtimeVoicePhase.stopped.rawValue
        realtimeError = nil
        capturedVoiceSignals = [
            "Prefers slow, honest conversation",
            "Values steady and thoughtful pacing",
            "Enjoys depth over small talk"
        ]
        didPersistVoiceProfile = true
        #endif
    }

    func removeCapturedVoiceSignal(at index: Int) {
        guard capturedVoiceSignals.indices.contains(index) else { return }
        capturedVoiceSignals.remove(at: index)
        didPersistVoiceProfile = !capturedVoiceSignals.isEmpty
    }

    func synthesizePlacementFromVoice() async {
        let answers = capturedVoiceSignals.isEmpty ? currentReflectionAnswers : capturedVoiceSignals
        reflectionDraft = answers.joined(separator: "\n")
        isSynthesizingPlacement = true
        await loadSlice()
        isSynthesizingPlacement = false
    }

    func completeVoiceSession() async -> Bool {
        guard didPersistVoiceProfile else {
            realtimeError = "Keep talking until your profile is saved."
            return false
        }
        profileUpdateConfirmation = nil
        #if DEBUG
        let isVoicePreview = ProcessInfo.processInfo.arguments.contains("--likeminded-dev-voice-preview")
        let previewSummary = capturedVoiceSignals.joined(separator: " · ")
        if isVoicePreview {
            do {
                _ = try await client.updateProfile(reflectionSummary: previewSummary)
            } catch {
                realtimeError = "The validation voice profile could not be persisted. Try again."
                return false
            }
        }
        #endif
        await stopVoiceSession()
        guard await loadCurrentPlacement() else {
            realtimeError = "Your profile was saved, but placement could not be loaded. Try again."
            LikemindedAnalytics.shared.track(
                "Voice Profile Failed",
                [
                    "voice_mode": "realtime_voice",
                    "step": "placement_load",
                    "error_code": "unknown"
                ]
            )
            return false
        }
        #if DEBUG
        if isVoicePreview, slice?.profile.reflection.summary != previewSummary {
            realtimeError = "The validation voice profile was not returned by the profile API."
            return false
        }
        #endif
        profileUpdateConfirmation = "Voice profile saved"
        LikemindedAnalytics.shared.setUserProperty("has_completed_voice_profile", value: true)
        LikemindedAnalytics.shared.track(
            "Voice Profile Completed",
            [
                "voice_mode": "realtime_voice",
                "duration_seconds": voiceProfileDurationSeconds()
            ]
        )
        return true
    }

    func loadSlice() async {
        isLoading = true
        hasConfirmedConnection = false

        do {
            let result = try await client.fetchMyPlacement()
            applyProfileResult(result, source: "Saved placement")
            loadError = nil
        } catch {
            sourceLabel = "Ready"
            loadError = "No saved placement yet. Start a voice profile to create one."
        }

        isLoading = false
    }

    func updatePlacementState(_ newState: PlacementState) {
        withMutableSlice { next in
            next.placement.userState = newState
        }

        if !canOpenConnection {
            hasConfirmedConnection = false
        }
    }

    func acceptPlacement() {
        withMutableSlice { next in
            var updatedProfile = next.profile
            updatedProfile = SynthesizedProfile(
                profileId: updatedProfile.profileId,
                displayName: updatedProfile.displayName,
                basicInfo: updatedProfile.basicInfo,
                values: updatedProfile.values,
                communicationStyle: updatedProfile.communicationStyle,
                emotionalRhythm: updatedProfile.emotionalRhythm,
                relationshipIntent: updatedProfile.relationshipIntent,
                interests: updatedProfile.interests,
                privacy: updatedProfile.privacy,
                reflection: ProfileReflection(
                    summary: editedReflection,
                    strengths: updatedProfile.reflection.strengths,
                    nextQuestion: updatedProfile.reflection.nextQuestion
                )
            )
            next.profile = updatedProfile
        }
        Task {
            try? await client.updateProfile(reflectionSummary: editedReflection, signals: slice?.signals)
            await updatePlacementAction("accept")
        }
    }

    func dismissProfileSignal(_ title: String) async -> Bool {
        guard let originalSignals = slice?.signals else { return false }
        profileUpdateConfirmation = nil
        var updatedSignals = originalSignals

        switch title {
        case "Communication":
            updatedSignals.communicationStyle = nil
        case "Energy":
            updatedSignals.socialEnergy = nil
        case "Trust":
            updatedSignals.trustPattern = nil
        case "Relating":
            updatedSignals.attachment = nil
        case "Humor":
            updatedSignals.humorStyle = nil
        default:
            return false
        }

        withMutableSlice { next in
            next.signals = updatedSignals
        }

        do {
            _ = try await client.updateProfile(signals: updatedSignals)
            loadError = nil
            profileUpdateConfirmation = "Profile interpretation removed"
            return true
        } catch {
            withMutableSlice { next in
                next.signals = originalSignals
            }
            loadError = "That interpretation could not be removed. Please try again."
            return false
        }
    }

    func correctProfileSignal(_ title: String, value: String) async -> Bool {
        let corrected = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !corrected.isEmpty, let originalSignals = slice?.signals else { return false }
        profileUpdateConfirmation = nil
        var updatedSignals = originalSignals

        switch title {
        case "Communication":
            var style = updatedSignals.communicationStyle ?? ProfileSignals.CommunicationStyle()
            style.primary = corrected
            updatedSignals.communicationStyle = style
        case "Energy":
            updatedSignals.socialEnergy = corrected
        case "Trust":
            updatedSignals.trustPattern = corrected
        case "Relating":
            updatedSignals.attachment = corrected
        case "Humor":
            updatedSignals.humorStyle = corrected
        default:
            return false
        }

        withMutableSlice { next in
            next.signals = updatedSignals
        }

        do {
            _ = try await client.updateProfile(signals: updatedSignals)
            loadError = nil
            profileUpdateConfirmation = "Profile interpretation saved"
            return true
        } catch {
            withMutableSlice { next in
                next.signals = originalSignals
            }
            loadError = "That correction could not be saved. Please try again."
            return false
        }
    }

    func updateProfileSummary(_ summary: String) async -> Bool {
        let corrected = summary.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !corrected.isEmpty, let originalSlice = slice else { return false }
        profileUpdateConfirmation = nil

        withMutableSlice { next in
            let current = next.profile
            next.profile = SynthesizedProfile(
                profileId: current.profileId,
                displayName: current.displayName,
                basicInfo: current.basicInfo,
                values: current.values,
                communicationStyle: current.communicationStyle,
                emotionalRhythm: current.emotionalRhythm,
                relationshipIntent: current.relationshipIntent,
                interests: current.interests,
                privacy: current.privacy,
                reflection: ProfileReflection(
                    summary: corrected,
                    strengths: current.reflection.strengths,
                    nextQuestion: current.reflection.nextQuestion
                )
            )
        }
        editedReflection = corrected

        do {
            _ = try await client.updateProfile(reflectionSummary: corrected)
            loadError = nil
            profileUpdateConfirmation = "Profile update saved"
            return true
        } catch {
            slice = originalSlice
            editedReflection = originalSlice.profile.reflection.summary
            loadError = "That profile update could not be saved. Please try again."
            return false
        }
    }

    func deferPlacement() {
        Task { await updatePlacementAction("defer") }
    }

    func selectSecondaryCircle(id: String) async -> Bool {
        await updatePlacementAction("select_secondary", circleId: id)
    }

    func confirmConnection() {
        hasConfirmedConnection = true
    }

    func resetConnection() {
        hasConfirmedConnection = false
    }

    private func withMutableSlice(_ update: (inout ReflectPlaceConnectSlice) -> Void) {
        var next = activeSlice
        update(&next)
        slice = next
    }

    func createProfileFromInterview() async {
        await createProfileFromInterview(transcript: voiceClientStorage?.interviewTranscript ?? "")
    }

    func startReinterview() async {
        await startVoiceSession()
    }

    func completeOnboarding(_ info: BasicInfo) {
        basicInfo = info
        loadError = nil
    }

    @discardableResult
    func updateProfileBasics(
        name: String,
        city: String,
        gender: Gender?,
        dateOfBirth: String?,
        pincode: String?,
        interests: [String] = []
    ) async -> Bool {
        guard isSignedIn else { return false }
        let existing = basicInfo ?? slice?.profile.basicInfo
        let update = BasicInfoUpdate(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            gender: (gender ?? existing?.gender)?.rawValue,
            dateOfBirth: dateOfBirth ?? existing?.dateOfBirth,
            city: city.trimmingCharacters(in: .whitespacesAndNewlines),
            pincode: pincode ?? existing?.pincode
        )
        let interestModels = interests.map { Interest(area: "general", label: $0, depth: .active) }
        do {
            let profile = try await client.updateProfile(basicInfo: update, interests: interestModels.isEmpty ? nil : interestModels)
            if let info = profile.basicInfo {
                basicInfo = info
            }
            loadError = nil
            LikemindedAnalytics.shared.track(
                "Profile Basics Completed",
                ["interests_count": interests.count]
            )
            return true
        } catch {
            loadError = "Profile could not be saved."
            return false
        }
    }

    @discardableResult
    func refreshProfileFromReflection(_ answers: [String]) async -> Bool {
        guard isSignedIn else { return false }
        isSynthesizingPlacement = true
        defer { isSynthesizingPlacement = false }
        do {
            let result = try await client.createProfileFromInterview(
                interviewTranscript: answers.joined(separator: "\n"),
                reflectionAnswers: answers
            )
            applyProfileResult(result, source: "Voice profile refreshed")
            loadError = nil
            LikemindedAnalytics.shared.setUserProperty("has_completed_voice_profile", value: true)
            LikemindedAnalytics.shared.track(
                "Voice Profile Completed",
                [
                    "voice_mode": "written_reflection",
                    "duration_seconds": voiceProfileDurationSeconds()
                ]
            )
            return true
        } catch {
            loadError = "Voice profile refresh could not be saved."
            LikemindedAnalytics.shared.track(
                "Voice Profile Failed",
                [
                    "voice_mode": "written_reflection",
                    "step": "reflection_save",
                    "error_code": LikemindedAnalytics.errorCode(for: error)
                ]
            )
            return false
        }
    }

    private func createProfileFromInterview(transcript: String) async {
        let transcript = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !transcript.isEmpty else { return }
        guard isSignedIn else {
            authError = "Sign in before creating a profile."
            return
        }
        isSynthesizingPlacement = true
        sourceLabel = "AI interview..."

        do {
            let result = try await client.createProfileFromInterview(
                interviewTranscript: transcript,
                reflectionAnswers: currentReflectionAnswers.isEmpty ? nil : currentReflectionAnswers
            )

            guard !result.profileId.isEmpty else {
                throw URLError(.zeroByteResource)
            }

            applyProfileResult(result, source: result.placement.isNewCircle ? "New circle for you" : "AI Interview Profile")
            loadError = nil
        } catch {
            sourceLabel = "Retry"
            loadError = "Profile creation failed. Check the API connection and try again."
            LikemindedAnalytics.shared.track(
                "Voice Profile Failed",
                [
                    "voice_mode": "realtime_voice",
                    "step": "profile_save",
                    "error_code": LikemindedAnalytics.errorCode(for: error)
                ]
            )
        }

        isSynthesizingPlacement = false
        isLoading = false
    }

    func submitFeedback(rating: Int, message: String) async {
        guard !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        do {
            try await client.submitFeedback(
                profileId: slice?.profile.profileId,
                placementId: placementId,
                rating: rating,
                message: message,
                appVersion: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0"
            )
        } catch {
            loadError = "Feedback could not be sent. Please try again."
        }
    }

    func reportPlacementConcern(_ message: String) async {
        let note = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !note.isEmpty else { return }
        placementConcern = note
        concernFlag = true
        try? await client.registerCircleConcern(message: note)
        await submitFeedback(rating: 2, message: "Circle fit concern: \(note)")
    }

    func fetchCircles() async {
        isLoadingCircles = true
        defer { isLoadingCircles = false }
        do {
            async let catalog = client.fetchCircles()
            async let joined = isSignedIn ? client.fetchMyCircles() : []
            circles = try await catalog
            joinedCircles = try await joined
            circleError = nil
        } catch {
            circleError = "Circles could not be loaded."
        }
    }

    func fetchCommunities() async {
        isLoadingCommunities = true
        defer { isLoadingCommunities = false }
        do {
            communities = try await client.fetchCommunities()
        } catch {
            communityError = "Communities could not be loaded."
            return
        }

        if isSignedIn {
            do {
                joinedCommunities = try await client.fetchMyCommunities()
            } catch {
                joinedCommunities = []
            }
        } else {
            joinedCommunities = []
        }
        communityError = nil
        applyDevCommunityErrorIfNeeded()
    }

    func joinCommunity(id: String) async {
        do {
            try await client.joinCommunity(id: id)
            await fetchCommunities()
            LikemindedAnalytics.shared.setUserProperty(
                "communities_joined_count",
                value: joinedCommunities.count
            )
            LikemindedAnalytics.shared.track("Community Joined", ["community_id": id])
        } catch {
            communityError = "Community could not be joined."
        }
    }

    func leaveCommunity(id: String) async {
        do {
            try await client.leaveCommunity(id: id)
            await fetchCommunities()
        } catch {
            communityError = "Community could not be left."
        }
    }

    func createCommunity(name: String, summary: String, themes: [String]) async -> Community? {
        do {
            let community = try await client.createCommunity(name: name, summary: summary, themes: themes)
            await fetchCommunities()
            communityError = nil
            applyDevCommunityErrorIfNeeded()
            return community
        } catch {
            communityError = "Community could not be created."
            return nil
        }
    }

    func fetchCommunityMembers(id: String) async {
        isLoadingCommunityMembers = true
        defer { isLoadingCommunityMembers = false }
        do {
            communityMembers = try await client.fetchCommunityMembers(id: id)
            communityMembersCommunityId = id
            communityError = nil
            applyDevCommunityErrorIfNeeded()
        } catch {
            communityMembers = []
            communityMembersCommunityId = nil
            communityError = "Community members could not be loaded."
        }
    }

    func clearCommunityMembers() {
        communityMembers = []
        communityMembersCommunityId = nil
    }

    func createMeeting(
        kind: String,
        targetId: String,
        title: String,
        scheduledAt: String,
        location: String,
        details: String
    ) async -> Meeting? {
        do {
            let meeting = try await client.createMeeting(
                kind: kind,
                targetId: targetId,
                title: title,
                scheduledAt: scheduledAt,
                location: location,
                details: details
            )
            await fetchMeetings()
            meetingError = nil
            return meeting
        } catch {
            meetingError = "Event could not be created."
            return nil
        }
    }

    func fetchMeetings() async {
        guard isSignedIn else { return }
        isLoadingMeetings = true
        defer { isLoadingMeetings = false }
        do {
            let response = try await client.fetchMeetings()
            meetingRsvps = response.rsvps
            upcomingMeetings = response.upcoming
            pastMeetings = response.past
            meetingError = nil
        } catch {
            meetingError = "Meetups could not be loaded."
        }
    }

    func updateMeetingRSVP(kind: String, available: Bool) async {
        do {
            try await client.updateMeetingRSVP(kind: kind, available: available)
            if kind == "circle" {
                meetingRsvps = MeetingRsvps(circle: available, community: meetingRsvps.community)
            } else {
                meetingRsvps = MeetingRsvps(circle: meetingRsvps.circle, community: available)
            }
            meetingError = nil
            if available {
                LikemindedAnalytics.shared.setUserProperty("has_rsvped", value: true)
            }
            LikemindedAnalytics.shared.track(
                "RSVP Submitted",
                ["rsvp_kind": kind, "rsvp_available": available]
            )
        } catch {
            meetingError = "RSVP could not be saved."
            LikemindedAnalytics.shared.track(
                "RSVP Failed",
                [
                    "rsvp_kind": kind,
                    "rsvp_available": available,
                    "error_code": LikemindedAnalytics.errorCode(for: error)
                ]
            )
        }
    }

    func saveMeetingRecapNote(meetingId: String, note: String) async {
        do {
            try await client.saveMeetingRecapNote(meetingId: meetingId, note: note)
            await fetchMeetings()
        } catch {
            meetingError = "Recap note could not be saved."
        }
    }

    func joinMeeting(id: String) async throws -> LiveKitJoinToken {
        try await LiveKitTokenProvider(client: client).token(for: id)
    }

    func fetchNotifications() async {
        guard isSignedIn else { return }
        do {
            let response = try await client.fetchNotifications()
            notifications = response.notifications
            activityItems = response.activity
            notificationError = nil
        } catch {
            notificationError = "Notifications could not be loaded."
        }
    }

    func markNotificationsRead() {
        readNotificationIds = Set(notifications.map(\.id))
    }

    func fetchSoulmateStatus() async {
        guard isSignedIn else { return }
        soulmateStatusGeneration += 1
        let generation = soulmateStatusGeneration
        isLoadingSoulmate = true
        defer {
            if generation == soulmateStatusGeneration {
                isLoadingSoulmate = false
            }
        }
        do {
            let status = try await client.fetchSoulmateStatus()
            guard generation == soulmateStatusGeneration else { return }
            soulmateEnabled = status.enabled
            soulmatePendingSelections = status.pendingSelections
            soulmatePreferences = status.preferences ?? .defaults
            let matches = try await client.fetchSoulmateMatches()
            guard generation == soulmateStatusGeneration else { return }
            soulmateMatches = matches
            var previews: [String: ChatMessage] = [:]
            for match in matches {
                let messages = try await client.fetchMessages(matchId: match.matchId)
                guard generation == soulmateStatusGeneration else { return }
                if let last = messages.last {
                    previews[match.matchId] = last
                }
            }
            guard generation == soulmateStatusGeneration else { return }
            chatPreviews = previews
            soulmateError = nil
        } catch {
            guard generation == soulmateStatusGeneration else { return }
            soulmateError = "Soulmate could not be loaded."
        }
    }

    func setSoulmateEnabled(_ enabled: Bool) async {
        let previous = soulmateEnabled
        // Invalidate in-flight status fetches before optimistic publish so a stale GET
        // cannot snap the toggle (and later UI) back to the pre-tap value.
        soulmateStatusGeneration += 1
        // Optimistic publish so Toggle bindings do not snap back while the API awaits.
        soulmateEnabled = enabled
        do {
            try await client.setSoulmateEnabled(enabled)
            await fetchSoulmateStatus()
        } catch {
            soulmateEnabled = previous
            soulmateError = "Soulmate preference could not be saved."
        }
    }

    func saveSoulmatePreferences(_ preferences: SoulmatePreferences) async -> Bool {
        do {
            soulmatePreferences = try await client.setSoulmatePreferences(preferences)
            soulmateError = nil
            return true
        } catch {
            soulmateError = "Soulmate preferences could not be saved."
            return false
        }
    }

    func submitSoulmateSelection(meetingId: String, selectedUserIds: [String]) async {
        do {
            try await client.submitSoulmateSelection(meetingId: meetingId, selectedUserIds: selectedUserIds)
            await fetchSoulmateStatus()
        } catch {
            soulmateError = "Soulmate selection could not be saved."
        }
    }

    func fetchSoulmateMatchDetail(id: String) async throws -> SoulmateMatchDetail {
        try await client.fetchSoulmateMatchDetail(id: id)
    }

    func fetchMessages(matchId: String) async throws -> [ChatMessage] {
        try await client.fetchMessages(matchId: matchId)
    }

    func sendMessage(matchId: String, text: String) async throws -> ChatMessage {
        try await client.sendMessage(matchId: matchId, text: text)
    }

    private var placementConcernContext: String {
        [
            "User concern: \(placementConcern)",
            "Current circle: \(currentPlacement.primaryCircle.name)",
            "Current profile summary: \(activeSlice.profile.reflection.summary)",
            "Existing voice/profile state should be reused; ask only what is needed to correct placement."
        ].joined(separator: "\n")
    }

    @discardableResult
    private func updatePlacementAction(_ action: String, circleId: String? = nil) async -> Bool {
        do {
            let result = try await client.updatePlacement(action: action, circleId: circleId)
            applyProfileResult(result, source: "Placement updated")
            if action != "accept" && action != "select_secondary" {
                hasConfirmedConnection = false
            }
            loadError = nil
            return true
        } catch {
            loadError = "Placement update failed. Please retry."
            return false
        }
    }

    private func applyProfileResult(_ result: ProfileCircleMatchResult, source: String) {
        let style = result.signals.communicationStyle?.primary ?? "balanced"
        let energy = result.signals.socialEnergy ?? "steady"
        let attachment = result.signals.attachment ?? "secure"
        var newSlice = PrototypeData.reflectPlaceConnectSlice
        newSlice.profile = SynthesizedProfile(
            profileId: result.profileId,
            displayName: result.basicInfo?.name ?? basicInfo?.name ?? "You",
            basicInfo: result.basicInfo ?? basicInfo,
            values: deriveValues(from: result.signals),
            communicationStyle: style,
            emotionalRhythm: energy,
            relationshipIntent: attachment,
            interests: result.interests?.isEmpty == false ? result.interests! : deriveInterests(from: result.signals),
            privacy: ProfilePrivacy(aiReflectionVisibleToUser: true, matchExplanationVisibleToMatches: false),
            reflection: ProfileReflection(
                summary: result.profileSummary?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
                    ? result.profileSummary!
                    : "AI extracted your personality from \(estimateWordCount(from: voiceClientStorage?.interviewTranscript ?? "")) words of voice conversation.",
                strengths: deriveStrengths(from: result.signals),
                nextQuestion: nextQuestion(from: result.signals)
            )
        )
        newSlice.placement = result.placement
        newSlice.signals = result.signals
        newSlice.hiddenSignals = result.hiddenSignals
        slice = newSlice
        placementId = result.placementId
        editedReflection = newSlice.profile.reflection.summary
        sourceLabel = source
        applyConcernState(concernFlag: result.concernFlag, placementConcern: result.placementConcern)
    }

    private func applyConcernState(concernFlag: Bool?, placementConcern: String?) {
        if concernFlag == true {
            self.concernFlag = true
        }
        if let placementConcern {
            let trimmed = placementConcern.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                self.placementConcern = trimmed
            }
        }
        if self.concernFlag && self.placementConcern.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            self.placementConcern = Self.defaultPlacementConcernCopy
        }
    }

    private func applyDevProfileConcernLaunchArg(from arguments: [String]) {
        guard arguments.contains("--likeminded-dev-profile-concern") else { return }
        let message = Self.argumentValue(after: "--likeminded-dev-profile-concern", in: arguments)
            ?? Self.defaultPlacementConcernCopy
        placementConcern = message
        concernFlag = true
    }

    private func applyDevTabLaunchArg(from arguments: [String]) {
        if arguments.contains("--likeminded-start-circles") || arguments.contains("--likeminded-start-circle-detail") {
            requestedTab = .circles
        } else if arguments.contains("--likeminded-start-create-event")
            || arguments.contains("--likeminded-start-create-community")
            || arguments.contains("--likeminded-start-community-members")
            || arguments.contains("--likeminded-start-community-detail")
            || arguments.contains("--likeminded-start-communities") {
            requestedTab = .communities
        } else if arguments.contains("--likeminded-start-soulmate")
            || arguments.contains("--likeminded-start-soulmate-selection")
            || arguments.contains("--likeminded-start-chat") {
            requestedTab = .soulmate
        } else if arguments.contains("--likeminded-start-profile")
            || arguments.contains("--likeminded-start-settings")
            || arguments.contains("--likeminded-start-settings-info")
            || arguments.contains("--likeminded-start-settings-support") {
            requestedTab = .profile
        } else if arguments.contains("--likeminded-start-past-meet-detail") {
            requestedTab = .meet
            pendingPastMeetDetail = true
        }
    }

    private func applyValidationLaunchOverrides() {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        applyDevProfileConcernLaunchArg(from: arguments)
        applyDevTabLaunchArg(from: arguments)
        #endif
    }

    private func estimateWordCount(from transcript: String) -> Int {
        transcript.split { $0.isWhitespace || $0.isNewline }.count
    }

    private func deriveValues(from signals: ProfileSignals) -> [String] {
        var values: [String] = []
        if signals.bigFive.openness > 0.65 { values.append("curiosity") }
        if signals.bigFive.conscientiousness > 0.65 { values.append("intentionality") }
        if signals.bigFive.agreeableness > 0.65 { values.append("warmth") }
        if signals.bigFive.neuroticism > 0.6 { values.append("emotional depth") }
        if signals.trustPattern == "fastTrust" { values.append("generous trust") }
        if signals.socialEnergy == "low" { values.append("presence") }
        if signals.socialEnergy == "high" { values.append("energy") }
        if values.isEmpty { values = ["authenticity", "thoughtful connection"] }
        return values
    }

    private func deriveStrengths(from signals: ProfileSignals) -> [String] {
        var strengths: [String] = []
        if signals.bigFive.openness > 0.6 { strengths.append("Open to new ideas and experiences") }
        if signals.bigFive.agreeableness > 0.6 { strengths.append("Warm and cooperative with others") }
        if signals.bigFive.extraversion > 0.6 { strengths.append("Energetic in social settings") }
        if signals.bigFive.extraversion < 0.4 { strengths.append("Thoughtful and reflective listener") }
        if signals.trustPattern == "slowTrust" { strengths.append("Builds deep, earned trust over time") }
        if signals.communicationStyle?.primary == "direct" { strengths.append("Communicates clearly and honestly") }
        if signals.communicationStyle?.primary == "warm" { strengths.append("Makes others feel heard and understood") }
        if signals.communicationStyle?.primary == "analytical" { strengths.append("Thinks deeply and communicates with precision") }
        if strengths.isEmpty { strengths = ["Authentic communicator", "Thoughtful presence"] }
        return Array(strengths.prefix(4))
    }

    private func deriveInterests(from signals: ProfileSignals) -> [Interest] {
        var interests: [Interest] = []
        if signals.bigFive.openness > 0.6 { interests.append(Interest(area: "mind", label: "ideas", depth: .active)) }
        if signals.socialEnergy == "high" { interests.append(Interest(area: "community", label: "community", depth: .active)) }
        if signals.socialEnergy == "low" { interests.append(Interest(area: "connection", label: "1:1 conversation", depth: .deep)) }
        if signals.bigFive.conscientiousness > 0.6 { interests.append(Interest(area: "work", label: "meaningful work", depth: .active)) }
        if signals.bigFive.agreeableness > 0.6 { interests.append(Interest(area: "people", label: "people", depth: .active)) }
        if interests.isEmpty {
            interests = [
                Interest(area: "connection", label: "genuine connection", depth: .active),
                Interest(area: "connection", label: "meaningful conversation", depth: .active)
            ]
        }
        return interests
    }

    private func nextQuestion(from signals: ProfileSignals) -> String {
        if signals.bigFive.openness > 0.6 {
            return "What idea has captured your curiosity recently?"
        }
        if signals.bigFive.agreeableness > 0.6 {
            return "When do you feel most at peace with the people around you?"
        }
        if signals.bigFive.extraversion > 0.6 {
            return "What kind of social setting makes you feel most alive?"
        }
        return "What kind of connection are you hoping to find here?"
    }

    private func applyVoiceUpdate(_ update: RealtimeVoiceUpdate) {
        realtimeStatus = update.phase.rawValue

        if let message = update.message {
            realtimeError = update.phase == .failed ? message : nil
            if update.phase != .failed {
                sourceLabel = message
            }
        }

        if let transcript = update.transcript, !transcript.isEmpty {
            realtimeTranscript = transcript
            let signals = Self.signals(from: realtimeTranscript)
            if !signals.isEmpty {
                capturedVoiceSignals = signals
            }
        }

        // Auto-submit transcript when voice session ends with content
        if update.didPersistProfile {
            didPersistVoiceProfile = true
            concernFlag = false
            placementConcern = ""
            Task {
                await loadCurrentPlacement()
            }
        }
    }

    private static func argumentValue(after flag: String, in arguments: [String]) -> String? {
        guard let index = arguments.firstIndex(of: flag), arguments.indices.contains(index + 1) else {
            return nil
        }
        return arguments[index + 1]
    }

    private static func signals(from transcript: String) -> [String] {
        transcript
            .components(separatedBy: .newlines)
            .map { line in
                line
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                    .trimmingCharacters(in: CharacterSet(charactersIn: "-•*0123456789. "))
            }
            .filter { !$0.isEmpty && $0.count > 5 }
            .prefix(5)
            .map { String($0) }
    }
}
