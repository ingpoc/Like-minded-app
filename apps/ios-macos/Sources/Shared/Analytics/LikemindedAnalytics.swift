import Foundation
#if canImport(AmplitudeSwift)
import AmplitudeSwift
#endif
#if canImport(AuthenticationServices)
import AuthenticationServices
#endif

/// Shared Amplitude wrapper for iOS and macOS. Autocapture stays off.
/// No-ops when `AMPLITUDE_API_KEY` is unset, the user opted out, or a
/// validation / DEBUG bypass launch path is active.
final class LikemindedAnalytics {
    static let shared = LikemindedAnalytics()

    static let optOutDefaultsKey = "likeminded.analytics.optedOut"

    static let allowedEventProperties: Set<String> = [
        "app_platform",
        "app_version",
        "auth_method",
        "error_code",
        "voice_mode",
        "step",
        "tab",
        "rsvp_kind",
        "rsvp_available",
        "upcoming_meeting_count",
        "interests_count",
        "duration_seconds",
        "community_id"
    ]

    static let allowedUserProperties: Set<String> = [
        "auth_method",
        "app_platform",
        "has_completed_voice_profile",
        "has_rsvped",
        "communities_joined_count"
    ]

    static let allowedEvents: Set<String> = [
        "Welcome Viewed",
        "Sign In Started",
        "Sign In Completed",
        "Sign In Failed",
        "Profile Basics Completed",
        "Voice Profile Started",
        "Voice Profile Completed",
        "Voice Profile Failed",
        "Meet Viewed",
        "RSVP Submitted",
        "RSVP Failed",
        "Tab Viewed",
        "Community Joined",
        "Settings Viewed"
    ]

    private let apiKey: String
    private let serverZone: String
    private let defaults: UserDefaults
    private let platform: String
    private let appVersion: String
    private let enforceLaunchGuards: Bool
    private let sink: AnalyticsSink
    private let lock = NSLock()

    var isOptedOut: Bool {
        defaults.bool(forKey: Self.optOutDefaultsKey)
    }

    var isEnabled: Bool {
        !apiKey.isEmpty && !isOptedOut && !isLaunchGuarded
    }

    private var isLaunchGuarded: Bool {
        guard enforceLaunchGuards else { return false }
        return Self.isValidationOrDebugBypassLaunch()
    }

    convenience init() {
        self.init(
            apiKey: Self.bundleString("AMPLITUDE_API_KEY"),
            serverZone: Self.bundleString("AMPLITUDE_SERVER_ZONE"),
            defaults: .standard,
            platform: Self.currentPlatform,
            appVersion: Self.currentAppVersion,
            enforceLaunchGuards: true,
            sink: nil
        )
    }

    init(
        apiKey: String,
        serverZone: String = "US",
        defaults: UserDefaults = .standard,
        platform: String = LikemindedAnalytics.currentPlatform,
        appVersion: String = LikemindedAnalytics.currentAppVersion,
        enforceLaunchGuards: Bool = true,
        sink: AnalyticsSink? = nil
    ) {
        self.apiKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        self.serverZone = serverZone.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        self.defaults = defaults
        self.platform = platform
        self.appVersion = appVersion
        self.enforceLaunchGuards = enforceLaunchGuards
        if let sink {
            self.sink = sink
        } else if self.apiKey.isEmpty {
            self.sink = NoOpAnalyticsSink()
        } else {
            self.sink = Self.makeLiveSink(
                apiKey: self.apiKey,
                serverZone: self.serverZone,
                optOut: defaults.bool(forKey: Self.optOutDefaultsKey)
            )
        }
        self.sink.setOptOut(defaults.bool(forKey: Self.optOutDefaultsKey) || self.apiKey.isEmpty)
    }

    func start() {
        setUserProperty("app_platform", value: platform)
    }

    func setOptedOut(_ optedOut: Bool) {
        defaults.set(optedOut, forKey: Self.optOutDefaultsKey)
        sink.setOptOut(optedOut || apiKey.isEmpty)
    }

    /// Identify with the backend `AuthSession.userId` only. Never email or Apple user id.
    func setUserId(_ userId: String?) {
        guard isEnabled else { return }
        let trimmed = userId?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        sink.setUserId(trimmed.isEmpty ? nil : trimmed)
    }

    func identifyRestoredSession(userId: String?) {
        setUserId(userId)
        setUserProperty("app_platform", value: platform)
    }

    func resetIdentity() {
        guard !apiKey.isEmpty else { return }
        sink.reset()
    }

    func track(_ name: String, _ props: [String: Any] = [:]) {
        guard isEnabled else { return }
        guard Self.allowedEvents.contains(name) else { return }
        var merged = sanitizedEventProperties(props)
        merged["app_platform"] = platform
        merged["app_version"] = appVersion
        sink.track(name: name, properties: merged)
    }

    func setUserProperty(_ name: String, value: Any) {
        guard isEnabled else { return }
        guard Self.allowedUserProperties.contains(name) else { return }
        guard let sanitized = Self.sanitizedValue(value) else { return }
        sink.identify([name: sanitized])
    }

    func sanitizedEventProperties(_ props: [String: Any]) -> [String: Any] {
        var clean: [String: Any] = [:]
        for (key, value) in props {
            guard Self.allowedEventProperties.contains(key) else { continue }
            guard let sanitized = Self.sanitizedValue(value) else { continue }
            clean[key] = sanitized
        }
        return clean
    }

    static func normalizedAuthMethod(_ raw: String?) -> String {
        switch (raw ?? "").lowercased() {
        case "apple": return "apple"
        case "google": return "google"
        case "wallet", "metamask", "solflare": return "wallet"
        default: return "apple"
        }
    }

    static func errorCode(for error: Error) -> String {
        if let authError = error as? ASAuthorizationError, authError.code == .canceled {
            return "cancelled"
        }
        let nsError = error as NSError
        if nsError.domain == "com.google.GIDSignIn", nsError.code == -5 {
            return "cancelled"
        }
        if let urlError = error as? URLError {
            switch urlError.code {
            case .cancelled:
                return "cancelled"
            case .notConnectedToInternet, .networkConnectionLost, .cannotConnectToHost, .cannotFindHost, .timedOut, .dnsLookupFailed:
                return "network"
            case .userAuthenticationRequired:
                return "invalid_token"
            default:
                break
            }
        }
        if let status = httpStatus(from: error) {
            if status == 401 || status == 403 { return "invalid_token" }
            return "http_\(status)"
        }
        if error is DecodingError {
            return "invalid_token"
        }
        return "unknown"
    }

    static func isValidationOrDebugBypassLaunch(
        arguments: [String] = ProcessInfo.processInfo.arguments,
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> Bool {
        if environment["LIKEMINDED_DEV_AUTH_BYPASS"] == "1" { return true }
        if arguments.contains("--likeminded-dev-auth-bypass") { return true }
        if arguments.contains(where: { $0.hasPrefix("--likeminded-") }) { return true }
        if arguments.contains("--mac-screen") { return true }
        return false
    }

    static var currentPlatform: String {
        #if os(macOS)
        return "macos"
        #else
        return "ios"
        #endif
    }

    static var currentAppVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "0"
    }

    private static func bundleString(_ key: String) -> String {
        let raw = Bundle.main.object(forInfoDictionaryKey: key) as? String ?? ""
        if raw.hasPrefix("$(") { return "" }
        return raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func sanitizedValue(_ value: Any) -> Any? {
        switch value {
        case let string as String:
            return string
        case let bool as Bool:
            return bool
        case let int as Int:
            return int
        case let double as Double:
            return double
        case let number as NSNumber:
            return number
        default:
            return nil
        }
    }

    private static func httpStatus(from error: Error) -> Int? {
        let mirror = Mirror(reflecting: error)
        for child in mirror.children {
            if child.label == "statusCode", let status = child.value as? Int {
                return status
            }
            if child.label == "status", let status = child.value as? Int {
                return status
            }
        }
        if case let optional as Int? = Mirror(reflecting: error).descendant("statusCode") {
            return optional
        }
        return nil
    }

    private static func makeLiveSink(apiKey: String, serverZone: String, optOut: Bool) -> AnalyticsSink {
        #if canImport(AmplitudeSwift)
        return AmplitudeAnalyticsSink(apiKey: apiKey, serverZone: serverZone, optOut: optOut)
        #else
        return NoOpAnalyticsSink()
        #endif
    }
}

protocol AnalyticsSink: AnyObject {
    func track(name: String, properties: [String: Any])
    func setUserId(_ userId: String?)
    func identify(_ properties: [String: Any])
    func setOptOut(_ optOut: Bool)
    func reset()
}

final class NoOpAnalyticsSink: AnalyticsSink {
    func track(name: String, properties: [String: Any]) {}
    func setUserId(_ userId: String?) {}
    func identify(_ properties: [String: Any]) {}
    func setOptOut(_ optOut: Bool) {}
    func reset() {}
}

final class RecordingAnalyticsSink: AnalyticsSink {
    private(set) var events: [(name: String, properties: [String: Any])] = []
    private(set) var userId: String?
    private(set) var userProperties: [String: Any] = [:]
    private(set) var optedOut = false
    private(set) var resetCount = 0

    func track(name: String, properties: [String: Any]) {
        events.append((name, properties))
    }

    func setUserId(_ userId: String?) {
        self.userId = userId
    }

    func identify(_ properties: [String: Any]) {
        for (key, value) in properties {
            userProperties[key] = value
        }
    }

    func setOptOut(_ optOut: Bool) {
        optedOut = optOut
    }

    func reset() {
        resetCount += 1
        userId = nil
    }
}

#if canImport(AmplitudeSwift)
private final class AmplitudeAnalyticsSink: AnalyticsSink {
    private let amplitude: Amplitude

    init(apiKey: String, serverZone: String, optOut: Bool) {
        let zone: ServerZone = serverZone == "EU" ? .EU : .US
        amplitude = Amplitude(
            configuration: Configuration(
                apiKey: apiKey,
                optOut: optOut,
                serverZone: zone,
                autocapture: [],
                enableAutoCaptureRemoteConfig: false
            )
        )
    }

    func track(name: String, properties: [String: Any]) {
        amplitude.track(eventType: name, eventProperties: properties)
    }

    func setUserId(_ userId: String?) {
        amplitude.setUserId(userId: userId)
    }

    func identify(_ properties: [String: Any]) {
        amplitude.identify(userProperties: properties)
    }

    func setOptOut(_ optOut: Bool) {
        amplitude.optOut = optOut
    }

    func reset() {
        amplitude.reset()
    }
}
#endif
