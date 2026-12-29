import RideAnalysis
import RideFixtures
import RideVideo
import XCTest

/// Returns exact joints, so these tests check the app's own code and not Apple Vision.
struct KnownPoses: PoseEstimator {
    let people: @Sendable (TimeInterval) throws -> [Joints]

    func people(in frame: VideoFrame) throws -> [DetectedPose] {
        try people(frame.time).compactMap(DetectedPose.init)
    }
}

/// Gives each test its own folder.
@MainActor
class FolderTestCase: XCTestCase {
    private(set) var root: URL!

    override func setUp() async throws {
        root = FileManager.default.temporaryDirectory.appending(path: "app-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        try FileManager.default.removeItem(at: root)
    }

    /// Writes a video of a drawn rider. Two frames a second are enough, because no test here looks at the picture.
    @discardableResult
    func makeVideo(seconds: Double, at url: URL? = nil) async throws -> VideoFile {
        var ride = SyntheticRide.goodRide
        ride.seconds = seconds
        ride.framesPerSecond = 2
        let url = url ?? root.appending(path: "\(UUID().uuidString).mov")
        try await ride.write(to: url)
        return try await VideoFile(url: url)
    }
}
