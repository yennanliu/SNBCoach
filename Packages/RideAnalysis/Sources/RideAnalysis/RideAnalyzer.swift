import Foundation

/// One marked stretch of the ride: something to adjust, or something that went well.
public struct Moment: Codable, Hashable, Sendable {
    public let number: Int
    public let rule: Rule
    public let start, peak, end: TimeInterval
    public let limbs: [Limb]
    public let confidence: Double
    public let adviceID: String
}

public enum Refusal: String, Codable, CaseIterable, Error, Sendable {
    case riderTooSmall, bodyNotVisible, riderLost, tooShort
}

public struct RideResult: Codable, Hashable, Sendable {
    public let view: CameraView
    public let findings: [Moment]
    public let strengths: [Moment]
    /// The cleaned joints, ready to draw.
    public let track: PoseTrack
}

public enum RideAnalyzer {
    public static func analyze(_ track: PoseTrack, sport: Sport) throws -> RideResult {
        let cleaned = track.cleaned()
        let samples = Measures.all(in: cleaned)
        if let refusal = refusal(for: cleaned, samples: samples) { throw refusal }

        let ride = RideMeasurements(samples: samples, turns: splitTurns(samples))
        let ranked = Rule.enabled(for: sport)
            .compactMap { rule in best(rule, in: ride) }
            .sorted { ($0.score, $1.rule.rawValue) > ($1.score, $0.rule.rawValue) }
        let findings = ranked.filter { !$0.rule.isStrength }.prefix(3)
        let shown = Set(ranked.filter { !$0.rule.isStrength }.map(\.rule))
        let strengths = ranked
            .filter { $0.rule.isStrength && $0.rule.contradictedBy.isDisjoint(with: shown) }
            .prefix(2)
        return RideResult(
            view: Measures.mainView(of: samples),
            findings: numbered(Array(findings), sport: sport),
            strengths: numbered(Array(strengths), sport: sport),
            track: cleaned
        )
    }

    private struct Match {
        let rule: Rule
        let occurrence: Occurrence
        let score: Double
    }

    private static func best(_ rule: Rule, in ride: RideMeasurements) -> Match? {
        let clear = ride.occurrences(of: rule).filter { $0.confidence >= Tuning.minFindingConfidence }
        guard let strongest = clear.max(by: { $0.severity * $0.confidence < $1.severity * $1.confidence }) else {
            return nil
        }
        let repetition = min(1 + 0.25 * Double(clear.count - 1), 2)
        return Match(
            rule: rule, occurrence: strongest,
            score: strongest.severity * strongest.confidence * repetition
        )
    }

    private static func numbered(_ matches: [Match], sport: Sport) -> [Moment] {
        matches.enumerated().map { index, match in
            Moment(
                number: index + 1, rule: match.rule,
                start: match.occurrence.start, peak: match.occurrence.peak, end: match.occurrence.end,
                limbs: match.rule.limbs, confidence: match.occurrence.confidence,
                adviceID: "\(sport.rawValue).\(match.rule.rawValue)"
            )
        }
    }

    /// Size comes first because it also causes the other problems, and it is the easiest for the user to fix.
    private static func refusal(for track: PoseTrack, samples: [Measures]) -> Refusal? {
        let followed = track.frames.compactMap { DetectedPose(joints: $0.joints) }
        guard !followed.isEmpty else { return .riderLost }
        if followed.map(\.box.length).median! < Tuning.minRiderPixels { return .riderTooSmall }
        let total = Double(track.frames.count)
        if Double(followed.count) < Tuning.minFollowedFraction * total { return .riderLost }
        let visible = Double(samples.filter(\.hasLowerBody).count)
        if visible < Tuning.minVisibleFraction * Double(followed.count) { return .bodyNotVisible }
        let length = track.frames.last!.time - track.frames.first!.time
        let usable = (length + length / max(total - 1, 1)) * Double(followed.count) / total
        return usable < Tuning.clipSeconds.lowerBound - Tuning.usableSecondsSlack ? .tooShort : nil
    }
}
