import RideAnalysis
import RideFixtures
import XCTest

final class RuleTests: XCTestCase {
    private func analyze(_ ride: SyntheticRide) throws -> RideResult {
        try RideAnalyzer.analyze(ride.track, sport: .snowboard)
    }

    private func rules(_ ride: SyntheticRide) throws -> Set<Rule> {
        let result = try analyze(ride)
        return Set((result.findings + result.strengths).map(\.rule))
    }

    // MARK: Straight legs

    func testStraightLegsFromTheSideAreFoundWhereTheyHappen() throws {
        let result = try analyze(.straightLegsRide)
        let finding = try XCTUnwrap(result.findings.first)
        XCTAssertEqual(finding.rule, .legsTooStraight)
        XCTAssertEqual(finding.start, 3.8, accuracy: 0.3)
        XCTAssertEqual(finding.end, 7.2, accuracy: 0.3)
        XCTAssertTrue((4...7).contains(finding.peak))
        XCTAssertEqual(finding.limbs, [.leftThigh, .rightThigh, .leftShin, .rightShin])
    }

    func testBentLegsFromTheSideAreNotCalledStraight() throws {
        XCTAssertFalse(try rules(.goodRide).contains(.legsTooStraight))
    }

    func testBrieflyExtendingBetweenTurnsIsNotCalledStraight() throws {
        let ride = SyntheticRide { Posture(knee: SyntheticRide.flex($0, straight: 170), lean: SyntheticRide.swing($0)) }
        XCTAssertFalse(try rules(ride).contains(.legsTooStraight))
    }

    func testStraightLegsFromTheFrontAndBackAreFound() throws {
        for turn in [0.0, 180] {
            let ride = SyntheticRide { Posture(knee: $0 < 5 ? 170 : 110, turn: turn) }
            let finding = try XCTUnwrap(try analyze(ride).findings.first { $0.rule == .legsTooStraight })
            XCTAssertEqual(finding.start, 0, accuracy: 0.2)
            XCTAssertEqual(finding.end, 5, accuracy: 0.3)
        }
    }

    func testARiderWhoStaysLowFromTheFrontIsNotCalledStraight() throws {
        XCTAssertFalse(try rules(SyntheticRide { _ in Posture(knee: 105, turn: 0) }).contains(.legsTooStraight))
    }

    // MARK: Bent at the waist

    func testFoldingAtTheWaistOverStraightLegsIsFound() throws {
        let ride = SyntheticRide { time in
            (4...6).contains(time) ? Posture(knee: 165, torso: 80) : Posture(knee: 120, torso: 20)
        }
        let finding = try XCTUnwrap(try analyze(ride).findings.first { $0.rule == .bentAtWaist })
        XCTAssertEqual(finding.start, 4, accuracy: 0.2)
        XCTAssertEqual(finding.end, 6, accuracy: 0.2)
        XCTAssertEqual(finding.limbs, [.torso, .leftThigh, .rightThigh])
    }

    func testFoldingWithBentKneesIsNotAFinding() throws {
        XCTAssertFalse(try rules(SyntheticRide { _ in Posture(knee: 100, torso: 60) }).contains(.bentAtWaist))
    }

    func testWaistRuleStaysQuietFromTheFrontWhereItCannotBeSeen() throws {
        XCTAssertFalse(try rules(SyntheticRide { _ in Posture(knee: 165, torso: 80, turn: 0) }).contains(.bentAtWaist))
    }

    // MARK: Static legs

    func testLegsThatNeverMoveThroughTurnsAreFound() throws {
        let found = try rules(SyntheticRide { Posture(knee: 135, lean: SyntheticRide.swing($0)) })
        XCTAssertTrue(found.contains(.staticLegs))
        XCTAssertFalse(found.contains(.goodLegFlex))
    }

    func testMovingLegsAreNotCalledStatic() throws {
        XCTAssertFalse(try rules(.goodRide).contains(.staticLegs))
    }

    /// Seen on real footage: part of a turn at the end of a clip always looks still.
    func testTurnsCutOffByTheClipAreNotCalledStatic() throws {
        var ride = SyntheticRide { time in
            let turning = time < 1 || time > 8
            return Posture(knee: 135, lean: turning ? 15 * (time < 1 ? 1 : -1) : 0.5 * sin(time * 9))
        }
        ride.seconds = 9
        XCTAssertFalse(try rules(ride).contains(.staticLegs))
    }

    func testStillLegsWithoutTurnsAreNotJudged() throws {
        XCTAssertFalse(try rules(SyntheticRide { _ in Posture(knee: 135) }).contains(.staticLegs))
    }

    // MARK: Turn balance

    func testOneSidedLeanIsFoundOnTheWeakerSide() throws {
        let ride = SyntheticRide { time in
            let lean = SyntheticRide.swing(time, degrees: 35)
            return Posture(knee: SyntheticRide.flex(time), lean: lean > 0 ? lean : lean * 0.35)
        }
        let finding = try XCTUnwrap(try analyze(ride).findings.first { $0.rule == .unevenTurns })
        let isLeftTurn = finding.peak.truncatingRemainder(dividingBy: 4) > 2
        XCTAssertTrue(isLeftTurn, "the weaker turns lean left, at 2 to 4 s and 6 to 8 s")
    }

    func testOneSidedTimingIsFound() throws {
        let ride = SyntheticRide { time in
            let phase = time.truncatingRemainder(dividingBy: 3)
            let lean = phase < 2 ? 20 * sin(phase * .pi / 2) : -20 * sin((phase - 2) * .pi)
            return Posture(knee: SyntheticRide.flex(time), lean: lean)
        }
        XCTAssertTrue(try rules(ride).contains(.unevenTurns))
    }

    func testEvenTurnsAreAStrengthAndNotAFinding() throws {
        let result = try analyze(.goodRide)
        XCTAssertTrue(result.strengths.contains { $0.rule == .evenTurns })
        XCTAssertFalse(result.findings.contains { $0.rule == .unevenTurns })
    }

    func testTooFewTurnsAreNotCompared() throws {
        let ride = SyntheticRide { Posture(knee: SyntheticRide.flex($0), lean: 20 * sin($0 * .pi / 5)) }
        XCTAssertTrue(try rules(ride).isDisjoint(with: [.evenTurns, .unevenTurns]))
    }

    // MARK: Strengths

    func testBendingAndExtendingIsAStrength() throws {
        XCTAssertTrue(try analyze(.goodRide).strengths.contains { $0.rule == .goodLegFlex })
    }

    func testAStrengthIsHiddenWhenAFindingSaysTheOpposite() throws {
        let result = try analyze(.straightLegsRide)
        XCTAssertTrue(result.findings.contains { $0.rule == .legsTooStraight })
        XCTAssertFalse(result.strengths.contains { $0.rule == .goodLegFlex })
    }

    // MARK: Results as a whole

    func testAGoodRideHasNoFindings() throws {
        XCTAssertEqual(try analyze(.goodRide).findings, [])
    }

    func testFindingsAreLimitedNumberedAndUseTheirOwnAdvice() throws {
        let ride = SyntheticRide { time in
            let lean = SyntheticRide.swing(time, degrees: 35)
            return Posture(knee: 172, torso: 80, lean: lean > 0 ? lean : lean * 0.3)
        }
        let result = try analyze(ride)
        XCTAssertEqual(result.findings.map(\.number), [1, 2, 3])
        XCTAssertEqual(result.findings.map(\.adviceID), result.findings.map { "snowboard.\($0.rule.rawValue)" })
        XCTAssertLessThanOrEqual(result.strengths.count, 2)
    }

    func testUnclearJointsDoNotLeadToFindings() throws {
        var ride = SyntheticRide.straightLegsRide
        ride.confidence = 0.35
        XCTAssertEqual(try analyze(ride).findings, [])
    }

    func testSameInputGivesIdenticalOutput() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let first = try encoder.encode(analyze(.straightLegsRide))
        for _ in 0..<5 {
            XCTAssertEqual(try encoder.encode(analyze(.straightLegsRide)), first)
        }
    }

    func testCameraViewFollowsTheBody() throws {
        XCTAssertEqual(try analyze(SyntheticRide { _ in Posture(turn: 0) }).view, .front)
        XCTAssertEqual(try analyze(SyntheticRide { _ in Posture(turn: 180) }).view, .back)
        XCTAssertEqual(try analyze(SyntheticRide { _ in Posture(turn: 90) }).view, .side)
        XCTAssertEqual(try analyze(SyntheticRide { Posture(turn: $0 < 5 ? 0 : 90) }).view, .mixed)
    }
}
