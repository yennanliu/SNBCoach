import Foundation

public enum Joint: String, CaseIterable, Codable, CodingKeyRepresentable, Sendable {
    case nose, neck
    case leftShoulder, rightShoulder, leftElbow, rightElbow, leftWrist, rightWrist
    case leftHip, rightHip, leftKnee, rightKnee, leftAnkle, rightAnkle
}

public struct Point: Codable, Hashable, Sendable {
    public var x, y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }

    public func distance(to other: Point) -> Double { hypot(x - other.x, y - other.y) }

    func midpoint(_ other: Point) -> Point { Point(x: (x + other.x) / 2, y: (y + other.y) / 2) }
}

/// A joint position in pixels of the upright video. The origin is the top left corner.
public struct JointPoint: Codable, Hashable, Sendable {
    public var position: Point
    public var confidence: Double

    public init(position: Point, confidence: Double) {
        self.position = position
        self.confidence = confidence
    }
}

public typealias Joints = [Joint: JointPoint]

public struct Box: Codable, Hashable, Sendable {
    public var minX, minY, maxX, maxY: Double

    public init(minX: Double, minY: Double, maxX: Double, maxY: Double) {
        self.minX = minX
        self.minY = minY
        self.maxX = maxX
        self.maxY = maxY
    }

    public var width: Double { maxX - minX }
    public var height: Double { maxY - minY }
    public var center: Point { Point(x: (minX + maxX) / 2, y: (minY + maxY) / 2) }
    /// The longer side, so a rider who leans far over still counts at full size.
    public var length: Double { max(width, height) }

    public func contains(_ point: Point) -> Bool {
        (minX...maxX).contains(point.x) && (minY...maxY).contains(point.y)
    }

    public func overlap(with other: Box) -> Double {
        let width = min(maxX, other.maxX) - max(minX, other.minX)
        let height = min(maxY, other.maxY) - max(minY, other.minY)
        guard width > 0, height > 0 else { return 0 }
        let shared = width * height
        return shared / (self.width * self.height + other.width * other.height - shared)
    }
}

/// One person found in one video frame.
public struct DetectedPose: Hashable, Sendable {
    public let joints: Joints
    public let box: Box

    /// Fails when too few joints are clear to say where the person is.
    public init?(joints: Joints) {
        let clear = joints.values.filter { $0.confidence >= Tuning.minJointConfidence }.map(\.position)
        guard clear.count >= 4 else { return nil }
        self.joints = joints
        box = Box(
            minX: clear.map(\.x).min()!, minY: clear.map(\.y).min()!,
            maxX: clear.map(\.x).max()!, maxY: clear.map(\.y).max()!
        )
    }

    var confidence: Double { joints.values.map(\.confidence).reduce(0, +) / Double(Joint.allCases.count) }
}

public struct PoseFrame: Codable, Hashable, Sendable {
    public var time: TimeInterval
    /// Empty when the rider was not found in this frame.
    public var joints: Joints

    public init(time: TimeInterval, joints: Joints) {
        self.time = time
        self.joints = joints
    }
}

public struct PoseTrack: Codable, Hashable, Sendable {
    public var width, height: Double
    public var frames: [PoseFrame]

    public init(width: Double, height: Double, frames: [PoseFrame]) {
        self.width = width
        self.height = height
        self.frames = frames
    }

    /// The joints to draw at a playback time, blended between the two nearest analysed frames.
    public func joints(at time: TimeInterval) -> Joints {
        guard let first = frames.first, let last = frames.last else { return [:] }
        if time <= first.time { return first.time - time <= Tuning.maxFilledGap ? first.joints : [:] }
        if time >= last.time { return time - last.time <= Tuning.maxFilledGap ? last.joints : [:] }
        var low = 0
        var high = frames.count - 1
        while high - low > 1 {
            let middle = (low + high) / 2
            if frames[middle].time <= time { low = middle } else { high = middle }
        }
        let before = frames[low], after = frames[high]
        guard after.time - before.time <= Tuning.maxFilledGap else {
            return time - before.time < after.time - time ? before.joints : after.joints
        }
        let fraction = (time - before.time) / (after.time - before.time)
        return before.joints.merging(after.joints) { a, b in a.blended(with: b, fraction: fraction) }
            .filter { before.joints[$0.key] != nil && after.joints[$0.key] != nil }
    }
}

extension JointPoint {
    func blended(with other: JointPoint, fraction: Double) -> JointPoint {
        JointPoint(
            position: Point(
                x: position.x + (other.position.x - position.x) * fraction,
                y: position.y + (other.position.y - position.y) * fraction
            ),
            confidence: min(confidence, other.confidence)
        )
    }
}
