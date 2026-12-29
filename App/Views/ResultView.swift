import RideAnalysis
import SwiftUI

struct ResultView: View {
    let ride: Ride
    let onDelete: () -> Void
    @Environment(RideStore.self) private var store
    @State private var player: RidePlayer?
    @State private var track: PoseTrack?
    @State private var selected: Moment?
    @State private var confirmsDelete = false

    /// A copy, because this screen is still visible for a moment after the ride is deleted.
    @State private var moments: [Moment] = []

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                if let player, let track {
                    Playback(player: player, track: track, moments: moments, selected: $selected)
                } else {
                    Color.black.aspectRatio(16 / 9, contentMode: .fit)
                }
                cards
                Text("自動產生的建議，不能取代合格教練的現場指導")
                    .font(.footnote)
                    .foregroundStyle(Color.quiet)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)
            }
        }
        .navigationTitle("分析結果")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu("更多", systemImage: "ellipsis") {
                    Button("刪除", systemImage: "trash", role: .destructive) { confirmsDelete = true }
                }
            }
        }
        .alert("刪除這次分析？", isPresented: $confirmsDelete) {
            Button("刪除", role: .destructive) {
                player?.disappear()
                onDelete()
                store.delete(ride)
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("影片和分析結果會從這個 App 移除。「照片」裡的原始影片不受影響。")
        }
        .onAppear(perform: load)
        .onDisappear { player?.disappear() }
        .onChange(of: selected) { _, moment in
            guard let moment, let player, !player.isPlaying else { return }
            player.show(moment.peak)
        }
    }

    private func load() {
        let files = store.files(for: ride)
        moments = ride.findings + ride.strengths
        if track == nil {
            track = (try? Data(contentsOf: files.poses)).flatMap { try? JSONDecoder().decode(PoseTrack.self, from: $0) }
        }
        let player = player ?? RidePlayer(url: files.clip)
        self.player = player
        player.appear(duration: track?.duration ?? 0)
        selected = selected ?? moments.first
        if let selected { player.show(selected.peak) }
    }

    @ViewBuilder private var cards: some View {
        if moments.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("沒有明顯需要調整的地方").font(.title3.bold())
                Text("換個角度，或靠近一點再拍一段，可能會看得更清楚。").foregroundStyle(Color.quiet)
            }
            .cardBackground()
            .padding(.horizontal, 16)
        } else {
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(moments, id: \.self) { moment in
                        MomentCard(moment: moment)
                            .containerRelativeFrame(.horizontal)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollIndicators(.hidden)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $selected)
            .contentMargins(.horizontal, 16, for: .scrollContent)
            if moments.count > 1 {
                HStack(spacing: 7) {
                    ForEach(moments, id: \.self) { moment in
                        Circle()
                            .fill(moment == selected ? Color.primary : Color(.tertiaryLabel))
                            .frame(width: 7, height: 7)
                    }
                }
                .accessibilityHidden(true)
            }
        }
    }
}

/// The video, its controls and the timeline. Only this part redraws while the clip plays,
/// because redrawing the whole screen stops the menu and the alert from opening.
private struct Playback: View {
    let player: RidePlayer
    let track: PoseTrack
    let moments: [Moment]
    @Binding var selected: Moment?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsSkeleton = true

    var body: some View {
        video
        controls
        Timeline(moments: moments, duration: track.duration, time: player.time, selected: selected) { moment in
            selected = moment
            player.replay(moment.start...moment.end)
        } scrub: {
            player.show($0)
        }
        .padding(.horizontal, 16)
    }

    private func current(at time: TimeInterval) -> Moment? {
        let active = moments.filter { ($0.start...$0.end).contains(time) }
        return active.first { $0 == selected } ?? active.first
    }

    private var video: some View {
        let picture = CGSize(width: track.width, height: track.height)
        let moment = current(at: player.time)
        let joints = track.joints(at: player.time)
        let spot = moment.flatMap { joints.badgePosition(for: $0.limbs) }
        // Keeps the caption away from the limbs it describes.
        let captionEdge: Alignment = (spot?.y ?? 0) > picture.height * 0.45 ? .topLeading : .bottomLeading
        return PlayerSurface(player: player.player)
            .aspectRatio(picture.width / picture.height, contentMode: .fit)
            .overlay {
                if showsSkeleton, player.hasPicture {
                    SkeletonView(
                        joints: joints, pictureSize: picture, marked: moment?.limbs ?? [],
                        strength: moment.map { fade($0, at: player.time) } ?? 0, color: moment?.color ?? .adjust
                    )
                    if let moment, let spot {
                        GeometryReader { space in
                            let scale = space.size.width / picture.width
                            MomentBadge(moment: moment)
                                .dynamicTypeSize(.large)
                                .position(x: min(spot.x * scale + 28, space.size.width - 20), y: spot.y * scale)
                        }
                    }
                }
            }
            .overlay(alignment: captionEdge) {
                if let moment { MomentCaption(moment: moment).padding(10) }
            }
            .frame(maxHeight: 460)
            .frame(maxWidth: .infinity)
            .background(.black)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(
                moment.map { Text("影片，\(clock(player.time))，\(Advice.text(for: $0).title)") } ?? Text("影片，\(clock(player.time))")
            )
            .accessibilityIdentifier("video")
    }

    private func fade(_ moment: Moment, at time: TimeInterval) -> Double {
        if reduceMotion || !player.isPlaying { return 1 }
        return min(max(min(time - moment.start, moment.end - time) / 0.2, 0), 1)
    }

    private var controls: some View {
        HStack {
            Toggle(isOn: $showsSkeleton) { Label("骨架", systemImage: "figure.snowboarding") }
                .toggleStyle(.button)
                .tint(.primary)
            Spacer()
            Button {
                player.isPlaying ? player.pause() : player.play()
            } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.title2)
                    .frame(width: 60, height: 48)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(player.isPlaying ? "暫停" : "播放")
            Spacer()
            Button {
                player.isSlow.toggle()
            } label: {
                Text(verbatim: player.isSlow ? "0.5×" : "1×").monospacedDigit().frame(minWidth: 40)
            }
            .buttonStyle(.bordered)
            .tint(.primary)
            .accessibilityLabel("播放速度")
            .accessibilityValue(player.isSlow ? "0.5 倍" : "1 倍")
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .padding(.horizontal, 16)
    }
}

private struct MomentCard: View {
    let moment: Moment

    var body: some View {
        let advice = Advice.text(for: moment)
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                MomentBadge(moment: moment)
                Text(advice.title).font(.title3.bold())
            }
            Text(advice.reason).foregroundStyle(Color.quiet)
            if let drill = advice.drill(for: moment) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("下一趟試試").font(.subheadline.bold())
                    Text(drill)
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .cardBackground()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("card")
    }
}

private extension View {
    func cardBackground() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20))
    }
}

private extension PoseTrack {
    var duration: TimeInterval { frames.last?.time ?? 0 }
}
