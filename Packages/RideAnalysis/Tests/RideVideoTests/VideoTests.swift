import AVFoundation
import CoreImage
import RideAnalysis
import RideFixtures
@testable import RideVideo
import XCTest

/// Returns the exact joints of a drawn rider, so these tests check the video code and not Apple Vision.
private struct KnownPoses: PoseEstimator {
    let people: @Sendable (TimeInterval) -> [Joints]

    func people(in frame: VideoFrame) throws -> [DetectedPose] {
        people(frame.time).compactMap(DetectedPose.init)
    }
}

final class VideoTests: XCTestCase {
    private var folder: URL!

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        try FileManager.default.removeItem(at: folder)
    }

    private func makeVideo(
        seconds: Double, metadata: [AVMetadataItem] = [], silentAudio: Bool = false
    ) async throws -> VideoFile {
        var ride = SyntheticRide.straightLegsRide
        ride.seconds = seconds
        let url = folder.appending(path: "source.mov")
        try await ride.write(to: url, metadata: metadata, silentAudio: silentAudio)
        return try await VideoFile(url: url)
    }

    func testAnalysisOfAVideoFindsTheKnownProblem() async throws {
        let ride = SyntheticRide.straightLegsRide
        let video = try await makeVideo(seconds: 8)
        let reader = RideReader(estimator: KnownPoses { [ride.joints(at: $0)] })
        let found = try await reader.firstPeople(in: video, range: 0...8)
        let mark = RiderMark(box: try XCTUnwrap(found?.people.first?.box), time: try XCTUnwrap(found?.time))
        var shares: [Double] = []
        let result = try await reader.analyze(video, rider: mark, sport: .snowboard) { _, _, share in shares.append(share) }
        XCTAssertEqual(result.findings.first?.rule, .legsTooStraight)
        XCTAssertEqual(result.track.frames.count, 160, accuracy: 2)
        XCTAssertEqual(shares, shares.sorted())
    }

    func testExportKeepsTheRangeAndDropsSoundAndLocation() async throws {
        let place = AVMutableMetadataItem()
        place.identifier = .quickTimeMetadataLocationISO6709
        place.dataType = kCMMetadataDataType_QuickTimeMetadataLocation_ISO6709 as String
        place.value = "+36.6900+137.8300/" as NSString
        let source = try await makeVideo(seconds: 8, metadata: [place], silentAudio: true)
        let original = AVURLAsset(url: source.url)
        let originalSound = try await original.loadTracks(withMediaType: .audio)
        let originalMetadata = try await original.load(.metadata)
        XCTAssertEqual(originalSound.count, 1)
        XCTAssertFalse(originalMetadata.isEmpty)

        let output = folder.appending(path: "clip.mov")
        try await source.export(1.5...7, to: output)
        let clip = AVURLAsset(url: output)
        let sound = try await clip.loadTracks(withMediaType: .audio)
        let metadata = try await clip.load(.metadata)
        let duration = try await clip.load(.duration).seconds
        XCTAssertTrue(sound.isEmpty)
        XCTAssertTrue(metadata.isEmpty)
        XCTAssertEqual(duration, 5.5, accuracy: 0.05)
        XCTAssertFalse(try Data(contentsOf: output).contains(Data("+36.69".utf8)))
    }

    func testTheRiderMarkStillFitsAfterExportShrinksA4KVideo() async throws {
        var ride = SyntheticRide.straightLegsRide
        ride.width = 3840
        ride.height = 2160
        ride.pixelsPerMetre = 600
        ride.centerX = 2600
        ride.seconds = 6
        let url = folder.appending(path: "4k.mov")
        try await ride.write(to: url)
        let video = try await VideoFile(url: url)
        let mark = RiderMark(box: DetectedPose(joints: ride.joints(at: 0.5))!.box, time: 0.5)
        let ready = try await RideReader().prepare(
            video, range: 0.5...6, rider: mark, output: folder.appending(path: "clip.mov")
        )
        XCTAssertEqual(ready.clip.size, CGSize(width: 1920, height: 1080))
        XCTAssertEqual(ready.rider.time, 0)
        XCTAssertEqual(ready.rider.box.center.x, mark.box.center.x / 2, accuracy: 0.01)
        XCTAssertEqual(ready.rider.box.height, mark.box.height / 2, accuracy: 0.01)
    }

    func testAShortVideoIsUsedInFull() async throws {
        let video = try await makeVideo(seconds: 6)
        let range = try await RideReader(estimator: KnownPoses { _ in [] }).suggestedRange(in: video)
        XCTAssertEqual(range.lowerBound, 0)
        XCTAssertEqual(range.upperBound, video.duration)
    }

    func testALongVideoStartsWhereTheRiderIsLargest() async throws {
        let video = try await makeVideo(seconds: 40)
        let reader = RideReader(
            estimator: KnownPoses { time in
                var ride = SyntheticRide.goodRide
                ride.pixelsPerMetre = (20...35).contains(time) ? 250 : 80
                return [ride.joints(at: time)]
            })
        let range = try await reader.suggestedRange(in: video)
        XCTAssertEqual(range.lowerBound, 20, accuracy: 1.1)
        XCTAssertEqual(range.upperBound - range.lowerBound, 15, accuracy: 0.001)
    }

    func testLooksForwardUntilSomeoneAppears() async throws {
        let video = try await makeVideo(seconds: 6)
        let ride = SyntheticRide.goodRide
        let late = RideReader(estimator: KnownPoses { $0 > 2 ? [ride.joints(at: $0)] : [] })
        let found = try await late.firstPeople(in: video, range: 0...6)
        XCTAssertEqual(try XCTUnwrap(found?.time), 2.25, accuracy: 0.3)
        let nobody = try await RideReader(estimator: KnownPoses { _ in [] }).firstPeople(in: video, range: 0...6)
        XCTAssertNil(nobody)
    }

    func testABrokenFileIsReportedAsUnreadable() async throws {
        let url = folder.appending(path: "broken.mov")
        try Data("not a video".utf8).write(to: url)
        do {
            _ = try await VideoFile(url: url)
            XCTFail("expected an error")
        } catch { XCTAssertEqual(error as? VideoError, .unreadable) }
    }

    func testVisionRunsOnThisMachine() async throws {
        let video = try await makeVideo(seconds: 5)
        _ = try await RideReader().firstPeople(in: video, range: 0...1)
    }

    func testReadsEveryRotationAndMirroring() {
        for value in 1...8 {
            let orientation = CGImagePropertyOrientation(rawValue: UInt32(value))!
            let upward = CIImage(color: .white).cropped(to: CGRect(x: 0, y: 0, width: 4, height: 2)).orientationTransform(for: orientation)
            // Core Image counts y from the bottom, and video tracks count it from the top.
            let track = CGAffineTransform(a: upward.a, b: -upward.b, c: -upward.c, d: upward.d, tx: 0, ty: 0)
            XCTAssertEqual(CGImagePropertyOrientation(track), orientation)
        }
    }
}
