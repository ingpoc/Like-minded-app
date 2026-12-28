import XCTest

final class LikemindedMotionTests: XCTestCase {
    func testSpringTokensMatchSpec() {
        XCTAssertEqual(LMMotion.snappyResponse, 0.26, accuracy: 0.0001)
        XCTAssertEqual(LMMotion.snappyDamping, 0.86, accuracy: 0.0001)
        XCTAssertEqual(LMMotion.smoothResponse, 0.38, accuracy: 0.0001)
        XCTAssertEqual(LMMotion.smoothDamping, 0.84, accuracy: 0.0001)
        XCTAssertEqual(LMMotion.ceremonialResponse, 0.55, accuracy: 0.0001)
        XCTAssertEqual(LMMotion.ceremonialDamping, 0.88, accuracy: 0.0001)
    }

    func testReverseOldSpringTokensAreGone() {
        XCTAssertNotEqual(LMMotion.snappyResponse, 0.30)
        XCTAssertNotEqual(LMMotion.snappyDamping, 0.85)
        XCTAssertNotEqual(LMMotion.smoothDamping, 0.82)
        XCTAssertNotEqual(LMMotion.ceremonialResponse, 0.50)
        XCTAssertNotEqual(LMMotion.ceremonialDamping, 0.70)
    }

    func testReduceMotionUsesEighteenHundredthsCrossfade() {
        XCTAssertEqual(LMMotion.reduceMotionDuration, 0.18, accuracy: 0.0001)
        XCTAssertEqual(LMMotion.chatInsertDuration, 0.18, accuracy: 0.0001)
        XCTAssertEqual(LMMotion.horizonFadeDuration, 0.45, accuracy: 0.0001)
        XCTAssertEqual(LMMotion.horizonSettleOffset, 10, accuracy: 0.0001)
        XCTAssertEqual(LMMotion.macDetailCrossfadeDuration, 0.15, accuracy: 0.0001)
        XCTAssertEqual(LMMotion.soulmateActionsDelay, 0.12, accuracy: 0.0001)
    }

    func testHorizonHeightCaps() {
        XCTAssertEqual(LMHorizonMetrics.iosMinFraction, 0.16, accuracy: 0.0001)
        XCTAssertEqual(LMHorizonMetrics.iosMaxFraction, 0.22, accuracy: 0.0001)
        XCTAssertEqual(LMHorizonMetrics.macMinFraction, 0.24, accuracy: 0.0001)
        XCTAssertEqual(LMHorizonMetrics.macMaxFraction, 0.30, accuracy: 0.0001)
        XCTAssertEqual(LMHorizonMetrics.fadeStop, 0.40, accuracy: 0.0001)

        let iosHeight = LMHorizonMetrics.height(viewport: 800, isMac: false)
        XCTAssertGreaterThanOrEqual(iosHeight, 800 * 0.16)
        XCTAssertLessThanOrEqual(iosHeight, 800 * 0.22)

        let macHeight = LMHorizonMetrics.height(viewport: 800, isMac: true)
        XCTAssertGreaterThanOrEqual(macHeight, 800 * 0.24)
        XCTAssertLessThanOrEqual(macHeight, 800 * 0.30)
    }

    func testReverseHorizonDoesNotExceedCaps() {
        XCTAssertLessThan(LMHorizonMetrics.iosPreferredFraction, 0.23)
        XCTAssertGreaterThan(LMHorizonMetrics.macPreferredFraction, 0.23)
        XCTAssertNotEqual(LMHorizonMetrics.iosPreferredFraction, LMHorizonMetrics.macPreferredFraction)
    }

    func testVoiceRingScaleFollowsRMSAndReduceMotion() {
        XCTAssertEqual(LMVoiceMotion.ringScale(level: 0, reduceMotion: false), 1.0, accuracy: 0.0001)
        XCTAssertEqual(LMVoiceMotion.ringScale(level: 1, reduceMotion: false), 1.08, accuracy: 0.0001)
        XCTAssertEqual(LMVoiceMotion.ringScale(level: 0.5, reduceMotion: false), 1.04, accuracy: 0.0001)
        XCTAssertEqual(LMVoiceMotion.ringScale(level: 1, reduceMotion: true), 1.0, accuracy: 0.0001)
        XCTAssertEqual(LMVoiceMotion.ringScale(level: 2, reduceMotion: false), 1.08, accuracy: 0.0001)
    }
}
