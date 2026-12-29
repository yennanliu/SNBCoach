import AVFoundation
import CoreImage
import RideAnalysis
import RideFixtures
import RideVideo

enum VideoPainter {
    static func annotate(_ clip: VideoFile, with result: RideResult, to url: URL) async throws {
        let writer = try FrameWriter(url: url, size: clip.size)
        try await clip.readFrames(in: 0...clip.duration, framesPerSecond: 30) { frame in
            try writer.write(at: frame.time) { context in
                let image = CIImage(cvPixelBuffer: frame.image).oriented(frame.orientation)
                if let picture = writer.renderer.createCGImage(image, from: image.extent) {
                    context.draw(picture, in: CGRect(origin: .zero, size: clip.size))
                }
                let active = result.findings.filter { ($0.start...$0.end).contains(frame.time) }
                drawSkeleton(
                    result.track.joints(at: frame.time), red: Set(active.flatMap(\.limbs)),
                    height: clip.size.height, in: context
                )
            }
        }
        try await writer.finish()
    }

    private static func drawSkeleton(_ joints: Joints, red: Set<Limb>, height: Double, in context: CGContext) {
        let width = max(height / 180, 3)
        context.setLineCap(.round)
        context.setLineWidth(width)
        for bone in Skeleton.bones {
            guard let from = joints[bone.from]?.position, let to = joints[bone.to]?.position else { continue }
            context.setStrokeColor(
                red.contains(bone.limb)
                    ? CGColor(red: 0.9, green: 0.1, blue: 0.2, alpha: 1)
                    : CGColor(red: 1, green: 0.8, blue: 0, alpha: 1))
            context.strokeLineSegments(between: [CGPoint(x: from.x, y: height - from.y), CGPoint(x: to.x, y: height - to.y)])
        }
    }
}
