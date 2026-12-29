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
        let joints = track.joints(at: frame.time)
        var people = [joints]
        // The time at which a second person leaves.
        if let leaves = ProcessInfo.processInfo.environment["RIDE_BYSTANDER"].flatMap(Double.init), frame.time < leaves {
            people.append(
                joints.mapValues { joint in
                    JointPoint(
                        position: Point(x: joint.position.x * 0.8 - 250, y: joint.position.y * 0.8 + 100), confidence: joint.confidence)
                })
        }
        return people.compactMap { DetectedPose(joints: $0) }
    }
}
#endif
