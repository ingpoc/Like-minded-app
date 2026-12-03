import Foundation
#if os(macOS)
import AppKit
#endif
#if canImport(GoogleSignIn)
import GoogleSignIn
#endif
#if os(iOS)
import UIKit
#endif

enum GoogleSignInSupport {
    static var isConfigured: Bool {
        clientID != nil
    }

    static var clientID: String? {
        #if os(macOS)
        if let env = ProcessInfo.processInfo.environment["GOOGLE_CLIENT_ID_MAC"], !env.isEmpty {
            return env
        }
        #endif
        if let env = ProcessInfo.processInfo.environment["GOOGLE_CLIENT_ID_IOS"], !env.isEmpty {
            return env
        }
        if let configured = Bundle.main.object(forInfoDictionaryKey: "GIDClientID") as? String, !configured.isEmpty {
            return configured
        }
        return nil
    }

    @MainActor
    static func configureIfNeeded() {
        #if canImport(GoogleSignIn)
        guard let clientID else { return }
        GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)
        #endif
    }

    @MainActor
    static func signIn() async throws -> String {
        #if canImport(GoogleSignIn)
        configureIfNeeded()
        guard GIDSignIn.sharedInstance.configuration != nil else {
            throw GoogleSignInError.notConfigured
        }

        let result: GIDSignInResult
        #if os(macOS)
        // The iOS-type client uses PKCE. Do not attach a client secret (AUTH-02).
        NSApplication.shared.activate(ignoringOtherApps: true)
        let visible = NSApplication.shared.windows.filter { $0.isVisible && !$0.isSheet }
        guard let presentingWindow = NSApplication.shared.keyWindow ?? NSApplication.shared.mainWindow ?? visible.first else {
            throw GoogleSignInError.noPresentationAnchor
        }
        presentingWindow.makeKeyAndOrderFront(nil)
        await Task.yield()
        result = try await googleSignInResult(presenting: presentingWindow)
        #else
        guard let rootViewController = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)?
            .rootViewController else {
            throw GoogleSignInError.noPresentationAnchor
        }
        result = try await GIDSignIn.sharedInstance.signIn(withPresenting: rootViewController)
        #endif

        guard let idToken = result.user.idToken?.tokenString else {
            AuthDiagnostics.log("Google SDK result missing ID token")
            throw GoogleSignInError.missingIDToken
        }
        return idToken
        #else
        throw GoogleSignInError.notConfigured
        #endif
    }
}

#if os(macOS)
/// The sign-in call can sit forever without a sheet. A main-queue timer
/// ends that wait so the button can show an error (AUTH-05). A task-group
/// sleep does not, because it stays queued behind the sign-in actor.
@MainActor
private func googleSignInResult(presenting window: NSWindow) async throws -> GIDSignInResult {
    try await withCheckedThrowingContinuation { continuation in
        let gate = GoogleSignInGate()
        DispatchQueue.main.asyncAfter(deadline: .now() + 20) {
            gate.finish {
                continuation.resume(throwing: GoogleSignInError.timedOut)
            }
        }
        Task { @MainActor in
            do {
                let value = try await GIDSignIn.sharedInstance.signIn(withPresenting: window)
                gate.finish { continuation.resume(returning: value) }
            } catch {
                gate.finish { continuation.resume(throwing: error) }
            }
        }
    }
}

private final class GoogleSignInGate: @unchecked Sendable {
    private let lock = NSLock()
    private var done = false

    func finish(_ body: () -> Void) {
        lock.lock()
        defer { lock.unlock() }
        guard !done else { return }
        done = true
        body()
    }
}
#endif

enum GoogleSignInError: LocalizedError {
    case notConfigured
    case missingIDToken
    case noPresentationAnchor
    case timedOut

    var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "Google sign-in is not configured for this build."
        case .missingIDToken:
            return "Google did not return an identity token."
        case .noPresentationAnchor:
            return "Google sign-in could not be presented."
        case .timedOut:
            return "Google sign-in didn't open. Try again, or use Sign in with Apple."
        }
    }
}
