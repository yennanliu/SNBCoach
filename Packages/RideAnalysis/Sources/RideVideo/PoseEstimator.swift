import AVFoundation
import RideAnalysis
import Vision

public struct VideoFrame {
    public let image: CVPixelBuffer
    public let orientation: CGImagePropertyOrientation
    /// Size of the upright image in pixels.
    public let size: CGSize
    public let time: TimeInterval
}

/// Finds every person in a video frame. Swap the implementation to try another pose model.
public protocol PoseEstimator: Sendable {
    func people(in frame: VideoFrame) throws -> [DetectedPose]
}

public struct VisionPoseEstimator: PoseEstimator {
    public init() {}

    public func people(in frame: VideoFrame) throws -> [DetectedPose] {
        let request = VNDetectHumanBodyPoseRequest()
        try VNImageRequestHandler(cvPixelBuffer: frame.image, orientation: frame.orientation).perform([request])
        return (request.results ?? []).compactMap { person in
            guard let points = try? person.recognizedPoints(.all) else { return nil }
            let joints = Self.names.compactMapValues { name in
                points[name].flatMap { point in
                    point.confidence > 0
                        ? JointPoint(
                            position: Point(x: point.location.x * frame.size.width, y: (1 - point.location.y) * frame.size.height),
                            confidence: Double(point.confidence)
                        ) : nil
                }
            }
            return DetectedPose(joints: joints)
        }
    }

    private static let names: [RideAnalysis.Joint: VNHumanBodyPoseObservation.JointName] = [
        .nose: .nose, .neck: .neck,
        .leftShoulder: .leftShoulder, .rightShoulder: .rightShoulder,
        .leftElbow: .leftElbow, .rightElbow: .rightElbow,
        .leftWrist: .leftWrist, .rightWrist: .rightWrist,
        .leftHip: .leftHip, .rightHip: .rightHip,
        .leftKnee: .leftKnee, .rightKnee: .rightKnee,
        .leftAnkle: .leftAnkle, .rightAnkle: .rightAnkle,
    ]
}
