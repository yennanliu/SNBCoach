import XCTest

@testable import RideAnalysis
@testable import SNBCoach

final class AdviceTests: XCTestCase {
    private func moment(_ rule: Rule, peak: TimeInterval = 4, sport: Sport = .snowboard) -> Moment {
        Moment(
            number: 1, rule: rule, start: peak - 1, peak: peak, end: peak + 1, limbs: rule.limbs, confidence: 0.9,
            adviceID: "\(sport.rawValue).\(rule.rawValue)")
    }

    func testEveryEnabledRuleHasItsOwnAdvice() {
        for sport in [Sport.snowboard, .ski] {
            let rules = Rule.enabled(for: sport)
            let advice = rules.map { Advice.text(for: moment($0, sport: sport)) }
            XCTAssertEqual(Set(advice.map(\.title)).count, rules.count)
            for (rule, advice) in zip(rules, advice) {
                XCTAssertFalse(advice.reason.isEmpty, "\(rule) has no reason")
                XCTAssertEqual(advice.drills.isEmpty, rule.isStrength, "\(rule): only problems need a drill")
            }
        }
    }

    func testTheSameMomentAlwaysGetsTheSameDrill() {
        let first = moment(.staticLegs, peak: 4.1)
        let advice = Advice.text(for: first)
        XCTAssertNotNil(advice.drill(for: first))
        XCTAssertEqual(advice.drill(for: first), Advice.text(for: first).drill(for: first))
    }

    func testEveryDrillCanBeShown() {
        for rule in Rule.enabled(for: .snowboard) where !rule.isStrength {
            let advice = Advice.text(for: moment(rule))
            let shown = Set((0..<20).compactMap { advice.drill(for: moment(rule, peak: Double($0) / 10 + 0.05)) })
            XCTAssertEqual(shown, Set(advice.drills))
        }
    }

    func testClock() {
        XCTAssertEqual([0, 9, 60, 125, 600].map { clock($0) }, ["0:00", "0:09", "1:00", "2:05", "10:00"])
    }
}
