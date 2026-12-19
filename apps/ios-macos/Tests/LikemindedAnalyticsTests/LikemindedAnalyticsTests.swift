import XCTest

final class LikemindedAnalyticsTests: XCTestCase {
    func testDropsPropertiesOutsideAllowList() {
        let sink = RecordingAnalyticsSink()
        let defaults = UserDefaults(suiteName: "likeminded.analytics.tests.allowlist")!
        defaults.removePersistentDomain(forName: "likeminded.analytics.tests.allowlist")
        let analytics = LikemindedAnalytics(
            apiKey: "unit-test-placeholder",
            defaults: defaults,
            platform: "ios",
            appVersion: "0.1.0",
            enforceLaunchGuards: false,
            sink: sink
        )

        analytics.track(
            "Sign In Started",
            [
                "auth_method": "apple",
                "email": "person@example.com",
                "full_name": "Pat Example",
                "city": "Pune",
                "transcript": "private voice text",
                "error": "raw localizedDescription"
            ]
        )

        XCTAssertEqual(sink.events.count, 1)
        let properties = sink.events[0].properties
        XCTAssertEqual(properties["auth_method"] as? String, "apple")
        XCTAssertEqual(properties["app_platform"] as? String, "ios")
        XCTAssertEqual(properties["app_version"] as? String, "0.1.0")
        XCTAssertNil(properties["email"])
        XCTAssertNil(properties["full_name"])
        XCTAssertNil(properties["city"])
        XCTAssertNil(properties["transcript"])
        XCTAssertNil(properties["error"])
        XCTAssertEqual(Set(properties.keys), ["auth_method", "app_platform", "app_version"])
    }

    func testNoOpsWhenAPIKeyUnset() {
        let sink = RecordingAnalyticsSink()
        let defaults = UserDefaults(suiteName: "likeminded.analytics.tests.nokey")!
        defaults.removePersistentDomain(forName: "likeminded.analytics.tests.nokey")
        let analytics = LikemindedAnalytics(
            apiKey: "",
            defaults: defaults,
            platform: "macos",
            appVersion: "0.1.0",
            enforceLaunchGuards: false,
            sink: sink
        )

        XCTAssertFalse(analytics.isEnabled)
        analytics.track("Welcome Viewed")
        analytics.setUserId("user-opaque-1")
        analytics.setUserProperty("has_rsvped", value: true)

        XCTAssertTrue(sink.events.isEmpty)
        XCTAssertNil(sink.userId)
        XCTAssertTrue(sink.userProperties.isEmpty)
    }
}
