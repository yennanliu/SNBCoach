import Foundation

/// Follows one person from frame to frame. Returns nil when unsure, so it never jumps to someone else.
public struct RiderTracker {
    private var box: Box
    private var time: TimeInterval
    private var velocity = Point(x: 0, y: 0)

    public init(rider: Box, at time: TimeInterval) {
        box = rider
        self.time = time
    }

    public mutating func follow(_ people: [DetectedPose], at newTime: TimeInterval) -> DetectedPose? {
        let elapsed = abs(newTime - time)
        let expected = Point(
            x: box.center.x + velocity.x * min(elapsed, 0.3),
            y: box.center.y + velocity.y * min(elapsed, 0.3)
        )
        let ranked =
            people
            .map { (person: $0, cost: cost(of: $0.box, expected: expected)) }
            .sorted { $0.cost < $1.cost }
        // Allows more movement after a short gap. After a long one, someone nearby may be a different person.
        let limit =
            elapsed > Tuning.maxSearchGap
            ? Tuning.followDistance : min(Tuning.followDistance + elapsed, Tuning.maxFollowDistance)
        guard let best = ranked.first, best.cost <= limit else { return nil }
        let rival = ranked.dropFirst().first { $0.person.box.overlap(with: best.person.box) < 0.5 }
        if let rival, rival.cost - best.cost < Tuning.rivalMargin { return nil }

        if elapsed > 0 {
            let latest = Point(
                x: (best.person.box.center.x - box.center.x) / elapsed,
                y: (best.person.box.center.y - box.center.y) / elapsed
            )
            velocity = velocity.midpoint(latest)
        }
        box = best.person.box
        time = newTime
        return best.person
    }

    private func cost(of candidate: Box, expected: Point) -> Double {
        candidate.center.distance(to: expected) / box.length + abs(log(candidate.length / box.length)) / 2
    }

    public static func track(
        _ frames: [(time: TimeInterval, people: [DetectedPose])], rider: Box, at markedTime: TimeInterval
    ) -> [PoseFrame] {
        let split = frames.firstIndex { $0.time >= markedTime } ?? frames.endIndex
        var backward = RiderTracker(rider: rider, at: markedTime)
        var forward = backward
        let earlier = frames[..<split].reversed().map { frame in
            PoseFrame(time: frame.time, joints: backward.follow(frame.people, at: frame.time)?.joints ?? [:])
        }
        let later = frames[split...].map { frame in
            PoseFrame(time: frame.time, joints: forward.follow(frame.people, at: frame.time)?.joints ?? [:])
        }
        return earlier.reversed() + later
    }
}
