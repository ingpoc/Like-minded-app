import AuthenticationServices
import CryptoKit
import Foundation
import OSLog
#if os(macOS)
import AppKit
#else
import UIKit
#endif

struct AppleSignInCredentialPayload {
    let identityToken: String
    let authorizationCode: String?
    let fullName: String?
    let userIdentifier: String
    let rawNonce: String
}

@MainActor
final class AuthorizationRequestCoordinator<Value> {
    private struct Request {
        let id: UUID
        let nonce: String
        let controller: AnyObject
        let continuation: CheckedContinuation<Result<(value: Value, nonce: String), Error>, Never>
        let cancelController: () -> Void
        var timeout: Task<Void, Never>?
    }

    private var active: Request?

    func begin(
        controller: AnyObject,
        nonce: String,
        timeoutNanoseconds: UInt64 = 20_000_000_000,
        cancelController: @escaping () -> Void,
        perform: () -> Void
    ) async -> Result<(value: Value, nonce: String), Error> {
        invalidateActive()
        let id = UUID()
        return await withCheckedContinuation { continuation in
            active = Request(id: id, nonce: nonce, controller: controller, continuation: continuation, cancelController: cancelController)
            active?.timeout = Task { [weak self] in
                try? await Task.sleep(nanoseconds: timeoutNanoseconds)
                guard !Task.isCancelled else { return }
                self?.finishTimedOut(id: id, controller: controller)
            }
            perform()
        }
    }

    func nonce(for controller: AnyObject) -> String? {
        guard let active, active.controller === controller else { return nil }
        return active.nonce
    }

    func complete(controller: AnyObject, with result: Result<Value, Error>) {
        guard let active, active.controller === controller else { return }
        finish(id: active.id, controller: controller, with: result.map { (value: $0, nonce: active.nonce) })
    }

    private func invalidateActive() {
        guard let request = active else { return }
        active = nil
        request.timeout?.cancel()
        request.cancelController()
        request.continuation.resume(returning: .failure(URLError(.cancelled)))
    }

    private func finishTimedOut(id: UUID, controller: AnyObject) {
        guard let request = active, request.id == id, request.controller === controller else { return }
        request.cancelController()
        finish(id: id, controller: controller, with: .failure(URLError(.timedOut)))
    }

    private func finish(id: UUID, controller: AnyObject, with result: Result<(value: Value, nonce: String), Error>) {
        guard let request = active, request.id == id, request.controller === controller else { return }
        active = nil
        request.timeout?.cancel()
        request.continuation.resume(returning: result)
    }
}

enum AppleCredentialStateResult: Equatable {
    case authorized
    case revoked
    case notFound
    case transferred
    case unavailable
}

struct AuthHTTPError: Error, LocalizedError {
    let statusCode: Int
    let message: String?

    init(statusCode: Int, message: String? = nil) {
        self.statusCode = statusCode
        self.message = message
    }

    var errorDescription: String? {
        AuthErrorMessage.cleanAPIMessage(message)
    }

    static func from(statusCode: Int, data: Data) -> AuthHTTPError {
        AuthHTTPError(statusCode: statusCode, message: AuthErrorMessage.apiMessage(from: data))
    }
}

enum AuthErrorMessage {
    static func isUserCancellation(_ error: Error) -> Bool {
        if let authError = error as? ASAuthorizationError, authError.code == .canceled {
            return true
        }
        let nsError = error as NSError
        if nsError.domain == ASAuthorizationError.errorDomain,
           nsError.code == ASAuthorizationError.canceled.rawValue {
            return true
        }
        if nsError.domain == "com.google.GIDSignIn", nsError.code == -5 {
            return true
        }
        if let urlError = error as? URLError, urlError.code == .cancelled {
            return true
        }
        return false
    }

    /// Banner text for auth failures. Cancellation returns `nil` so the UI stays quiet.
    static func bannerMessage(for error: Error) -> String? {
        if isUserCancellation(error) { return nil }
        return userFacing(error)
    }

    static func userFacing(_ error: Error) -> String {
        if isUserCancellation(error) {
            return "Sign in was canceled."
        }
        if let urlError = error as? URLError {
            if urlError.code == .timedOut { return "Sign-in is taking too long. Check your connection and try again." }
            if urlError.code == .notConnectedToInternet || urlError.code == .networkConnectionLost {
                return "You're offline. Connect to the internet and try again."
            }
        }
        if let appleError = error as? AppleSignInError, let description = appleError.errorDescription {
            return description
        }
        if let httpError = error as? AuthHTTPError {
            if let message = cleanAPIMessage(httpError.message) {
                return message
            }
            return httpFallback(statusCode: httpError.statusCode)
        }
        if let localized = error as? LocalizedError,
           let description = cleanAPIMessage(localized.errorDescription) {
            return description
        }
        let text = error.localizedDescription.lowercased()
        if text.contains("client_secret") || text.contains("invalid_request") || text.contains("invalid_client") {
            return "Google sign-in isn't available on this Mac yet. Use Sign in with Apple for now."
        }
        if error is DecodingError {
            return "We couldn't sign you in right now. Please try again."
        }
        return "We couldn't sign you in right now. Please try again."
    }

    static func apiMessage(from data: Data) -> String? {
        struct Envelope: Decodable {
            let message: String?
            let error: String?
        }
        guard let envelope = try? JSONDecoder().decode(Envelope.self, from: data) else { return nil }
        return cleanAPIMessage(envelope.message) ?? cleanAPIMessage(envelope.error)
    }

    static func cleanAPIMessage(_ raw: String?) -> String? {
        guard var text = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else {
            return nil
        }
        if text.count > 180 {
            text = String(text.prefix(180)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let lowered = text.lowercased()
        if lowered.contains("client_secret") || lowered.contains("private_key") || lowered.contains("session_secret") {
            return nil
        }
        switch lowered {
        case "apple_nonce_mismatch", "nonce_required", "apple_nonce_missing":
            return "This Apple sign-in expired. Please try again."
        case "apple_authorization_code_subject_mismatch", "apple_auth_failed":
            return "Apple couldn't verify this sign-in. Please try again."
        case "unauthorized":
            return "Sign in with Apple is required."
        default:
            break
        }
        if text.contains(" ") || text.contains(".") {
            return text
        }
        if text.contains("_") {
            return "We couldn't sign you in right now. Please try again."
        }
        return text
    }

    private static func httpFallback(statusCode: Int) -> String {
        if statusCode == 401 || statusCode == 403 {
            return "Apple couldn't verify this sign-in. Please try again."
        }
        if statusCode == 404 {
            return "Sign-in isn't available right now. Please try again."
        }
        if statusCode >= 500 {
            return "The sign-in service is having trouble. Please try again."
        }
        return "We couldn't sign you in right now. Please try again."
    }
}

enum AuthDiagnostics {
    private static let logger = Logger(subsystem: "com.gurusharan.likeminded", category: "auth")
    static func log(_ message: String) { logger.info("\(message, privacy: .public)") }
}

enum AppleSignInSupport {
    static let nonceCharset: [Character] = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-._")

    static func randomNonce(length: Int = 32) -> String {
        precondition(length > 0)
        let charset = nonceCharset
        var result = ""
        var remaining = length

        while remaining > 0 {
            var random: UInt8 = 0
            let status = SecRandomCopyBytes(kSecRandomDefault, 1, &random)
            if status != errSecSuccess {
                fatalError("Unable to generate nonce. SecRandomCopyBytes failed with OSStatus \(status)")
            }

            if random < charset.count {
                result.append(charset[Int(random)])
                remaining -= 1
            }
        }

        return result
    }

    static func sha256(_ input: String) -> String {
        let hashed = SHA256.hash(data: Data(input.utf8))
        return hashed.map { String(format: "%02x", $0) }.joined()
    }

    static func fullName(from credential: ASAuthorizationAppleIDCredential) -> String? {
        guard let components = credential.fullName else { return nil }
        let formatter = PersonNameComponentsFormatter()
        let formatted = formatter.string(from: components).trimmingCharacters(in: .whitespacesAndNewlines)
        return formatted.isEmpty ? nil : formatted
    }

    static func payload(from credential: ASAuthorizationAppleIDCredential, rawNonce: String) throws -> AppleSignInCredentialPayload {
        guard let identityToken = utf8String(from: credential.identityToken), !identityToken.isEmpty else {
            throw AppleSignInError.missingIdentityToken
        }

        let authorizationCode: String?
        if let authorizationCodeData = credential.authorizationCode {
            guard let decoded = utf8String(from: authorizationCodeData), !decoded.isEmpty else {
                throw AppleSignInError.invalidAuthorizationCode
            }
            authorizationCode = decoded
        } else {
            authorizationCode = nil
        }

        return AppleSignInCredentialPayload(
            identityToken: identityToken,
            authorizationCode: authorizationCode,
            fullName: fullName(from: credential),
            userIdentifier: credential.user,
            rawNonce: rawNonce
        )
    }

    static func utf8String(from data: Data?) -> String? {
        guard let data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func userFacingMessage(for error: Error) -> String {
        AuthErrorMessage.userFacing(error)
    }

    static func bannerMessage(for error: Error) -> String? {
        AuthErrorMessage.bannerMessage(for: error)
    }

    static func credentialState(for userIdentifier: String) async -> AppleCredentialStateResult {
        let provider = ASAuthorizationAppleIDProvider()
        do {
            let state = try await provider.credentialState(forUserID: userIdentifier)
            switch state {
            case .authorized:
                return .authorized
            case .revoked:
                return .revoked
            case .notFound:
                return .notFound
            case .transferred:
                return .transferred
            @unknown default:
                return .unavailable
            }
        } catch {
            return .unavailable
        }
    }
}

enum AppleSignInError: LocalizedError {
    case missingIdentityToken
    case invalidAuthorizationCode
    case unsupportedCredential
    case missingPresentationAnchor

    var errorDescription: String? {
        switch self {
        case .missingIdentityToken:
            return "Apple did not return an identity token."
        case .invalidAuthorizationCode:
            return "Apple did not return a usable authorization code."
        case .unsupportedCredential:
            return "Apple sign-in returned an unsupported credential."
        case .missingPresentationAnchor:
            return "Sign in with Apple couldn't open. Bring the app to the foreground and try again."
        }
    }
}

@MainActor
final class AppleSignInController: NSObject, ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
    private let requests = AuthorizationRequestCoordinator<AppleSignInCredentialPayload>()

    func signIn(requestedScopes: [ASAuthorization.Scope] = [.fullName, .email]) async -> Result<AppleSignInCredentialPayload, Error> {
        guard resolvedPresentationAnchor() != nil else {
            return .failure(AppleSignInError.missingPresentationAnchor)
        }

        let rawNonce = AppleSignInSupport.randomNonce()
        let request = ASAuthorizationAppleIDProvider().createRequest()
        request.requestedScopes = requestedScopes
        request.nonce = AppleSignInSupport.sha256(rawNonce)

        let controller = ASAuthorizationController(authorizationRequests: [request])
        controller.delegate = self
        controller.presentationContextProvider = self

        let result = await requests.begin(
            controller: controller,
            nonce: rawNonce,
            cancelController: { controller.cancel() },
            perform: { controller.performRequests() }
        )
        return result.map(\.value)
    }

    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        if let anchor = resolvedPresentationAnchor() {
            return anchor
        }
        // Protocol requires a window; signIn() already refuses to start without one.
        #if os(macOS)
        return NSApplication.shared.windows.first ?? NSWindow()
        #else
        return ASPresentationAnchor()
        #endif
    }

    private func resolvedPresentationAnchor() -> ASPresentationAnchor? {
        #if os(macOS)
        let windows = NSApplication.shared.windows
        return NSApplication.shared.keyWindow
            ?? NSApplication.shared.mainWindow
            ?? windows.first { $0.isKeyWindow }
            ?? windows.first { $0.isVisible }
            ?? windows.first
        #else
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let foreground = scenes.filter { $0.activationState == .foregroundActive }
        let orderedScenes = foreground.isEmpty ? scenes : foreground
        let windows = orderedScenes.flatMap(\.windows)
        return windows.first { $0.isKeyWindow } ?? windows.first
        #endif
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
        guard let nonce = requests.nonce(for: controller) else { return }
        guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential else {
            requests.complete(controller: controller, with: .failure(AppleSignInError.unsupportedCredential))
            return
        }

        do {
            let payload = try AppleSignInSupport.payload(from: credential, rawNonce: nonce)
            requests.complete(controller: controller, with: .success(payload))
        } catch {
            requests.complete(controller: controller, with: .failure(error))
        }
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        requests.complete(controller: controller, with: .failure(error))
    }
}
