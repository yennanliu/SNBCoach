import RideAnalysis
import RideFixtures
import XCTest

final class TrackingTests: XCTestCase {
    private func person(x: Double, scale: Double = 200) -> DetectedPose {
        var ride = SyntheticRide { _ in Posture() }
        ride.centerX = x
        ride.pixelsPerMetre = scale
        return DetectedPose(joints: ride.joints(at: 0))!
    }

    private func frames(_ people: (TimeInterval) -> [DetectedPose]) -> [(time: TimeInterval, people: [DetectedPose])] {
        (0..<100).map { (Double($0) / 20, people(Double($0) / 20)) }
    }

    private func centers(_ frames: [PoseFrame]) -> [Double?] {
        frames.map { DetectedPose(joints: $0.joints)?.box.center.x }
    }

    func testFollowsTheChosenRiderPastSomeoneElse() {
        let input = frames { [self.person(x: 900 - $0 * 40), self.person(x: 200 + $0 * 40)] }
        let followed = centers(RiderTracker.track(input, rider: person(x: 200).box, at: 0))
        XCTAssertEqual(followed.compactMap { $0 }.count, 100)
        XCTAssertEqual(followed.last!!, person(x: 200 + 4.95 * 40).box.center.x, accuracy: 1)
    }

    func testLeavesAGapInsteadOfJumpingWhenTheRiderDisappears() {
        let input = frames { $0 < 2 ? [self.person(x: 300), self.person(x: 900)] : [self.person(x: 900)] }
        let followed = centers(RiderTracker.track(input, rider: person(x: 300).box, at: 0))
        XCTAssertTrue(followed[..<40].allSatisfy { $0 != nil })
        XCTAssertTrue(followed[40...].allSatisfy { $0 == nil })
    }

    func testDoesNotAcceptSomeoneNearbyAfterALongGap() {
        let input = frames { $0 < 1 ? [self.person(x: 300)] : $0 < 3 ? [] : [self.person(x: 500)] }
        let followed = centers(RiderTracker.track(input, rider: person(x: 300).box, at: 0))
        XCTAssertTrue(followed[60...].allSatisfy { $0 == nil })
    }

    func testLeavesAGapWhileTwoRidersCannotBeToldApart() {
        let input = frames { time in
            (2..<2.5).contains(time) ? [self.person(x: 290), self.person(x: 330)] : [self.person(x: 310)]
        }
        let followed = centers(RiderTracker.track(input, rider: person(x: 310).box, at: 0))
        XCTAssertTrue(followed[40..<50].allSatisfy { $0 == nil })
        XCTAssertNotNil(followed[60])
    }

    func testFindsTheRiderAgainAfterAShortGap() {
        let input = frames { (2..<2.3).contains($0) ? [] : [self.person(x: 200 + $0 * 60)] }
        let followed = centers(RiderTracker.track(input, rider: person(x: 200).box, at: 0))
        XCTAssertNil(followed[42])
        XCTAssertNotNil(followed[50])
    }

    func testFollowsInBothDirectionsFromTheMark() {
        let input = frames { [self.person(x: 200 + $0 * 60)] }
        let followed = centers(RiderTracker.track(input, rider: person(x: 350).box, at: 2.5))
        XCTAssertEqual(followed.compactMap { $0 }.count, 100)
    }

    func testPlaybackJointsAreBlendedBetweenFramesButNotAcrossGaps() {
        var ride = SyntheticRide { Posture(lean: $0 * 10) }
        ride.seconds = 5
        var track = ride.track
        let before = track.frames[10].joints[.nose]!.position.x, after = track.frames[11].joints[.nose]!.position.x
        XCTAssertEqual(track.joints(at: 0.525)[.nose]!.position.x, (before + after) / 2, accuracy: 0.001)
        for index in 20..<40 { track.frames[index].joints = [:] }
        XCTAssertTrue(track.joints(at: 1.5).isEmpty)
        XCTAssertTrue(track.joints(at: 9).isEmpty)
    }
}
