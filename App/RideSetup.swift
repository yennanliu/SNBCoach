import Observation
import RideAnalysis
import RideVideo
import SwiftUI

/// The choices on the setup screen. Everything starts filled in.
@MainActor @Observable
final class RideSetup {
    enum Blocker {
        case videoTooShort, looking, cannotLook, nobodyFound, noRider
    }

    let video: VideoFile
    /// Only snowboard rules exist, so there is no choice on screen yet.
    let sport = Sport.snowboard
    private(set) var range: ClosedRange<TimeInterval>
    private(set) var people: [DetectedPose] = []
    private(set) var picture: CGImage?
    private(set) var thumbnails: [CGImage] = []
    private(set) var isLooking = true
    private var searchFailed = false
    var rider: DetectedPose?
    private var pictureTime: TimeInterval = 0
    private let reader: RideReader
    private var search: Task<Void, Never>?

    init(video: VideoFile, reader: RideReader) {
        self.video = video
        self.reader = reader
        range = 0...min(video.duration, Tuning.clipSeconds.upperBound)
    }

    var mark: RiderMark? { rider.map { RiderMark(box: $0.box, time: pictureTime) } }

    var blocker: Blocker? {
        if video.duration < Tuning.clipSeconds.lowerBound { return .videoTooShort }
        if isLooking { return .looking }
        if searchFailed { return .cannotLook }
        if people.isEmpty { return .nobodyFound }
        return rider == nil ? .noRider : nil
    }

    func prepare() async {
        picture = try? await video.image(at: 0)
        async let strip: Void = loadThumbnails()
        if let suggestion = try? await suggestedRange() { range = suggestion }
        findPeople()
        await strip
    }

    private func suggestedRange() async throws -> ClosedRange<TimeInterval> {
        let reader = reader, video = video
        return try await Task.detached { try await reader.suggestedRange(in: video) }.value
    }

    private func loadThumbnails() async {
        for index in 0..<10 {
            guard let image = try? await video.image(at: video.duration * (Double(index) + 0.5) / 10, maxPixels: 160) else { continue }
            thumbnails.append(image)
        }
    }

    /// Moves the start or end and keeps the length between 5 and 20 seconds.
    func moveStart(to time: TimeInterval) {
        let start = min(max(time, 0), max(video.duration - Tuning.clipSeconds.lowerBound, 0))
        let end = min(max(range.upperBound, start + Tuning.clipSeconds.lowerBound), start + Tuning.clipSeconds.upperBound)
        range = start...min(end, video.duration)
    }

    func moveEnd(to time: TimeInterval) {
        let end = max(min(time, video.duration), min(Tuning.clipSeconds.lowerBound, video.duration))
        let start = max(min(range.lowerBound, end - Tuning.clipSeconds.lowerBound), end - Tuning.clipSeconds.upperBound)
        range = max(start, 0)...end
    }

    func moveRange(to start: TimeInterval) {
        let length = range.upperBound - range.lowerBound
        let start = min(max(start, 0), video.duration - length)
        range = start...(start + length)
    }

    /// Finds people at the start of the range and selects the largest one.
    func findPeople() {
        isLooking = true
        search?.cancel()
        search = Task {
            let reader = reader, video = video, range = range
            let task = Task.detached { try await reader.firstPeople(in: video, range: range) }
            let outcome = await withTaskCancellationHandler { await task.result } onCancel: { task.cancel() }
            guard !Task.isCancelled else { return }
            let found = try? outcome.get()
            if case .failure = outcome { searchFailed = true } else { searchFailed = false }
            let time = found?.time ?? range.lowerBound
            let image = try? await video.image(at: time)
            guard !Task.isCancelled else { return }
            picture = image ?? picture
            pictureTime = time
            people = found?.people ?? []
            rider = people.first
            isLooking = false
        }
    }
}
