import RideAnalysis
import SwiftUI

/// A drawn stand-in for the sample result. Replace it with our own footage and a real result.
/// The rider starts with straight legs, marked red, then sinks lower and the mark disappears.
struct SampleView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let size = CGSize(width: 1280, height: 1360)
    private let loop = 6.0

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { context in
            scene(at: reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: loop))
        }
        .aspectRatio(size.width / size.height, contentMode: .fit)
        .overlay(alignment: .topTrailing) {
            Text("示意圖")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(.black.opacity(0.55), in: Capsule())
                .padding(12)
                .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("示意圖：滑行者身上畫出骨架，太直的腿標成紅色，並提示再蹲低一點")
        .accessibilityIdentifier("sample")
    }

    /// 0 is standing tall and 1 is low. Holds each pose, and moves slowly between them.
    private func depth(at time: TimeInterval) -> Double {
        let ramp = min(max(min((time - 2.6) / 0.9, (loop - time) / 0.6), 0), 1)
        return ramp * ramp * (3 - 2 * ramp)
    }

    private func scene(at time: TimeInterval) -> some View {
        let depth = depth(at: time)
        let joints = Self.upright.moved(toward: Self.low, by: depth)
        let mark = max(1 - depth * 2, 0)
        return ZStack {
            Canvas { context, space in
                context.scaleBy(x: space.width / size.width, y: space.width / size.width)
                drawSlope(context)
                drawRider(context, joints)
            }
            SkeletonView(joints: joints, pictureSize: size, marked: mark > 0 ? Rule.legsTooStraight.limbs : [], strength: mark)
        }
        .overlay(alignment: .bottomLeading) {
            HStack(spacing: 8) {
                Text(verbatim: "1")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(width: 24, height: 24)
                    .background(Color.adjust, in: Circle())
                Text("0:04").bold().monospacedDigit()
                Text("再蹲低一點")
            }
            .font(.subheadline)
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.black.opacity(0.72), in: RoundedRectangle(cornerRadius: 12))
            .padding(12)
            .opacity(mark)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
    }

    private func drawSlope(_ context: GraphicsContext) {
        let whole = CGRect(origin: .zero, size: size)
        context.fill(Path(whole), with: .linearGradient(
            Gradient(colors: [Color(red: 0.23, green: 0.47, blue: 0.72), Color(red: 0.66, green: 0.82, blue: 0.93)]),
            startPoint: .zero, endPoint: CGPoint(x: 0, y: 900)
        ))
        func shape(_ points: [(Double, Double)], _ color: Color) {
            var path = Path()
            path.addLines(points.map { CGPoint(x: $0.0, y: $0.1 * 1.6) })
            path.closeSubpath()
            context.fill(path, with: .color(color))
        }
        shape([(0, 430), (210, 210), (330, 320), (520, 130), (760, 360), (900, 250), (1280, 470), (1280, 860), (0, 860)],
              Color(red: 0.55, green: 0.68, blue: 0.8))
        shape([(520, 130), (610, 217), (560, 235), (520, 205), (470, 240), (425, 225)], .white.opacity(0.9))
        shape([(210, 210), (262, 257), (215, 262), (165, 257)], .white.opacity(0.9))
        shape([(0, 480), (1280, 330), (1280, 860), (0, 860)], Color(red: 0.94, green: 0.96, blue: 0.98))
        var tracks = Path()
        for shift in [0.0, 44] {
            tracks.move(to: CGPoint(x: 1280, y: 700 + shift))
            tracks.addCurve(
                to: CGPoint(x: 760, y: 1190 + shift),
                control1: CGPoint(x: 1030, y: 730 + shift), control2: CGPoint(x: 1090, y: 1170 + shift)
            )
        }
        context.stroke(tracks, with: .color(Color(red: 0.76, green: 0.83, blue: 0.9)), lineWidth: 11)
    }

    private func drawRider(_ context: GraphicsContext, _ joints: Joints) {
        func point(_ joint: Joint) -> CGPoint { CGPoint(x: joints[joint]!.position.x, y: joints[joint]!.position.y) }
        func line(_ joints: [Joint], _ width: Double, _ color: Color) {
            var path = Path()
            path.addLines(joints.map(point))
            context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
        }
        let left = point(.leftAnkle), right = point(.rightAnkle)
        let dx = (left.x - right.x) * 0.55, dy = (left.y - right.y) * 0.55 - 14
        var board = Path()
        board.move(to: CGPoint(x: right.x - dx - 28, y: right.y - dy + 40))
        board.addLine(to: CGPoint(x: left.x + dx + 28, y: left.y + dy + 40))
        context.stroke(board, with: .color(Color(red: 0.95, green: 0.45, blue: 0.2)), style: StrokeStyle(lineWidth: 28, lineCap: .round))

        let trousers = Color(red: 0.2, green: 0.23, blue: 0.3), jacket = Color(red: 0.09, green: 0.36, blue: 0.5)
        line([.rightHip, .rightKnee, .rightAnkle], 86, trousers)
        line([.leftHip, .leftKnee, .leftAnkle], 86, trousers)
        line([.rightShoulder, .rightElbow, .rightWrist], 60, jacket)
        line([.leftShoulder, .leftElbow, .leftWrist], 60, jacket)
        var body = Path()
        body.addLines([.leftShoulder, .rightShoulder, .rightHip, .leftHip].map(point))
        body.closeSubpath()
        context.fill(body, with: .color(jacket))
        context.stroke(body, with: .color(jacket), style: StrokeStyle(lineWidth: 80, lineJoin: .round))
        let head = point(.nose)
        context.fill(Path(ellipseIn: CGRect(x: head.x - 66, y: head.y - 74, width: 132, height: 136)), with: .color(trousers))
        context.fill(
            Path(roundedRect: CGRect(x: head.x - 10, y: head.y - 26, width: 78, height: 42), cornerRadius: 19),
            with: .color(Color(red: 1, green: 0.62, blue: 0.2))
        )
    }

    private static func joints(_ points: [Joint: (Double, Double)]) -> Joints {
        points.mapValues { JointPoint(position: Point(x: $0.0, y: $0.1), confidence: 1) }
    }

    static let upright: Joints = joints([
        .neck: (535, 507),
        .nose: (542, 426),
        .leftAnkle: (726, 1111),
        .leftKnee: (668, 924),
        .leftHip: (594, 742),
        .leftShoulder: (603, 509),
        .leftElbow: (706, 572),
        .leftWrist: (815, 594),
        .rightAnkle: (554, 1149),
        .rightKnee: (540, 953),
        .rightHip: (510, 761),
        .rightShoulder: (468, 540),
        .rightElbow: (421, 638),
        .rightWrist: (388, 692),
    ])

    static let low: Joints = joints([
        .neck: (558, 598),
        .nose: (575, 523),
        .leftAnkle: (724, 1104),
        .leftKnee: (724, 939),
        .leftHip: (589, 815),
        .leftShoulder: (624, 596),
        .leftElbow: (715, 647),
        .leftWrist: (817, 659),
        .rightAnkle: (556, 1156),
        .rightKnee: (598, 978),
        .rightHip: (505, 841),
        .rightShoulder: (491, 636),
        .rightElbow: (435, 733),
        .rightWrist: (397, 787),
    ])
}

private extension Joints {
    func moved(toward other: Joints, by share: Double) -> Joints {
        merging(other) { from, to in
            JointPoint(
                position: Point(
                    x: from.position.x + (to.position.x - from.position.x) * share,
                    y: from.position.y + (to.position.y - from.position.y) * share
                ),
                confidence: 1
            )
        }
    }
}
