import Foundation
import LiveKit

struct LiveKitMeetRemoteParticipant: Identifiable {
    let id: String
    let displayName: String
    let isMuted: Bool
    let isSpeaking: Bool
    let videoTrack: VideoTrack?
}

@MainActor
final class LiveKitMeetSession: NSObject, ObservableObject, RoomDelegate {
    let room = Room()

    @Published private(set) var isConnected = false
    @Published private(set) var isPrototypeFallback = false
    @Published var isMuted = false
    @Published private(set) var isCameraEnabled = false
    @Published private(set) var connectionState: ConnectionState = .disconnected
    @Published private(set) var remoteParticipants: [LiveKitMeetRemoteParticipant] = []
    @Published private(set) var localVideoTrack: VideoTrack?
    @Published private(set) var localIsSpeaking = false
    @Published var statusMessage = "Connecting"
    @Published var errorMessage: String?

    private var lastURL = ""
    private var lastToken = ""

    override init() {
        super.init()
        room.add(delegate: self)
    }

    deinit {
        room.remove(delegate: self)
    }

    func connect(url: String, token: String) async {
        lastURL = url
        lastToken = token
        statusMessage = "Connecting"
        isPrototypeFallback = false
        connectionState = .connecting
        guard !url.isEmpty, !token.isEmpty else {
            isConnected = false
            isPrototypeFallback = true
            isCameraEnabled = false
            localVideoTrack = nil
            remoteParticipants = []
            connectionState = .disconnected
            statusMessage = "Preview mode"
            return
        }
        errorMessage = nil
        prepareCallAudioEngine()

        do {
            try await room.connect(url: url, token: token)
            isConnected = true
            isPrototypeFallback = false
            connectionState = room.connectionState
            statusMessage = "Live"
            refreshPublishedState()
        } catch {
            isConnected = false
            isPrototypeFallback = true
            isCameraEnabled = false
            localVideoTrack = nil
            remoteParticipants = []
            connectionState = .disconnected
            errorMessage = error.localizedDescription
            statusMessage = "Preview mode"
            return
        }

        do {
            try await room.localParticipant.setMicrophone(enabled: !isMuted)
        } catch {
            isMuted = true
        }

        do {
            try await room.localParticipant.setCamera(enabled: true)
            isCameraEnabled = room.localParticipant.isCameraEnabled()
            localVideoTrack = isCameraEnabled ? room.localParticipant.firstCameraVideoTrack : nil
        } catch {
            isCameraEnabled = false
            localVideoTrack = nil
        }

        refreshPublishedState()
    }

    func retry() async {
        await connect(url: lastURL, token: lastToken)
    }

    func setMuted(_ muted: Bool) async {
        isMuted = muted
        guard isConnected, !isPrototypeFallback else { return }
        do {
            try await room.localParticipant.setMicrophone(enabled: !muted)
            isMuted = !room.localParticipant.isMicrophoneEnabled()
        } catch {
            isMuted = !room.localParticipant.isMicrophoneEnabled()
        }
    }

    func setCameraEnabled(_ enabled: Bool) async {
        guard isConnected, !isPrototypeFallback else {
            isCameraEnabled = false
            localVideoTrack = nil
            return
        }
        do {
            try await room.localParticipant.setCamera(enabled: enabled)
            isCameraEnabled = room.localParticipant.isCameraEnabled()
            localVideoTrack = isCameraEnabled ? room.localParticipant.firstCameraVideoTrack : nil
        } catch {
            isCameraEnabled = room.localParticipant.isCameraEnabled()
            localVideoTrack = isCameraEnabled ? room.localParticipant.firstCameraVideoTrack : nil
        }
        refreshPublishedState()
    }

    func disconnect() async {
        if isConnected || room.connectionState != .disconnected {
            await room.disconnect()
        }
        isConnected = false
        isCameraEnabled = false
        localVideoTrack = nil
        remoteParticipants = []
        connectionState = .disconnected
        if !isPrototypeFallback {
            statusMessage = "Disconnected"
        }
    }

    /// Simulator Core Audio deadlocks when LiveKit initializes RemoteIO against
    /// this VM's virtual BlackHole device (`associating with audio session (0x0)`,
    /// then `Initialize: RPC timeout. Apparently deadlocked`). Manual rendering
    /// keeps the room connected without touching the simulator audio device.
    /// Device builds keep LiveKit's normal microphone and playout path.
    private func prepareCallAudioEngine() {
        #if os(iOS) && targetEnvironment(simulator)
        AudioManager.shared.audioSession.isAutomaticConfigurationEnabled = false
        do {
            try AudioManager.shared.setManualRenderingMode(true)
        } catch {
            errorMessage = error.localizedDescription
        }
        #endif
    }

    private func refreshPublishedState() {
        connectionState = room.connectionState
        isConnected = room.connectionState == .connected || room.connectionState == .reconnecting
        isCameraEnabled = room.localParticipant.isCameraEnabled()
        localVideoTrack = isCameraEnabled ? room.localParticipant.firstCameraVideoTrack : nil
        localIsSpeaking = room.localParticipant.isSpeaking
        remoteParticipants = room.remoteParticipants.values
            .map { participant in
                let identity = participant.identity?.stringValue ?? "participant"
                let trimmedName = participant.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                let cameraOn = participant.isCameraEnabled()
                return LiveKitMeetRemoteParticipant(
                    id: identity,
                    displayName: trimmedName.isEmpty ? identity : trimmedName,
                    isMuted: !participant.isMicrophoneEnabled(),
                    isSpeaking: participant.isSpeaking,
                    videoTrack: cameraOn ? participant.firstCameraVideoTrack : nil
                )
            }
            .sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
    }

    nonisolated func room(_ room: Room, didUpdateConnectionState connectionState: ConnectionState, from oldConnectionState: ConnectionState) {
        Task { @MainActor in
            self.connectionState = connectionState
            switch connectionState {
            case .connecting:
                self.statusMessage = "Connecting"
            case .connected:
                self.isConnected = true
                self.isPrototypeFallback = false
                self.statusMessage = "Live"
            case .reconnecting:
                self.isConnected = true
                self.statusMessage = "Reconnecting"
            case .disconnecting:
                self.statusMessage = "Disconnecting"
            case .disconnected:
                self.isConnected = false
                if !self.isPrototypeFallback {
                    self.statusMessage = "Disconnected"
                }
            @unknown default:
                break
            }
            self.refreshPublishedState()
        }
    }

    nonisolated func roomDidConnect(_ room: Room) {
        Task { @MainActor in
            self.isConnected = true
            self.isPrototypeFallback = false
            self.statusMessage = "Live"
            self.refreshPublishedState()
        }
    }

    nonisolated func room(_ room: Room, didFailToConnectWithError error: LiveKitError?) {
        Task { @MainActor in
            self.isConnected = false
            self.isPrototypeFallback = true
            self.connectionState = .disconnected
            if let error {
                self.errorMessage = error.localizedDescription
            }
            self.statusMessage = "Preview mode"
        }
    }

    nonisolated func room(_ room: Room, didDisconnectWithError error: LiveKitError?) {
        Task { @MainActor in
            self.isConnected = false
            self.isCameraEnabled = false
            self.localVideoTrack = nil
            self.remoteParticipants = []
            self.connectionState = .disconnected
            if let error {
                self.errorMessage = error.localizedDescription
            }
            if !self.isPrototypeFallback {
                self.statusMessage = "Disconnected"
            }
        }
    }

    nonisolated func room(_ room: Room, participantDidConnect participant: RemoteParticipant) {
        Task { @MainActor in self.refreshPublishedState() }
    }

    nonisolated func room(_ room: Room, participantDidDisconnect participant: RemoteParticipant) {
        Task { @MainActor in self.refreshPublishedState() }
    }

    nonisolated func room(_ room: Room, participant: Participant, didUpdateName name: String) {
        Task { @MainActor in self.refreshPublishedState() }
    }

    nonisolated func room(_ room: Room, participant: RemoteParticipant, didSubscribeTrack publication: RemoteTrackPublication) {
        Task { @MainActor in self.refreshPublishedState() }
    }

    nonisolated func room(_ room: Room, participant: RemoteParticipant, didUnsubscribeTrack publication: RemoteTrackPublication) {
        Task { @MainActor in self.refreshPublishedState() }
    }

    nonisolated func room(_ room: Room, participant: LocalParticipant, didPublishTrack publication: LocalTrackPublication) {
        Task { @MainActor in self.refreshPublishedState() }
    }

    nonisolated func room(_ room: Room, participant: LocalParticipant, didUnpublishTrack publication: LocalTrackPublication) {
        Task { @MainActor in self.refreshPublishedState() }
    }

    nonisolated func room(_ room: Room, participant: RemoteParticipant, didPublishTrack publication: RemoteTrackPublication) {
        Task { @MainActor in self.refreshPublishedState() }
    }

    nonisolated func room(_ room: Room, participant: RemoteParticipant, didUnpublishTrack publication: RemoteTrackPublication) {
        Task { @MainActor in self.refreshPublishedState() }
    }

    nonisolated func room(_ room: Room, participant: Participant, trackPublication: TrackPublication, didUpdateIsMuted isMuted: Bool) {
        Task { @MainActor in self.refreshPublishedState() }
    }
}
