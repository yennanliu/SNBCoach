import Foundation

/// How the rider's body is turned relative to the camera. This decides which angles a 2D image can show.
public enum CameraView: String, Codable, Sendable {
    case front, back, side, mixed
}

/// Angles and ratios read from one frame. A value is nil when its joints are not clear.
struct Measures {
    var time: TimeInterval
    var view: CameraView?
    /// 180 is a straight leg. The average of the legs that are clear.
    var knee: Double?
    /// Angle between torso and thigh. 180 is standing upright.
    var hip: Double?
    /// Lean of the ankle-to-hip line from vertical. Positive leans to the right of the image.
    var lean: Double?
    var legToTorso: Double?
    var confidence: Double
    var hasLowerBody: Bool
    var shoulderToTorso: Double?
    var leftIsOnImageRight: Bool?
}

extension Measures {
    init(_ frame: PoseFrame) {
        let joints = frame.joints
        func angle(_ a: Joint, _ b: Joint, _ c: Joint) -> Double? {
            guard let a = joints[a]?.position, let b = joints[b]?.position, let c = joints[c]?.position else { return nil }
            let first = atan2(a.y - b.y, a.x - b.x), second = atan2(c.y - b.y, c.x - b.x)
            let degrees = abs(first - second) * 180 / .pi
            return degrees > 180 ? 360 - degrees : degrees
        }
        func middle(_ a: Joint, _ b: Joint) -> Point? {
            guard let a = joints[a]?.position, let b = joints[b]?.position else { return nil }
            return a.midpoint(b)
        }
        let lower: [Joint] = [.leftHip, .rightHip, .leftKnee, .rightKnee, .leftAnkle, .rightAnkle]
        let hips = middle(.leftHip, .rightHip)
        let ankles = middle(.leftAnkle, .rightAnkle)
        let shoulders = middle(.leftShoulder, .rightShoulder)

        time = frame.time
        knee = [angle(.leftHip, .leftKnee, .leftAnkle), angle(.rightHip, .rightKnee, .rightAnkle)].average
        hip = [angle(.leftShoulder, .leftHip, .leftKnee), angle(.rightShoulder, .rightHip, .rightKnee)].average
        confidence = lower.map { joints[$0]?.confidence ?? 0 }.reduce(0, +) / Double(lower.count)
        hasLowerBody = lower.allSatisfy { joints[$0] != nil }
        if let hips, let ankles {
            lean = atan2(hips.x - ankles.x, ankles.y - hips.y) * 180 / .pi
        }
        if let hips, let shoulders, shoulders.distance(to: hips) > 0 {
            let torso = shoulders.distance(to: hips)
            if let ankles { legToTorso = hips.distance(to: ankles) / torso }
            if let left = joints[.leftShoulder]?.position, let right = joints[.rightShoulder]?.position {
                shoulderToTorso = left.distance(to: right) / torso
                leftIsOnImageRight = left.x > right.x
            }
        }
    }

    static func all(in track: PoseTrack) -> [Measures] {
        var measures = track.frames.map(Measures.init)
        let widths = measures.map(\.shoulderToTorso)
        for index in measures.indices {
            let time = measures[index].time
            let nearby = measures.indices.filter { abs(measures[$0].time - time) <= 0.25 }
            guard let width = nearby.compactMap({ widths[$0] }).median else { continue }
            if width < Tuning.sideOnBelow {
                measures[index].view = .side
            } else if width > Tuning.squareOnAbove {
                let facing = nearby.compactMap { measures[$0].leftIsOnImageRight }
                measures[index].view = facing.filter { $0 }.count * 2 >= facing.count ? .front : .back
            }
        }
        return measures
    }

    static func mainView(of measures: [Measures]) -> CameraView {
        let views = measures.compactMap(\.view)
        for view in [CameraView.front, .back, .side]
        where Double(views.filter { $0 == view }.count) >= 0.6 * Double(measures.count) && !views.isEmpty {
            return view
        }
        return .mixed
    }
}

extension Array where Element == Double {
    var median: Double? {
        guard !isEmpty else { return nil }
        let sorted = sorted()
        return count.isMultiple(of: 2) ? (sorted[count / 2 - 1] + sorted[count / 2]) / 2 : sorted[count / 2]
    }

    var average: Double? { isEmpty ? nil : reduce(0, +) / Double(count) }

    func percentile(_ share: Double) -> Double? {
        guard !isEmpty else { return nil }
        return sorted()[Int((Double(count - 1) * share).rounded())]
    }
}

extension Array where Element == Double? {
    var average: Double? { compactMap { $0 }.average }
}
