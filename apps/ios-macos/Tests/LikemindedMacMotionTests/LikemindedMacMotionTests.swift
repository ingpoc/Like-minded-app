import XCTest

final class LikemindedMacMotionTests: XCTestCase {
    func testMacMotionTokensStayOnSpec() {
        XCTAssertEqual(LMMotion.snappyResponse, 0.26, accuracy: 0.0001)
        XCTAssertEqual(LMMotion.reduceMotionDuration, 0.18, accuracy: 0.0001)
        XCTAssertEqual(LMVoiceMotion.ringScaleMax, 1.08, accuracy: 0.0001)
    }
}
