import Foundation

struct Turn: Equatable {
    enum Direction { case left, right }
    let direction: Direction
    let start, peak, end: TimeInterval
    let peakLean: Double
    /// False for the first and last turn of a clip, which may be cut off.
    let isWhole: Bool

    var duration: TimeInterval { end - start }
}

/// Splits a ride wherever the lean changes sides.
func splitTurns(_ measures: [Measures]) -> [Turn] {
    let leans = measures.compactMap { measure in measure.lean.map { (time: measure.time, lean: $0) } }
    var runs: [[(time: TimeInterval, lean: Double)]] = []
    for sample in leans {
        if let last = runs.last?.last, (last.lean > 0) == (sample.lean > 0), sample.time - last.time < 0.5 {
            runs[runs.count - 1].append(sample)
        } else {
            runs.append([sample])
        }
    }
    let real = runs.filter { run in
        run.last!.time - run.first!.time >= Tuning.turnMinSeconds
            && run.contains { abs($0.lean) >= Tuning.turnMinLean }
    }
    return real.enumerated().map { index, run in
        let peak = run.max { abs($0.lean) < abs($1.lean) }!
        return Turn(
            direction: peak.lean > 0 ? .right : .left,
            start: run.first!.time, peak: peak.time, end: run.last!.time,
            peakLean: abs(peak.lean),
            isWhole: index > 0 && index < real.count - 1
        )
    }
}
