import RideAnalysis
import SwiftUI

/// Draws the joints on top of a picture that fills this view.
struct SkeletonView: View {
    let joints: Joints
    let pictureSize: CGSize
    var marked: [Limb] = []
    /// 0 is yellow and 1 is the full mark colour.
    var strength = 1.0
    var color = Color.adjust

    var body: some View {
        Canvas { context, size in
            let scale = size.width / pictureSize.width
            func place(_ joint: Joint) -> CGPoint? {
                joints[joint].map { CGPoint(x: $0.position.x * scale, y: $0.position.y * scale) }
            }
            let line = max(size.width / 130, 2.5)
            for isMarked in [false, true] {
                for bone in Skeleton.bones where marked.contains(bone.limb) == isMarked {
                    guard let from = place(bone.from), let to = place(bone.to) else { continue }
                    var path = Path()
                    path.move(to: from)
                    path.addLine(to: to)
                    var dots = Path()
                    for end in [from, to] {
                        dots.addEllipse(in: CGRect(x: end.x - line, y: end.y - line, width: line * 2, height: line * 2))
                    }
                    let width = isMarked ? line * (1 + 0.5 * strength) : line
                    context.stroke(path, with: .color(.skeleton), style: StrokeStyle(lineWidth: width, lineCap: .round))
                    context.fill(dots, with: .color(.skeleton))
                    if isMarked {
                        context.stroke(path, with: .color(color.opacity(strength)), style: StrokeStyle(lineWidth: width, lineCap: .round))
                        context.fill(dots, with: .color(color.opacity(strength)))
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension Joints {
    /// A point just beside the marked limbs, for the number badge.
    func badgePosition(for limbs: [Limb]) -> CGPoint? {
        let points = Skeleton.bones
            .filter { limbs.contains($0.limb) && $0.limb != .torso }
            .flatMap { [$0.from, $0.to] }
            .compactMap { self[$0]?.position }
        guard let right = points.map(\.x).max(), let top = points.map(\.y).min(), let bottom = points.map(\.y).max() else {
            return nil
        }
        return CGPoint(x: right, y: (top + bottom) / 2)
    }
}

/// The action, its number and its time, shown over the video.
struct MomentCaption: View {
    let moment: Moment

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            MomentBadge(moment: moment)
            Text(clock(moment.peak)).fontWeight(.bold).monospacedDigit()
            Text(Advice.text(for: moment).title)
        }
        .font(.subheadline)
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.black.opacity(0.72), in: RoundedRectangle(cornerRadius: 12))
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
    }
}
