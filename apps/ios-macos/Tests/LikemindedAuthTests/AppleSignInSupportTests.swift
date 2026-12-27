import AuthenticationServices
import XCTest

final class AppleSignInSupportTests: XCTestCase {
    func testSHA256HexMatchesServerNonceDigest() {
        XCTAssertEqual(
            AppleSignInSupport.sha256("test-nonce-123"),
            "7a9c2b4a6171f03ed9f403889969421080fe4cc08f1b774eed9ee58e6a5b572b"
        )
    }

    func testRandomNonceUsesFullCharsetIncludingW() {
        let nonce = AppleSignInSupport.randomNonce(length: 64)
        XCTAssertEqual(nonce.count, 64)
        let allowed = CharacterSet(charactersIn: "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-._")
        XCTAssertTrue(nonce.unicodeScalars.allSatisfy { allowed.contains($0) })
        XCTAssertTrue(AppleSignInSupport.nonceCharset.contains("W"))
        XCTAssertEqual(AppleSignInSupport.nonceCharset.count, 65)
    }

    func testUTF8ExtractionForIdentityTokenAndAuthorizationCode() {
        let token = "header.payload.signature"
        let code = "c1234567890.apple.auth.code"
        XCTAssertEqual(AppleSignInSupport.utf8String(from: Data(token.utf8)), token)
        XCTAssertEqual(AppleSignInSupport.utf8String(from: Data(code.utf8)), code)
        XCTAssertNil(AppleSignInSupport.utf8String(from: nil))
        XCTAssertNil(AppleSignInSupport.utf8String(from: Data([0xFF, 0xFE, 0xFD])))
    }

    func testCancellationClearsBanner() {
        let appleCancel = ASAuthorizationError(.canceled)
        XCTAssertTrue(AuthErrorMessage.isUserCancellation(appleCancel))
        XCTAssertNil(AuthErrorMessage.bannerMessage(for: appleCancel))
        XCTAssertNil(AppleSignInSupport.bannerMessage(for: URLError(.cancelled)))
        XCTAssertEqual(AuthErrorMessage.userFacing(appleCancel), "Sign in was canceled.")
    }

    func testAPIErrorMessagesSurfaceCleanly() {
        let json = Data(#"{"error":"apple_auth_failed","message":"Apple identity token audience mismatch."}"#.utf8)
        let error = AuthHTTPError.from(statusCode: 401, data: json)
        XCTAssertEqual(error.message, "Apple identity token audience mismatch.")
        XCTAssertEqual(
            AuthErrorMessage.bannerMessage(for: error),
            "Apple identity token audience mismatch."
        )

        let nonceJSON = Data(#"{"error":"apple_auth_failed","message":"apple_nonce_mismatch"}"#.utf8)
        XCTAssertEqual(
            AuthErrorMessage.bannerMessage(for: AuthHTTPError.from(statusCode: 401, data: nonceJSON)),
            "This Apple sign-in expired. Please try again."
        )

        XCTAssertEqual(
            AuthErrorMessage.bannerMessage(for: AuthHTTPError(statusCode: 503)),
            "The sign-in service is having trouble. Please try again."
        )
    }

    func testAppleSignInErrorDescriptionsStaySpecific() {
        XCTAssertEqual(
            AuthErrorMessage.bannerMessage(for: AppleSignInError.missingIdentityToken),
            "Apple did not return an identity token."
        )
    }
}
