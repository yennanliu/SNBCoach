import Foundation

public enum Sport: String, Codable, Sendable {
    case ski, snowboard
}

public enum Limb: String, Codable, CaseIterable, Sendable {
    case head, torso, leftArm, rightArm, leftThigh, rightThigh, leftShin, rightShin

    static let legs: [Limb] = [.leftThigh, .rightThigh, .leftShin, .rightShin]
}

public enum Rule: String, Codable, CaseIterable, Sendable {
    case legsTooStraight, bentAtWaist, staticLegs, unevenTurns
    case goodLegFlex, evenTurns

    public var isStrength: Bool { self == .goodLegFlex || self == .evenTurns }

    public var limbs: [Limb] {
        switch self {
        case .legsTooStraight, .staticLegs, .goodLegFlex: Limb.legs
        case .bentAtWaist: [.torso, .leftThigh, .rightThigh]
        case .unevenTurns, .evenTurns: [.torso] + Limb.legs
        }
    }

    /// A strength is never shown together with a finding that says the opposite.
    var contradictedBy: Set<Rule> {
        switch self {
        case .goodLegFlex: [.staticLegs, .legsTooStraight]
        case .evenTurns: [.unevenTurns]
        default: []
        }
    }

    static func enabled(for sport: Sport) -> [Rule] {
        switch sport {
        case .snowboard: allCases
        case .ski: []
        }
    }
}

/// One stretch of the ride where a rule matched.
struct Occurrence {
    let start, peak, end: TimeInterval
    /// 0 is just past the threshold and 1 is as strong as it gets.
    let severity: Double
    let confidence: Double
}

struct RideMeasurements {
    let samples: [Measures]
    let turns: [Turn]

    func occurrences(of rule: Rule) -> [Occurrence] {
        switch rule {
        case .legsTooStraight: straightLegsFromSide() + straightLegsSquareOn()
        case .bentAtWaist: bentAtWaist()
        case .staticLegs: staticLegs()
        case .unevenTurns: unevenTurns()
        case .goodLegFlex: goodLegFlex()
        case .evenTurns: evenTurns()
        }
    }

    private func straightLegsFromSide() -> [Occurrence] {
        stretches(lasting: Tuning.straightLegSeconds) { sample in
            guard sample.view == .side, let knee = sample.knee, knee > Tuning.straightKnee else { return nil }
            return (knee - Tuning.straightKnee) / (180 - Tuning.straightKnee)
        }
    }

    /// Seen from the front or back, a bent leg looks shorter instead of bent. This is weaker evidence,
    /// so its confidence is reduced.
    private func straightLegsSquareOn() -> [Occurrence] {
        let ratios = samples.filter(\.isSquareOn).compactMap(\.legToTorso)
        guard let tallest = ratios.percentile(0.95) else { return [] }
        let usual = Tuning.straightLegToTorso
        return stretches(lasting: Tuning.straightLegSeconds, confidenceFactor: 0.7) { sample in
            guard sample.isSquareOn, let ratio = sample.legToTorso, usual.contains(ratio),
                  ratio >= tallest * Tuning.nearTallest else { return nil }
            return (ratio - usual.lowerBound) / (1.7 - usual.lowerBound)
        }
    }

    private func bentAtWaist() -> [Occurrence] {
        stretches(lasting: Tuning.bentAtWaistSeconds) { sample in
            guard sample.view == .side, let hip = sample.hip, let knee = sample.knee,
                  hip < Tuning.bentHip, knee > Tuning.waistKnee else { return nil }
            return (Tuning.bentHip - hip) / 45
        }
    }

    private func staticLegs() -> [Occurrence] {
        let still = turns.filter(\.isWhole).compactMap { turn -> Occurrence? in
            guard let bend = kneeBend(in: turn), bend.range < Tuning.staticKneeRange else { return nil }
            return occurrence(turn, severity: 1 - bend.range / Tuning.staticKneeRange, confidence: bend.confidence)
        }
        return still.count >= 2 ? still : []
    }

    private func goodLegFlex() -> [Occurrence] {
        turns.compactMap { turn in
            guard let bend = kneeBend(in: turn), bend.range >= Tuning.goodKneeRange,
                  bend.lowest <= Tuning.goodKneeBend else { return nil }
            return occurrence(turn, severity: bend.range / 60, confidence: bend.confidence)
        }
    }

    private func unevenTurns() -> [Occurrence] {
        guard let sides = compareSides() else { return [] }
        let leanIsUneven = sides.leanDifference >= Tuning.unevenLeanDegrees && sides.leanShare >= Tuning.unevenLeanShare
        guard leanIsUneven || sides.durationRatio >= Tuning.unevenDurationRatio else { return [] }
        let severity = max(sides.leanShare, 1 - 1 / sides.durationRatio)
        return [occurrence(sides.weakest, severity: severity, confidence: confidence(in: sides.weakest))]
    }

    private func evenTurns() -> [Occurrence] {
        guard let sides = compareSides(), sides.leanShare <= Tuning.evenLeanShare,
              sides.durationRatio <= Tuning.evenDurationRatio else { return [] }
        return [occurrence(sides.weakest, severity: 1 - sides.leanShare, confidence: confidence(in: sides.weakest))]
    }

    private struct Sides {
        let leanDifference, leanShare, durationRatio: Double
        let weakest: Turn
    }

    /// Compares left and right turns. Needs two of each, and compares duration only on turns seen in full.
    private func compareSides() -> Sides? {
        let left = turns.filter { $0.direction == .left }
        let right = turns.filter { $0.direction == .right }
        guard left.count >= 2, right.count >= 2,
              let leftLean = left.map(\.peakLean).median, let rightLean = right.map(\.peakLean).median
        else { return nil }
        let leftTime = left.filter(\.isWhole).map(\.duration).median
        let rightTime = right.filter(\.isWhole).map(\.duration).median
        let ratio = leftTime.flatMap { l in rightTime.map { r in max(l, r) / min(l, r) } } ?? 1
        let weaker = leftLean < rightLean ? left : right
        return Sides(
            leanDifference: abs(leftLean - rightLean),
            leanShare: abs(leftLean - rightLean) / max(leftLean, rightLean),
            durationRatio: ratio,
            weakest: weaker.min { $0.peakLean < $1.peakLean }!
        )
    }

    private func kneeBend(in turn: Turn) -> (range: Double, lowest: Double, confidence: Double)? {
        let inside = samples(in: turn)
        let knees = inside.filter { $0.view == .side }.compactMap(\.knee)
        guard Double(knees.count) >= 0.7 * Double(inside.count),
              let high = knees.percentile(0.95), let low = knees.percentile(0.05) else { return nil }
        return (high - low, low, confidence(in: turn))
    }

    private func samples(in turn: Turn) -> [Measures] {
        samples.filter { (turn.start...turn.end).contains($0.time) }
    }

    private func confidence(in turn: Turn) -> Double {
        samples(in: turn).map(\.confidence).average ?? 0
    }

    private func occurrence(_ turn: Turn, severity: Double, confidence: Double) -> Occurrence {
        Occurrence(start: turn.start, peak: turn.peak, end: turn.end, severity: severity.unit, confidence: confidence)
    }

    /// Finds stretches where `severity` keeps returning a value. Short interruptions do not end a stretch.
    private func stretches(
        lasting minimum: TimeInterval, confidenceFactor: Double = 1, severity: (Measures) -> Double?
    ) -> [Occurrence] {
        var groups: [[(sample: Measures, severity: Double)]] = []
        for sample in samples {
            guard let value = severity(sample) else { continue }
            if let last = groups.last?.last, sample.time - last.sample.time <= Tuning.maxFilledGap + 1e-6 {
                groups[groups.count - 1].append((sample, value))
            } else {
                groups.append([(sample, value)])
            }
        }
        return groups.compactMap { group in
            let start = group.first!.sample.time, end = group.last!.sample.time
            guard end - start >= minimum else { return nil }
            return Occurrence(
                start: start,
                peak: group.max { $0.severity < $1.severity }!.sample.time,
                end: end,
                severity: group.map(\.severity).average!.unit,
                confidence: group.map(\.sample.confidence).average! * confidenceFactor
            )
        }
    }
}

private extension Measures {
    var isSquareOn: Bool { view == .front || view == .back }
}

private extension Double {
    var unit: Double { min(max(self, 0.05), 1) }
}
