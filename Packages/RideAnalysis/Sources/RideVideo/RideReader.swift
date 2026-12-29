import AVFoundation
import RideAnalysis

public struct RideReader: Sendable {
    public let estimator: any PoseEstimator

    public init(estimator: any PoseEstimator = VisionPoseEstimator()) {
        self.estimator = estimator
    }

    /// `progress` receives each frame with the joints found so far, and the share that is done.
    public func analyze(
        _ video: VideoFile, rider: RiderMark, sport: Sport,
        progress: (VideoFrame, Joints, Double) -> Void = { _, _, _ in }
    ) async throws -> RideResult {
        var frames: [(time: TimeInterval, people: [DetectedPose])] = []
        var preview = RiderTracker(rider: rider.box, at: rider.time)
        try await video.readFrames(in: 0...video.duration, framesPerSecond: Tuning.framesPerSecond) { frame in
            let people = try estimator.people(in: frame)
            frames.append((frame.time, people))
            let joints = frame.time >= rider.time - 0.001 ? preview.follow(people, at: frame.time)?.joints : nil
            progress(frame, joints ?? [:], frame.time / video.duration)
        }
        let track = PoseTrack(
            width: video.size.width, height: video.size.height,
            frames: RiderTracker.track(frames, rider: rider.box, at: rider.time)
        )
        return try RideAnalyzer.analyze(track, sport: sport)
    }

    /// Exports the chosen part and moves the mark to match, because the export can change the picture size.
    public func prepare(
        _ video: VideoFile, range: ClosedRange<TimeInterval>, rider: RiderMark, output: URL
    ) async throws -> (clip: VideoFile, rider: RiderMark) {
        try await video.export(range, to: output)
        let clip = try await VideoFile(url: output)
        let scale = clip.size.width / video.size.width
        let box = Box(
            minX: rider.box.minX * scale, minY: rider.box.minY * scale,
            maxX: rider.box.maxX * scale, maxY: rider.box.maxY * scale
        )
        return (clip, RiderMark(box: box, time: rider.time - range.lowerBound))
    }

    public func firstPeople(
        in video: VideoFile, range: ClosedRange<TimeInterval>
    ) async throws -> (time: TimeInterval, people: [DetectedPose])? {
        struct Found: Error {}
        var result: (TimeInterval, [DetectedPose])?
        do {
            try await video.readFrames(in: range, framesPerSecond: 4) { frame in
                let people = try estimator.people(in: frame)
                if !people.isEmpty {
                    result = (frame.time, people.sorted { $0.box.length > $1.box.length })
                    throw Found()
                }
            }
        } catch is Found {}
        return result
    }

    /// Picks the part to analyse. A short video is used in full. For a longer one,
    /// this is the 15 seconds where the largest person is biggest.
    public func suggestedRange(in video: VideoFile) async throws -> ClosedRange<TimeInterval> {
        guard video.duration > Tuning.clipSeconds.upperBound else { return 0...video.duration }
        let length = 15.0
        var sizes: [(time: TimeInterval, size: Double)] = []
        // Opens the video at each time, because reading it from start to end decodes every frame.
        for time in stride(from: 0, to: video.duration, by: max(1, video.duration / 90)) {
            struct Done: Error {}
            do {
                try await video.readFrames(in: time...min(time + 1, video.duration), framesPerSecond: 1) { frame in
                    sizes.append((frame.time, try estimator.people(in: frame).map(\.box.length).max() ?? 0))
                    throw Done()
                }
            } catch is Done {}
        }
        let starts = sizes.map(\.time).filter { $0 + length <= video.duration } + [video.duration - length]
        let best = starts.max { first, second in
            func total(_ start: TimeInterval) -> Double {
                sizes.filter { (start...(start + length)).contains($0.time) }.map(\.size).reduce(0, +)
            }
            return (total(first), second) < (total(second), first)
        }!
        return best...(best + length)
    }
}
