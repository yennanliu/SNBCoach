import Foundation
import RideAnalysis

/// A simple 3D rider with a known posture, projected to 2D. It proves the maths of the rules.
/// It says nothing about how well a pose model works on real snow footage.
public struct Posture: Sendable {
    /// Interior knee angle in degrees. 180 is straight.
    public var knee: Double
    /// Forward lean of the torso from vertical, in degrees.
    public var torso: Double
    /// Sideways lean of the whole body in the image, in degrees. Positive is to the right.
    public var lean: Double
    /// Body rotation in degrees. 0 faces the camera, 90 is side-on, 180 faces away.
    public var turn: Double

    public init(knee: Double = 120, torso: Double = 20, lean: Double = 0, turn: Double = 90) {
        self.knee = knee
        self.torso = torso
        self.lean = lean
        self.turn = turn
    }
}

public struct SyntheticRide: Sendable {
    public var seconds = 10.0
    public var framesPerSecond = 20.0
    public var pixelsPerMetre = 200.0
    public var width = 1280.0
    public var height = 720.0
    public var confidence = 0.9
    public var centerX = 640.0
    public var posture: @Sendable (TimeInterval) -> Posture

    public init(_ posture: @escaping @Sendable (TimeInterval) -> Posture) {
        self.posture = posture
    }

    public var track: PoseTrack {
        let count = Int((seconds * framesPerSecond).rounded())
        return PoseTrack(
            width: width, height: height,
            frames: (0..<count).map { index in
                let time = Double(index) / framesPerSecond
                return PoseFrame(time: time, joints: joints(at: time))
            })
    }

    public func joints(at time: TimeInterval) -> Joints {
        let posture = posture(time)
        let bend = (180 - posture.knee) / 2 * .pi / 180
        let torso = posture.torso * .pi / 180
        let turn = posture.turn * .pi / 180
        let lean = posture.lean * .pi / 180
        let shin = 0.42, thigh = 0.42, back = 0.5
        let hipHeight = (shin + thigh) * cos(bend)

        func project(left: Double, forward: Double, up: Double) -> JointPoint {
            let x = left * cos(turn) + forward * sin(turn)
            let leanedX = x * cos(lean) + up * sin(lean)
            let leanedUp = up * cos(lean) - x * sin(lean)
            return JointPoint(
                position: Point(x: centerX + leanedX * pixelsPerMetre, y: height * 0.85 - leanedUp * pixelsPerMetre),
                confidence: confidence
            )
        }
        func alongBack(_ share: Double, left: Double, ahead: Double = 0) -> JointPoint {
            project(left: left, forward: sin(torso) * back * share + ahead, up: hipHeight + cos(torso) * back * share)
        }

        var joints: Joints = [.neck: alongBack(1.08, left: 0), .nose: alongBack(1.4, left: 0, ahead: 0.08)]
        let sides: [(Double, Joint, Joint, Joint, Joint, Joint, Joint)] = [
            (1, .leftAnkle, .leftKnee, .leftHip, .leftShoulder, .leftElbow, .leftWrist),
            (-1, .rightAnkle, .rightKnee, .rightHip, .rightShoulder, .rightElbow, .rightWrist),
        ]
        for (side, ankle, knee, hip, shoulder, elbow, wrist) in sides {
            joints[ankle] = project(left: side * 0.24, forward: 0, up: 0)
            joints[knee] = project(left: side * 0.18, forward: shin * sin(bend), up: shin * cos(bend))
            joints[hip] = project(left: side * 0.12, forward: 0, up: hipHeight)
            joints[shoulder] = alongBack(1, left: side * 0.19)
            joints[elbow] = alongBack(0.6, left: side * 0.36, ahead: 0.06)
            joints[wrist] = alongBack(0.35, left: side * 0.48, ahead: 0.2)
        }
        return joints
    }
}

public extension SyntheticRide {
    /// Even, linked turns. Each turn lasts 2 seconds.
    static func swing(_ time: TimeInterval, degrees: Double = 20) -> Double {
        degrees * sin(time * .pi / 2)
    }

    /// Bends in the middle of each turn and extends between turns.
    static func flex(_ time: TimeInterval, straight: Double = 145, bent: Double = 105) -> Double {
        straight - (straight - bent) * abs(sin(time * .pi / 2))
    }

    static let goodRide = SyntheticRide { Posture(knee: flex($0), lean: swing($0)) }

    /// Bends well, then stiffens between 4 and 7 seconds. Used by the UI tests.
    static let straightLegsRide: SyntheticRide = {
        var ride = SyntheticRide { time in
            let stiff = min(max(min(time - 3.6, 7.4 - time) / 0.4, 0), 1)
            let knee = flex(time)
            return Posture(knee: knee + (172 - knee) * stiff, lean: swing(time))
        }
        ride.seconds = 8
        return ride
    }()
}
