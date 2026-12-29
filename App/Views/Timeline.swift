import RideAnalysis
import SwiftUI

/// The clip from start to end, with a coloured range for each moment. Overlapping ranges get their own row.
struct Timeline: View {
    let moments: [Moment]
    let duration: TimeInterval
    let time: TimeInterval
    let selected: Moment?
    let select: (Moment) -> Void
    let scrub: (TimeInterval) -> Void
    private let rowHeight = 44.0

    private var rows: [[Moment]] {
        var rows: [[Moment]] = []
        for moment in moments {
            if let row = rows.firstIndex(where: { $0.allSatisfy { $0.end < moment.start || $0.start > moment.end } }) {
                rows[row].append(moment)
            } else {
                rows.append([moment])
            }
        }
        return rows.isEmpty ? [[]] : rows
    }

    var body: some View {
        VStack(spacing: 2) {
            GeometryReader { space in
                let perSecond = space.size.width / max(duration, 0.1)
                ZStack(alignment: .topLeading) {
                    VStack(spacing: 0) {
                        ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                            self.row(row, perSecond: perSecond)
                        }
                    }
                    Capsule()
                        .fill(Color.primary)
                        .frame(width: 3)
                        .offset(x: min(time * perSecond, space.size.width) - 1.5)
                        .allowsHitTesting(false)
                }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 4).onChanged { value in
                    scrub(min(max(value.location.x / perSecond, 0), duration))
                })
            }
            .frame(height: rowHeight * Double(rows.count))
            HStack {
                Text(clock(time))
                Spacer()
                Text(clock(duration))
            }
            .font(.caption)
            .monospacedDigit()
            .foregroundStyle(Color.quiet)
            .frame(minHeight: 44, alignment: .top)
            .contentShape(.accessibility, Rectangle())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("播放位置")
            .accessibilityValue(clock(time))
            .accessibilityAdjustableAction { direction in
                scrub(min(max(time + (direction == .increment ? 1 : -1), 0), duration))
            }
        }
    }

    private func row(_ moments: [Moment], perSecond: Double) -> some View {
        ZStack(alignment: .leading) {
            Capsule().fill(Color(.tertiarySystemFill)).frame(height: 8)
            ForEach(moments, id: \.self) { moment in
                Button { select(moment) } label: {
                    Capsule()
                        .fill(moment.color)
                        .frame(height: moment == selected ? 14 : 8)
                        .overlay { MomentBadge(moment: moment).dynamicTypeSize(.large) }
                        .frame(maxHeight: .infinity)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .frame(width: max((moment.end - moment.start) * perSecond, 24))
                .offset(x: moment.start * perSecond)
                .accessibilityLabel(label(for: moment))
                .accessibilityHint("以慢動作播放這一段")
                .accessibilityIdentifier("range")
            }
        }
        .frame(height: rowHeight)
    }

    private func label(for moment: Moment) -> Text {
        let times = "\(clock(moment.start))–\(clock(moment.end))"
        return moment.rule.isStrength
            ? Text("滑得好，\(moment.rule.label)，\(times)")
            : Text("可以調整 \(moment.number)，\(moment.rule.label)，\(times)")
    }
}
