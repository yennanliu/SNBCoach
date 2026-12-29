import AVFoundation
import RideAnalysis

public extension SyntheticRide {
    /// Draws the rider at 30 frames per second.
    func write(to url: URL, metadata: [AVMetadataItem] = [], silentAudio: Bool = false) async throws {
        let size = CGSize(width: width, height: height)
        let writer = try FrameWriter(url: url, size: size, metadata: metadata, silentAudio: silentAudio)
        for index in 0..<Int(seconds * 30) {
            let time = Double(index) / 30
            try writer.write(at: time) { context in
                context.setFillColor(CGColor(red: 0.62, green: 0.75, blue: 0.88, alpha: 1))
                context.fill(CGRect(origin: .zero, size: size))
                context.setFillColor(CGColor(red: 0.94, green: 0.96, blue: 0.98, alpha: 1))
                context.fill(CGRect(x: 0, y: 0, width: size.width, height: size.height * 0.45))
                Self.drawBody(joints(at: time), height: size.height, in: context)
            }
        }
        try await writer.finish()
    }


    private static func drawBody(_ joints: Joints, height: Double, in context: CGContext) {
        func point(_ joint: Joint) -> CGPoint { CGPoint(x: joints[joint]!.position.x, y: height - joints[joint]!.position.y) }
        context.setLineCap(.round)
        context.setLineJoin(.round)
        for bone in Skeleton.bones where bone.limb != .head {
            let isLeg = Limb.allCases.suffix(4).contains(bone.limb)
            context.setStrokeColor(isLeg ? CGColor(gray: 0.2, alpha: 1) : CGColor(red: 0.13, green: 0.35, blue: 0.5, alpha: 1))
            context.setLineWidth(isLeg ? 30 : 34)
            context.strokeLineSegments(between: [point(bone.from), point(bone.to)])
        }
        context.setFillColor(CGColor(gray: 0.12, alpha: 1))
        let head = point(.nose)
        context.fillEllipse(in: CGRect(x: head.x - 27, y: head.y - 22, width: 54, height: 58))
        let feet = CGPoint(
            x: (point(.leftAnkle).x + point(.rightAnkle).x) / 2, y: (point(.leftAnkle).y + point(.rightAnkle).y) / 2 - 22
        )
        context.setStrokeColor(CGColor(red: 0.75, green: 0.3, blue: 0.15, alpha: 1))
        context.setLineWidth(10)
        context.strokeLineSegments(between: [CGPoint(x: feet.x - 90, y: feet.y - 6), CGPoint(x: feet.x + 90, y: feet.y + 6)])
    }
}
