import Observation
import RideAnalysis
import RideVideo
import SwiftUI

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
    private(set) var rider: DetectedPose?
    private var hasChosenRider = false
    private var hasChosenRange = false
    private var searchedStart: TimeInterval?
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
        if !hasChosenRange {
            let suggestion = try? await suggestedRange()
            if let suggestion, !hasChosenRange, !Task.isCancelled { range = suggestion }
        }
        if !Task.isCancelled { findPeople() }
        await strip
    }

    private func suggestedRange() async throws -> ClosedRange<TimeInterval> {
        let reader = reader, video = video
        return try await Task.detachedWithCancellation { try await reader.suggestedRange(in: video) }
    }

    private func loadThumbnails() async {
        for index in thumbnails.count..<10 where !Task.isCancelled {
            guard let image = try? await video.image(at: video.duration * (Double(index) + 0.5) / 10, maxPixels: 160) else { continue }
            thumbnails.append(image)
        }
    }

    func moveStart(to time: TimeInterval) {
        hasChosenRange = true
        let start = min(max(time, 0), max(video.duration - Tuning.clipSeconds.lowerBound, 0))
        let end = min(max(range.upperBound, start + Tuning.clipSeconds.lowerBound), start + Tuning.clipSeconds.upperBound)
        range = start...min(end, video.duration)
    }

    func moveEnd(to time: TimeInterval) {
        hasChosenRange = true
        let end = max(min(time, video.duration), min(Tuning.clipSeconds.lowerBound, video.duration))
        let start = max(min(range.lowerBound, end - Tuning.clipSeconds.lowerBound), end - Tuning.clipSeconds.upperBound)
        range = max(start, 0)...end
    }

    func moveRange(to start: TimeInterval) {
        hasChosenRange = true
        let length = range.upperBound - range.lowerBound
        let start = min(max(start, 0), video.duration - length)
        range = start...(start + length)
    }

    func choose(_ person: DetectedPose) {
        rider = person
        hasChosenRider = true
    }

    func stopLooking() { search?.cancel() }

    /// Finds people at the start of the range. Selects the largest one, or the person chosen earlier.
    /// If that person is not where they were, nobody is selected and the screen asks again.
    func findPeople() {
        if range.lowerBound == searchedStart, !isLooking, !people.isEmpty, pictureTime <= range.upperBound { return }
        isLooking = true
        search?.cancel()
        search = Task {
            let reader = reader, video = video, range = range
            var found: (time: TimeInterval, people: [DetectedPose])?
            var failed = false
            do {
                found = try await Task.detachedWithCancellation { try await reader.firstPeople(in: video, range: range) }
            } catch {
                failed = true
            }
            let time = found?.time ?? range.lowerBound
            let image = try? await video.image(at: time)
            guard !Task.isCancelled else { return }
            picture = image ?? picture
            let previousTime = pictureTime
            pictureTime = time
            people = found?.people ?? []
            if hasChosenRider {
                rider = rider.flatMap { chosen in
                    var tracker = RiderTracker(rider: chosen.box, at: previousTime)
                    return tracker.follow(people, at: time)
                }
            } else {
                rider = people.first
            }
            searchFailed = failed
            searchedStart = failed ? nil : range.lowerBound
            isLooking = false
        }
    }
}
