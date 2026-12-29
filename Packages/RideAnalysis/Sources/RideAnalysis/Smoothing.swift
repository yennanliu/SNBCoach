import Foundation

extension PoseTrack {
    /// Drops unclear joints, fills short gaps, then smooths each joint without adding delay.
    func cleaned() -> PoseTrack {
        var output = frames.map { PoseFrame(time: $0.time, joints: [:]) }
        for joint in Joint.allCases {
            let raw = frames.map { frame in
                frame.joints[joint].flatMap { $0.confidence >= Tuning.minJointConfidence ? $0 : nil }
            }
            let filled = fillGaps(raw)
            for index in frames.indices where filled[index] != nil {
                output[index].joints[joint] = smoothed(filled, at: index)
            }
        }
        return PoseTrack(width: width, height: height, frames: output)
    }

    private func fillGaps(_ points: [JointPoint?]) -> [JointPoint?] {
        var filled = points
        var previous: Int?
        for index in points.indices {
            guard let point = points[index] else { continue }
            if let previous, index - previous > 1 {
                let gap = frames[index].time - frames[previous].time
                if gap <= Tuning.maxFilledGap + 1e-6 {
                    for missing in (previous + 1)..<index {
                        let fraction = (frames[missing].time - frames[previous].time) / gap
                        filled[missing] = points[previous]!.blended(with: point, fraction: fraction)
                    }
                }
            }
            previous = index
        }
        return filled
    }

    /// Averages with neighbours on both sides, weighted by time distance. Stops at gaps.
    private func smoothed(_ points: [JointPoint?], at index: Int) -> JointPoint {
        let reach = Tuning.smoothing * 3
        var x = 0.0, y = 0.0, total = 0.0
        func add(_ neighbour: Int) -> Bool {
            guard points.indices.contains(neighbour), let point = points[neighbour] else { return false }
            let distance = abs(frames[neighbour].time - frames[index].time)
            guard distance <= reach else { return false }
            let weight = exp(-distance * distance / (2 * Tuning.smoothing * Tuning.smoothing))
            x += point.position.x * weight
            y += point.position.y * weight
            total += weight
            return true
        }
        _ = add(index)
        var step = 1
        while add(index - step), add(index + step) { step += 1 }
        return JointPoint(position: Point(x: x / total, y: y / total), confidence: points[index]!.confidence)
    }
}
