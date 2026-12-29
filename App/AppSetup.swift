import Foundation
import RideAnalysis
import RideVideo
import SwiftUI

/// The parts that UI tests replace. Release builds always use the real ones.
enum AppSetup {
    static var storageRoot: URL {
        #if DEBUG
        if let path = ProcessInfo.processInfo.environment["RIDE_ROOT"] { return URL(filePath: path) }
        #endif
        return URL.applicationSupportDirectory
    }

    static var poseEstimator: any PoseEstimator {
        #if DEBUG
        if let path = ProcessInfo.processInfo.environment["RIDE_POSES"] {
            return RecordedPoseEstimator(file: URL(filePath: path))
        }
        #endif
        return VisionPoseEstimator()
    }

    static var appearance: ColorScheme? {
        #if DEBUG
        if ProcessInfo.processInfo.environment["RIDE_DARK"] != nil { return .dark }
        #endif
        return nil
    }

    /// Skips the photo picker.
    static var fixedVideo: URL? {
        #if DEBUG
        return ProcessInfo.processInfo.environment["RIDE_VIDEO"].map { URL(filePath: $0) }
        #else
        return nil
        #endif
    }
}

#if DEBUG
/// Plays back saved joints at about the speed of Apple Vision.
private struct RecordedPoseEstimator: PoseEstimator {
    let track: PoseTrack

    init(file: URL) {
        track = try! JSONDecoder().decode(PoseTrack.self, from: Data(contentsOf: file))
    }

    func people(in frame: VideoFrame) -> [DetectedPose] {
        Thread.sleep(forTimeInterval: 0.01)
        return [DetectedPose(joints: track.joints(at: frame.time))].compactMap { $0 }
    }
}
#endif
