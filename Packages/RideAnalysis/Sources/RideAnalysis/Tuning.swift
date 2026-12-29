import Foundation

/// Every threshold in one place. All values are starting guesses until the Phase 0 clip study
/// and an instructor have checked them.
public enum Tuning {
    public static let version = "1"

    public static let clipSeconds: ClosedRange<TimeInterval> = 5...20
    public static let framesPerSecond = 20.0
    static let minJointConfidence = 0.3
    static let maxFilledGap: TimeInterval = 0.15
    static let maxSearchGap: TimeInterval = 1
    // Following the rider, in body lengths
    static let followDistance = 0.4
    static let maxFollowDistance = 1.0
    static let rivalMargin = 0.2
    static let smoothing: TimeInterval = 0.06

    static let minRiderPixels = 150.0
    static let minVisibleFraction = 0.7
    static let minFollowedFraction = 0.8
    static let usableSecondsSlack: TimeInterval = 0.1

    // Which side of the body faces the camera, from shoulder width divided by torso length.
    // Jackets hide the shoulders, so real footage gives lower values than the skeleton would.
    static let sideOnBelow = 0.35
    static let squareOnAbove = 0.42

    static let turnMinLean = 8.0
    static let turnMinSeconds: TimeInterval = 0.4

    static let minFindingConfidence = 0.4
    static let straightKnee = 155.0
    static let straightLegSeconds: TimeInterval = 1
    static let straightLegToTorso = 1.5...2.0
    static let fullyStraightLegToTorso = 1.7
    static let squareOnConfidence = 0.7
    static let nearTallest = 0.94
    static let bentHip = 115.0
    static let waistKnee = 145.0
    static let bentAtWaistSeconds: TimeInterval = 0.3
    static let staticKneeRange = 10.0
    static let unevenLeanDegrees = 12.0
    static let unevenLeanShare = 0.4
    static let unevenDurationRatio = 1.8

    static let goodKneeRange = 25.0
    static let goodKneeBend = 135.0
    static let evenLeanShare = 0.2
    static let evenDurationRatio = 1.3
}
