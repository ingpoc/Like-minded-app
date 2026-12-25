import Foundation

struct ProfileCircleMatchRequest: Encodable {
    let interviewTranscript: String?
    let reflectionAnswers: [String]?
}

struct ProfileCircleMatchResult: Decodable {
    let profileId: String
    let signals: ProfileSignals
    let placement: CirclePlacement
    let allCircleFits: [CircleFitScore]?
    let placementId: String?
    let profileSummary: String?
    let basicInfo: BasicInfo?
    let interests: [Interest]?
    let hiddenSignals: HiddenSignals?
    let concernFlag: Bool?
    let placementConcern: String?
}

struct CircleFitScore: Decodable, Identifiable {
    let circleId: String
    let name: String
    let score: Double

    var id: String { circleId }
}

struct CommunitiesResponse: Decodable {
    let communities: [Community]
}

struct CommunityResponse: Decodable {
    let community: Community
}

struct CreateCommunityRequest: Encodable {
    let name: String
    let summary: String
    let themes: [String]
}

struct CirclesResponse: Decodable {
    let circles: [PlacementCircle]
}

struct MeetingRSVPRequest: Encodable {
    let kind: String
    let available: Bool
}

struct LikemindedAPIClient {
    var baseURL = LikemindedAPIClient.defaultBaseURL()
    var authToken: String?

    private let deviceId = DeviceIdentity.current

    static func defaultBaseURL() -> URL {
        if let override = ProcessInfo.processInfo.environment["LIKEMINDED_API_BASE_URL"],
           let url = URL(string: override),
           !override.isEmpty {
            return url
        }
        if let configured = Bundle.main.object(forInfoDictionaryKey: "LIKEMINDED_API_BASE_URL") as? String,
           let url = URL(string: configured),
           !configured.isEmpty {
            return url
        }
        return URL(string: "https://likeminded-api.onrender.com")!
    }

    private func applyCommonHeaders(_ request: inout URLRequest, isJSON: Bool = true) {
        if isJSON {
            request.setValue("application/json", forHTTPHeaderField: "content-type")
        }
        request.setValue(deviceId, forHTTPHeaderField: "X-Device-Id")
        if let authToken {
            request.setValue("Bearer \(authToken)", forHTTPHeaderField: "Authorization")
        }
    }

    func authenticateWithGoogle(idToken: String) async throws -> AppleAuthResponse {
        let url = baseURL.appendingPathComponent("/v1/auth/google")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 60
        applyCommonHeaders(&request)
        request.httpBody = try JSONEncoder().encode(GoogleAuthRequest(idToken: idToken))

        let (data, response) = try await URLSession.shared.data(for: request)
        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
        AuthDiagnostics.log("Google API status \(statusCode)")
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw AuthHTTPError(statusCode: (response as? HTTPURLResponse)?.statusCode ?? 0)
        }
        do {
            return try JSONDecoder().decode(AppleAuthResponse.self, from: data)
        } catch {
            AuthDiagnostics.log("Google API response decode failed")
            throw error
        }
    }

    func authenticateWithApple(
        identityToken: String,
        authorizationCode: String?,
        fullName: String?,
        nonce: String? = nil
    ) async throws -> AppleAuthResponse {
        let url = baseURL.appendingPathComponent("/v1/auth/apple")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        applyCommonHeaders(&request)
        request.httpBody = try JSONEncoder().encode(
            AppleAuthRequest(
                identityToken: identityToken,
                authorizationCode: authorizationCode,
                fullName: fullName,
                nonce: nonce
            )
        )

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw AuthHTTPError(statusCode: (response as? HTTPURLResponse)?.statusCode ?? 0)
        }
        return try JSONDecoder().decode(AppleAuthResponse.self, from: data)
    }

    func createRealtimeSession(reinterviewContext: String?) async throws -> RealtimeSessionEnvelope {
        let url = baseURL.appendingPathComponent("/v1/realtime/session")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        applyCommonHeaders(&request)
        if let reinterviewContext, !reinterviewContext.isEmpty {
            request.setValue(
                reinterviewContext
                    .replacingOccurrences(of: "\r", with: " ")
                    .replacingOccurrences(of: "\n", with: " | "),
                forHTTPHeaderField: "X-Likeminded-Reinterview-Context"
            )
        }

        let (data, _) = try await URLSession.shared.data(for: request)
        return try JSONDecoder().decode(RealtimeSessionEnvelope.self, from: data)
    }

    func fetchReflectPlaceConnect(reflectionAnswers: [String]) async throws -> ReflectPlaceConnectSlice {
        let url = baseURL.appendingPathComponent("/v1/mvp/reflect-place-connect")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        applyCommonHeaders(&request)
        request.httpBody = try JSONEncoder().encode(
            ReflectPlaceConnectRequest(reflectionAnswers: reflectionAnswers)
        )

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw URLError(.badServerResponse)
        }

        return try JSONDecoder().decode(ReflectPlaceConnectSlice.self, from: data)
    }

    func createProfileFromInterview(interviewTranscript: String?, reflectionAnswers: [String]?) async throws -> ProfileCircleMatchResult {
        let url = baseURL.appendingPathComponent("/v1/discover")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        applyCommonHeaders(&request)
        request.httpBody = try JSONEncoder().encode(
            ProfileCircleMatchRequest(
                interviewTranscript: interviewTranscript,
                reflectionAnswers: reflectionAnswers
            )
        )

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw URLError(.badServerResponse)
        }

        return try JSONDecoder().decode(ProfileCircleMatchResult.self, from: data)
    }

    func fetchMyPlacement() async throws -> ProfileCircleMatchResult {
        let url = baseURL.appendingPathComponent("/v1/me/placement")
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        applyCommonHeaders(&request)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw URLError(.resourceUnavailable)
        }
        return try JSONDecoder().decode(ProfileCircleMatchResult.self, from: data)
    }

    func updateProfile(
        reflectionSummary: String? = nil,
        signals: ProfileSignals? = nil,
        basicInfo: BasicInfoUpdate? = nil,
        interests: [Interest]? = nil
    ) async throws -> UserProfile {
        let url = baseURL.appendingPathComponent("/v1/me/profile")
        var request = URLRequest(url: url)
        request.httpMethod = "PATCH"
        applyCommonHeaders(&request)
        request.httpBody = try JSONEncoder().encode(
            ProfileUpdateRequest(reflectionSummary: reflectionSummary, signals: signals, basicInfo: basicInfo, interests: interests)
        )
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(UserProfileResponse.self, from: data).profile
    }

    func updatePlacement(action: String, circleId: String? = nil) async throws -> ProfileCircleMatchResult {
        let url = baseURL.appendingPathComponent("/v1/me/placement/actions")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        applyCommonHeaders(&request)
        request.httpBody = try JSONEncoder().encode(PlacementActionRequest(action: action, circleId: circleId))
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(ProfileCircleMatchResult.self, from: data)
    }

    func registerCircleConcern(message: String? = nil) async throws {
        let url = baseURL.appendingPathComponent("/v1/me/circles/concern")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        applyCommonHeaders(&request)
        if let message, !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            request.httpBody = try JSONEncoder().encode(["message": message.trimmingCharacters(in: .whitespacesAndNewlines)])
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (_, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw URLError(.badServerResponse)
        }
    }

    func fetchCircles() async throws -> [PlacementCircle] {
        let url = baseURL.appendingPathComponent("/v1/circles")
        let (data, response) = try await URLSession.shared.data(from: url)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(CirclesResponse.self, from: data).circles
    }

    func fetchMyCircles() async throws -> [PlacementCircle] {
        let url = baseURL.appendingPathComponent("/v1/me/circles")
        var request = URLRequest(url: url)
        applyCommonHeaders(&request, isJSON: false)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(CirclesResponse.self, from: data).circles
    }

    func fetchCommunities() async throws -> [Community] {
        let url = baseURL.appendingPathComponent("/v1/communities")
        let (data, response) = try await URLSession.shared.data(from: url)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(CommunitiesResponse.self, from: data).communities
    }

    func fetchMyCommunities() async throws -> [Community] {
        let url = baseURL.appendingPathComponent("/v1/me/communities")
        var request = URLRequest(url: url)
        applyCommonHeaders(&request, isJSON: false)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(CommunitiesResponse.self, from: data).communities
    }

    func joinCommunity(id: String) async throws {
        try await updateCommunityMembership(id: id, action: "join")
    }

    func leaveCommunity(id: String) async throws {
        try await updateCommunityMembership(id: id, action: "leave")
    }

    func createCommunity(name: String, summary: String, themes: [String]) async throws -> Community {
        let url = baseURL.appendingPathComponent("/v1/communities")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        applyCommonHeaders(&request)
        request.httpBody = try JSONEncoder().encode(CreateCommunityRequest(name: name, summary: summary, themes: themes))
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(CommunityResponse.self, from: data).community
    }

    func updateMeetingRSVP(kind: String, available: Bool) async throws {
        let url = baseURL.appendingPathComponent("/v1/meetings/rsvp")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        applyCommonHeaders(&request)
        request.httpBody = try JSONEncoder().encode(MeetingRSVPRequest(kind: kind, available: available))
        let (_, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw URLError(.badServerResponse)
        }
    }

    func fetchMeetings() async throws -> MeetingsResponse {
        let url = baseURL.appendingPathComponent("/v1/meetings/upcoming")
        var request = URLRequest(url: url)
        applyCommonHeaders(&request, isJSON: false)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(MeetingsResponse.self, from: data)
    }

    func createMeeting(
        kind: String,
        targetId: String,
        title: String,
        scheduledAt: String,
        location: String,
        details: String
    ) async throws -> Meeting {
        let url = baseURL.appendingPathComponent("/v1/meetings")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        applyCommonHeaders(&request)
        request.httpBody = try JSONEncoder().encode(
            CreateMeetingRequest(
                kind: kind,
                targetId: targetId,
                title: title,
                scheduledAt: scheduledAt,
                location: location,
                details: details
            )
        )
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(MeetingResponse.self, from: data).meeting
    }

    func saveMeetingRecapNote(meetingId: String, note: String) async throws {
        let url = baseURL
            .appendingPathComponent("/v1/meetings")
            .appendingPathComponent(meetingId)
            .appendingPathComponent("recap-note")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        applyCommonHeaders(&request)
        request.httpBody = try JSONEncoder().encode(MeetingRecapNoteRequest(note: note))
        let (_, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw URLError(.badServerResponse)
        }
    }

    func joinMeeting(id: String) async throws -> LiveKitJoinToken {
        let url = baseURL
            .appendingPathComponent("/v1/meetings")
            .appendingPathComponent(id)
            .appendingPathComponent("join")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        applyCommonHeaders(&request)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            struct JoinErrorEnvelope: Decodable {
                let error: String?
                let message: String?
            }
            let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
            if let envelope = try? JSONDecoder().decode(JoinErrorEnvelope.self, from: data) {
                let message = [envelope.message, envelope.error]
                    .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .first { !$0.isEmpty }
                if let message {
                    throw NSError(
                        domain: "LikemindedAPI",
                        code: statusCode,
                        userInfo: [NSLocalizedDescriptionKey: message]
                    )
                }
            }
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(LiveKitJoinToken.self, from: data)
    }

    func fetchSoulmateStatus() async throws -> SoulmateStatus {
        let url = baseURL
            .appendingPathComponent("/v1/me/soulmate/status")
        var request = URLRequest(url: url)
        applyCommonHeaders(&request, isJSON: false)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(SoulmateStatus.self, from: data)
    }

    func setSoulmateEnabled(_ enabled: Bool) async throws {
        let url = baseURL.appendingPathComponent("/v1/me/soulmate/enable")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        applyCommonHeaders(&request)
        request.httpBody = try JSONEncoder().encode(SoulmateEnableRequest(enabled: enabled))
        let (_, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw URLError(.badServerResponse)
        }
    }

    func setSoulmatePreferences(_ preferences: SoulmatePreferences) async throws -> SoulmatePreferences {
        let url = baseURL.appendingPathComponent("/v1/me/soulmate/preferences")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        applyCommonHeaders(&request)
        request.httpBody = try JSONEncoder().encode(
            SoulmatePreferencesRequest(
                discovery: preferences.discovery,
                ageMin: preferences.ageMin,
                ageMax: preferences.ageMax,
                visibility: preferences.visibility
            )
        )
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw URLError(.badServerResponse)
        }
        struct Response: Decodable { let preferences: SoulmatePreferences }
        return try JSONDecoder().decode(Response.self, from: data).preferences
    }

    func submitSoulmateSelection(meetingId: String, selectedUserIds: [String]) async throws {
        let url = baseURL.appendingPathComponent("/v1/me/soulmate/select")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        applyCommonHeaders(&request)
        request.httpBody = try JSONEncoder().encode(SoulmateSelectionRequest(meetingId: meetingId, selectedUserIds: selectedUserIds))
        let (_, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw URLError(.badServerResponse)
        }
    }

    func fetchSoulmateMatches() async throws -> [SoulmateMatch] {
        let url = baseURL.appendingPathComponent("/v1/me/soulmate/matches")
        var request = URLRequest(url: url)
        applyCommonHeaders(&request, isJSON: false)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode([SoulmateMatch].self, from: data)
    }

    func fetchSoulmateMatchDetail(id: String) async throws -> SoulmateMatchDetail {
        let url = baseURL
            .appendingPathComponent("/v1/me/soulmate/matches")
            .appendingPathComponent(id)
        var request = URLRequest(url: url)
        applyCommonHeaders(&request, isJSON: false)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(SoulmateMatchDetail.self, from: data)
    }

    func fetchMessages(matchId: String) async throws -> [ChatMessage] {
        let url = baseURL
            .appendingPathComponent("/v1/me/soulmate/matches")
            .appendingPathComponent(matchId)
            .appendingPathComponent("messages")
        var request = URLRequest(url: url)
        applyCommonHeaders(&request, isJSON: false)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(ChatMessagesResponse.self, from: data).messages
    }

    func sendMessage(matchId: String, text: String) async throws -> ChatMessage {
        let url = baseURL
            .appendingPathComponent("/v1/me/soulmate/matches")
            .appendingPathComponent(matchId)
            .appendingPathComponent("messages")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        applyCommonHeaders(&request)
        request.httpBody = try JSONEncoder().encode(ChatMessageRequest(text: text))
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(SentChatMessageResponse.self, from: data).message
    }

    private func updateCommunityMembership(id: String, action: String) async throws {
        let url = baseURL
            .appendingPathComponent("/v1/communities")
            .appendingPathComponent(id)
            .appendingPathComponent(action)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        applyCommonHeaders(&request)
        let (_, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw URLError(.badServerResponse)
        }
    }

    func submitFeedback(profileId: String?, placementId: String?, rating: Int, message: String, appVersion: String) async throws {
        let url = baseURL.appendingPathComponent("/v1/feedback")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        applyCommonHeaders(&request)
        request.httpBody = try JSONEncoder().encode(
            FeedbackRequest(profileId: profileId, placementId: placementId, rating: rating, message: message, appVersion: appVersion)
        )
        let (_, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw URLError(.badServerResponse)
        }
    }

    func deleteAccount(appleAuthorization: AppleAccountDeletionProof? = nil) async throws {
        let url = baseURL.appendingPathComponent("/v1/me/account")
        var request = URLRequest(url: url)
        request.httpMethod = "DELETE"
        applyCommonHeaders(&request, isJSON: appleAuthorization != nil)
        if let appleAuthorization {
            request.httpBody = try JSONEncoder().encode(AccountDeletionRequest(appleAuthorization: appleAuthorization))
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw AuthHTTPError(statusCode: (response as? HTTPURLResponse)?.statusCode ?? 0)
        }
    }

    func fetchNotifications() async throws -> NotificationsResponse {
        let url = baseURL.appendingPathComponent("/v1/me/notifications")
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        applyCommonHeaders(&request)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(NotificationsResponse.self, from: data)
    }

    func fetchCommunityMembers(id: String) async throws -> [CommunityMember] {
        let url = baseURL.appendingPathComponent("/v1/communities/\(id)/members")
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        applyCommonHeaders(&request)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse, 200..<300 ~= httpResponse.statusCode else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(CommunityMembersResponse.self, from: data).members
    }
}
