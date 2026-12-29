import RideAnalysis
import RideFixtures
import RideVideo
import XCTest

@testable import SNBCoach

final class RideSetupTests: FolderTestCase {
    private struct LookingFailed: Error {}

    private static func rider(at x: Double, pixelsPerMetre: Double = 200) -> SyntheticRide {
        var ride = SyntheticRide.goodRide
        ride.centerX = x
        ride.pixelsPerMetre = pixelsPerMetre
        return ride
    }

    private func setup(
        seconds: Double, people: @escaping @Sendable (TimeInterval) throws -> [Joints] = { [SyntheticRide.goodRide.joints(at: $0)] }
    ) async throws -> RideSetup {
        RideSetup(video: try await makeVideo(seconds: seconds), reader: RideReader(estimator: KnownPoses(people: people)))
    }

    private func look(_ setup: RideSetup) async throws {
        setup.findPeople()
        let end = Date.now + 10
        while setup.isLooking {
            guard Date.now < end else { return XCTFail("Still looking after 10 seconds") }
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    private func assertRange(_ setup: RideSetup, _ start: Double, _ end: Double, line: UInt = #line) {
        XCTAssertEqual(setup.range.lowerBound, start, accuracy: 0.001, line: line)
        XCTAssertEqual(setup.range.upperBound, end, accuracy: 0.001, line: line)
    }

    // MARK: Trimming

    func testARangeStartsWithAtMostTwentySeconds() async throws {
        assertRange(try await setup(seconds: 40), 0, 20)
        assertRange(try await setup(seconds: 8), 0, 8)
    }

    func testMovingTheStartKeepsFiveToTwentySeconds() async throws {
        let setup = try await setup(seconds: 40)
        setup.moveStart(to: 10)
        assertRange(setup, 10, 20)
        setup.moveStart(to: 18)
        assertRange(setup, 18, 23)
        setup.moveStart(to: 100)
        assertRange(setup, 35, 40)
        setup.moveStart(to: -5)
        assertRange(setup, 0, 20)
    }

    func testMovingTheEndKeepsFiveToTwentySeconds() async throws {
        let setup = try await setup(seconds: 40)
        setup.moveEnd(to: 30)
        assertRange(setup, 10, 30)
        setup.moveEnd(to: 12)
        assertRange(setup, 7, 12)
        setup.moveEnd(to: 100)
        assertRange(setup, 20, 40)
        setup.moveEnd(to: 0)
        assertRange(setup, 0, 5)
    }

    func testMovingTheRangeKeepsItsLength() async throws {
        let setup = try await setup(seconds: 40)
        setup.moveEnd(to: 8)
        setup.moveRange(to: 12)
        assertRange(setup, 12, 20)
        setup.moveRange(to: 100)
        assertRange(setup, 32, 40)
        setup.moveRange(to: -3)
        assertRange(setup, 0, 8)
    }

    func testAShortVideoIsAlwaysUsedInFull() async throws {
        let setup = try await setup(seconds: 3)
        for time in [-1.0, 1, 2, 9] {
            setup.moveStart(to: time)
            setup.moveEnd(to: time)
            setup.moveRange(to: time)
            assertRange(setup, 0, 3)
        }
    }

    // MARK: Choosing the rider

    func testTheLargestPersonIsSelected() async throws {
        let small = Self.rider(at: 300, pixelsPerMetre: 120)
        let large = Self.rider(at: 900)
        let setup = try await setup(seconds: 8) { [small.joints(at: $0), large.joints(at: $0)] }
        XCTAssertEqual(setup.blocker, .looking)
        try await look(setup)
        XCTAssertNil(setup.blocker)
        XCTAssertEqual(setup.people.count, 2)
        XCTAssertEqual(setup.rider, DetectedPose(joints: large.joints(at: 0)))
    }

    func testTheChosenPersonStaysSelectedAfterTrimming() async throws {
        let small = Self.rider(at: 300, pixelsPerMetre: 120)
        let large = Self.rider(at: 900)
        let setup = try await setup(seconds: 8) { [small.joints(at: $0), large.joints(at: $0)] }
        try await look(setup)
        setup.choose(setup.people[1])
        setup.moveStart(to: 0.5)
        try await look(setup)
        XCTAssertEqual(setup.rider, DetectedPose(joints: small.joints(at: 0.5)))
        XCTAssertEqual(try XCTUnwrap(setup.mark?.time), 0.5, accuracy: 0.001)
    }

    func testAsksAgainWhenTheChosenPersonLeft() async throws {
        let small = Self.rider(at: 200, pixelsPerMetre: 120)
        let large = Self.rider(at: 1000)
        let setup = try await setup(seconds: 8) { $0 < 1 ? [small.joints(at: $0), large.joints(at: $0)] : [large.joints(at: $0)] }
        try await look(setup)
        setup.choose(setup.people[1])
        setup.moveStart(to: 2)
        try await look(setup)
        XCTAssertEqual(setup.blocker, .noRider)
        XCTAssertNil(setup.mark)
    }

    // MARK: Reasons not to start

    func testAnEmptySlopeAndAFailedSearchAreDifferentReasons() async throws {
        let empty = try await setup(seconds: 8) { _ in [] }
        try await look(empty)
        XCTAssertEqual(empty.blocker, .nobodyFound)

        let failed = try await setup(seconds: 8) { _ in throw LookingFailed() }
        try await look(failed)
        XCTAssertEqual(failed.blocker, .cannotLook)
    }

    func testAVideoThatIsTooShortCannotStart() async throws {
        let setup = try await setup(seconds: 3)
        try await look(setup)
        XCTAssertEqual(setup.blocker, .videoTooShort)
    }
}
