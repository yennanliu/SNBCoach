import AVFoundation
import RideAnalysis

public enum VideoError: Error {
    case unreadable
}

public struct RiderMark: Hashable, Sendable {
    public var box: Box
    public var time: TimeInterval

    public init(box: Box, time: TimeInterval) {
        self.box = box
        self.time = time
    }
}

/// A local video file. Times are in seconds from its start.
public struct VideoFile: Sendable {
    public let url: URL
    public let duration: TimeInterval
    /// Size of the upright picture.
    public let size: CGSize
    private let orientation: CGImagePropertyOrientation

    public init(url: URL) async throws {
        let asset = AVURLAsset(url: url)
        guard let track = try? await asset.loadTracks(withMediaType: .video).first else { throw VideoError.unreadable }
        let (natural, transform, range) = try await track.load(.naturalSize, .preferredTransform, .timeRange)
        self.url = url
        duration = range.end.seconds
        let upright = natural.applying(transform)
        size = CGSize(width: abs(upright.width), height: abs(upright.height))
        orientation = CGImagePropertyOrientation(transform)
        guard duration > 0, size.width > 0, size.height > 0 else { throw VideoError.unreadable }
    }

    /// Reads frames at up to `framesPerSecond`, with the times stored in the file.
    public func readFrames(
        in range: ClosedRange<TimeInterval>, framesPerSecond: Double, handle: (VideoFrame) throws -> Void
    ) async throws {
        let asset = AVURLAsset(url: url)
        guard let track = try await asset.loadTracks(withMediaType: .video).first,
            let reader = try? AVAssetReader(asset: asset)
        else { throw VideoError.unreadable }
        let output = AVAssetReaderTrackOutput(
            track: track,
            outputSettings: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange
            ])
        output.alwaysCopiesSampleData = false
        reader.timeRange = CMTimeRange(
            start: CMTime(seconds: range.lowerBound, preferredTimescale: 60_000),
            end: CMTime(seconds: range.upperBound, preferredTimescale: 60_000)
        )
        reader.add(output)
        guard reader.startReading() else { throw VideoError.unreadable }
        defer { reader.cancelReading() }

        let interval = 1 / framesPerSecond
        var due = range.lowerBound
        while let sample = output.copyNextSampleBuffer() {
            try Task.checkCancellation()
            let time = CMSampleBufferGetPresentationTimeStamp(sample).seconds
            guard time >= due - 0.001, let image = CMSampleBufferGetImageBuffer(sample) else { continue }
            due = max(due + interval, time)
            try autoreleasepool {
                try handle(VideoFrame(image: image, orientation: orientation, size: size, time: time))
            }
        }
        guard reader.status != .failed else { throw reader.error ?? VideoError.unreadable }
    }

    public func image(at time: TimeInterval, maxPixels: CGFloat = 1280) async throws -> CGImage {
        let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = CMTime(seconds: 0.1, preferredTimescale: 600)
        generator.maximumSize = CGSize(width: maxPixels, height: maxPixels)
        return try await generator.image(at: CMTime(seconds: time, preferredTimescale: 60_000)).image
    }

    /// Writes the chosen part to a new file with only the picture: no sound, no location, no other metadata.
    public func export(_ range: ClosedRange<TimeInterval>, to output: URL) async throws {
        let asset = AVURLAsset(url: url)
        let composition = AVMutableComposition()
        guard let source = try await asset.loadTracks(withMediaType: .video).first,
            let target = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid)
        else { throw VideoError.unreadable }
        let whole = try await source.load(.timeRange)
        let chosen = CMTimeRange(
            start: CMTime(seconds: range.lowerBound, preferredTimescale: 60_000),
            end: CMTime(seconds: range.upperBound, preferredTimescale: 60_000)
        ).intersection(whole)
        try target.insertTimeRange(chosen, of: source, at: .zero)
        target.preferredTransform = try await source.load(.preferredTransform)

        guard let session = AVAssetExportSession(asset: composition, presetName: AVAssetExportPreset1920x1080) else {
            throw VideoError.unreadable
        }
        try? FileManager.default.removeItem(at: output)
        session.outputURL = output
        session.outputFileType = .mov
        session.metadata = []
        session.metadataItemFilter = .forSharing()
        await withTaskCancellationHandler {
            await session.export()
        } onCancel: {
            session.cancelExport()
        }
        try Task.checkCancellation()
        guard session.status == .completed else { throw session.error ?? VideoError.unreadable }
    }
}

extension CGImagePropertyOrientation {
    init(_ transform: CGAffineTransform) {
        switch (transform.a.rounded(), transform.b.rounded(), transform.c.rounded(), transform.d.rounded()) {
        case (0, 1, -1, 0): self = .right
        case (0, -1, 1, 0): self = .left
        case (-1, 0, 0, -1): self = .down
        case (-1, 0, 0, 1): self = .upMirrored
        case (1, 0, 0, -1): self = .downMirrored
        case (0, 1, 1, 0): self = .leftMirrored
        case (0, -1, -1, 0): self = .rightMirrored
        default: self = .up
        }
    }
}
