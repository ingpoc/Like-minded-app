import XCTest

final class LikemindedMacMotionTests: XCTestCase {
    func testMacHorizonUsesWiderBandThanIOS() {
        let viewport: CGFloat = 900
        let mac = LMHorizonMetrics.height(viewport: viewport, isMac: true)
        let ios = LMHorizonMetrics.height(viewport: viewport, isMac: false)
        XCTAssertGreaterThan(mac, ios)
        XCTAssertGreaterThanOrEqual(mac, viewport * LMHorizonMetrics.macMinFraction)
        XCTAssertLessThanOrEqual(mac, viewport * LMHorizonMetrics.macMaxFraction)
    }

    func testMacMotionTokensStayOnSpec() {
        XCTAssertEqual(LMMotion.snappyResponse, 0.26, accuracy: 0.0001)
        XCTAssertEqual(LMMotion.reduceMotionDuration, 0.18, accuracy: 0.0001)
        XCTAssertEqual(LMVoiceMotion.ringScaleMax, 1.08, accuracy: 0.0001)
    }
}
