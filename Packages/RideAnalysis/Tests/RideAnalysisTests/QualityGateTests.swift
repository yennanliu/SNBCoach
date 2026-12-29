import RideAnalysis
import RideFixtures
import XCTest

final class QualityGateTests: XCTestCase {
    private func refusal(_ track: PoseTrack) -> Refusal? {
        do {
            _ = try RideAnalyzer.analyze(track, sport: .snowboard)
            return nil
        } catch { return error as? Refusal }
    }

    func testAClearRideIsAccepted() {
        XCTAssertNil(refusal(SyntheticRide.goodRide.track))
    }

    func testSmallRider() {
        var ride = SyntheticRide.goodRide
        ride.pixelsPerMetre = 80
        XCTAssertEqual(refusal(ride.track), .riderTooSmall)
        ride.pixelsPerMetre = 130
        XCTAssertNil(refusal(ride.track))
    }

    func testHiddenLegs() {
        func hideKnees(for share: Double) -> PoseTrack {
            var track = SyntheticRide.goodRide.track
            for index in 0..<Int(Double(track.frames.count) * share) {
                track.frames[index].joints[.leftKnee]?.confidence = 0.1
                track.frames[index].joints[.rightKnee]?.confidence = 0.1
            }
            return track
        }
        XCTAssertEqual(refusal(hideKnees(for: 0.4)), .bodyNotVisible)
        XCTAssertNil(refusal(hideKnees(for: 0.2)))
    }

    func testLostRider() {
        func lose(_ share: Double) -> PoseTrack {
            var track = SyntheticRide.goodRide.track
            for index in 0..<Int(Double(track.frames.count) * share) { track.frames[index].joints = [:] }
            return track
        }
        XCTAssertEqual(refusal(lose(0.3)), .riderLost)
        XCTAssertEqual(refusal(lose(1)), .riderLost)
        XCTAssertNil(refusal(lose(0.1)))
    }

    func testShortClip() {
        var ride = SyntheticRide.goodRide
        ride.seconds = 4
        XCTAssertEqual(refusal(ride.track), .tooShort)
        ride.seconds = 5
        XCTAssertNil(refusal(ride.track))
    }

    func testAnEmptyVideoIsRefused() {
        XCTAssertEqual(refusal(PoseTrack(width: 100, height: 100, frames: [])), .riderLost)
    }
}
