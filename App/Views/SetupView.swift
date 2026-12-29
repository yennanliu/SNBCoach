import RideAnalysis
import SwiftUI

struct SetupView: View {
    @Bindable var setup: RideSetup
    let start: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                picture
                Text("點一下可以換人")
                    .font(.subheadline)
                    .foregroundStyle(Color.quiet)
                    .opacity(setup.people.count > 1 ? 1 : 0)
                    .accessibilityHidden(setup.people.count < 2)
                TrimBar(setup: setup)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                if let reason {
                    Text(reason).font(.subheadline).foregroundStyle(Color.quiet)
                }
                MainButton(title: "開始分析", action: start)
                    .disabled(setup.blocker != nil)
                    .accessibilityHint(reason.map { Text($0) } ?? Text(verbatim: ""))
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(Color(.systemBackground))
        }
        .navigationTitle("要分析誰？")
    }

    private var reason: LocalizedStringKey? {
        switch setup.blocker {
        case .videoTooShort: "影片太短，請換一支 5 秒以上的影片"
        case .looking: "正在找滑行者…"
        case .cannotLook: "這台裝置無法分析這支影片，請換一支試試"
        case .nobodyFound: "這一段找不到人，請移動下方的範圍"
        case .noRider: "請點選要分析的人"
        case nil: nil
        }
    }

    private var picture: some View {
        Color.black
            .aspectRatio(max(setup.video.size.width / setup.video.size.height, 0.72), contentMode: .fit)
            .overlay {
                if let picture = setup.picture {
                    Image(decorative: picture, scale: 1)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .overlay { people }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private var people: some View {
        GeometryReader { space in
            let scale = space.size.width / setup.video.size.width
            ForEach(Array(setup.people.enumerated()), id: \.offset) { index, person in
                let isChosen = person == setup.rider
                let margin = person.box.length * 0.14
                Button {
                    setup.choose(person)
                } label: {
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(isChosen ? Color.skeleton : .white.opacity(0.7), lineWidth: isChosen ? 4 : 2)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .frame(
                    width: max((person.box.width + margin * 2) * scale, 44),
                    height: max((person.box.height + margin * 2) * scale, 44)
                )
                .position(x: person.box.center.x * scale, y: person.box.center.y * scale)
                .accessibilityLabel("滑行者 \(index + 1)")
                .accessibilityAddTraits(isChosen ? .isSelected : [])
            }
        }
        .opacity(setup.isLooking ? 0 : 1)
    }
}

private struct TrimBar: View {
    let setup: RideSetup
    @State private var dragOrigin: ClosedRange<TimeInterval>?
    private let handleWidth = 18.0
    private let height = 56.0

    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { space in
                let width = space.size.width - handleWidth * 2
                let perSecond = width / setup.video.duration
                let left = handleWidth + setup.range.lowerBound * perSecond
                let right = handleWidth + setup.range.upperBound * perSecond
                ZStack(alignment: .topLeading) {
                    strip.padding(.horizontal, handleWidth)
                    Rectangle().fill(.black.opacity(0.55)).frame(width: max(left - handleWidth, 0)).offset(x: handleWidth)
                    Rectangle().fill(.black.opacity(0.55)).frame(width: max(space.size.width - handleWidth - right, 0)).offset(x: right)
                    Rectangle()
                        .strokeBorder(Color.skeleton, lineWidth: 3)
                        .contentShape(Rectangle())
                        .frame(width: max(right - left, 4))
                        .offset(x: left)
                        .gesture(drag(perSecond) { origin, shift in setup.moveRange(to: origin.lowerBound + shift) })
                        .accessibilityHidden(true)
                    handle("chevron.compact.left", label: "開始時間", value: setup.range.lowerBound) { setup.moveStart(to: $0) }
                        .offset(x: left - handleWidth)
                        .gesture(drag(perSecond) { origin, shift in setup.moveStart(to: origin.lowerBound + shift) })
                    handle("chevron.compact.right", label: "結束時間", value: setup.range.upperBound) { setup.moveEnd(to: $0) }
                        .offset(x: right)
                        .gesture(drag(perSecond) { origin, shift in setup.moveEnd(to: origin.upperBound + shift) })
                }
            }
            .frame(height: height)
            let start = setup.range.lowerBound.rounded(), end = setup.range.upperBound.rounded()
            Text("\(clock(start)) – \(clock(end))，共 \(Int(end - start)) 秒")
                .font(.footnote)
                .monospacedDigit()
                .foregroundStyle(Color.quiet)
        }
    }

    private var strip: some View {
        HStack(spacing: 0) {
            ForEach(Array(setup.thumbnails.enumerated()), id: \.offset) { _, image in
                Color.clear
                    .overlay { Image(decorative: image, scale: 1).resizable().scaledToFill() }
                    .clipped()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.secondarySystemFill))
    }

    private func handle(
        _ symbol: String, label: LocalizedStringKey, value: TimeInterval, move: @escaping (TimeInterval) -> Void
    ) -> some View {
        Image(systemName: symbol)
            .font(.title3.bold())
            .foregroundStyle(.black)
            .frame(width: handleWidth, height: height)
            .background(Color.skeleton, in: RoundedRectangle(cornerRadius: 5))
            .contentShape(Rectangle().inset(by: -14))
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityValue(clock(value.rounded()))
            .accessibilityAdjustableAction { direction in
                move(value + (direction == .increment ? 1 : -1))
                setup.findPeople()
            }
    }

    private func drag(
        _ perSecond: Double, change: @escaping (ClosedRange<TimeInterval>, TimeInterval) -> Void
    ) -> some Gesture {
        DragGesture(minimumDistance: 2, coordinateSpace: .global)
            .onChanged { value in
                let origin = dragOrigin ?? setup.range
                dragOrigin = origin
                change(origin, value.translation.width / perSecond)
            }
            .onEnded { _ in
                dragOrigin = nil
                setup.findPeople()
            }
    }
}
