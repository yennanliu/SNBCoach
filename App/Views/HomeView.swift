import PhotosUI
import RideAnalysis
import SwiftData
import SwiftUI

struct HomeView: View {
    @Environment(RideStore.self) private var store
    @Query(sort: \Ride.createdAt, order: .reverse) private var rides: [Ride]
    @State private var isPicking = false
    @State private var picked: PhotosPickerItem?
    @State private var flow: RideFlow?
    @State private var pickAgain = false
    @State private var path: [Ride] = []

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if rides.isEmpty { welcome } else { list }
            }
            .navigationTitle("滑行分析")
            .safeAreaInset(edge: .bottom) {
                MainButton(title: "分析一段滑行", action: pick)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(Color(.systemBackground))
            }
            .navigationDestination(for: Ride.self) { ride in
                ResultView(ride: ride) { path = [] }
            }
        }
        .photosPicker(isPresented: $isPicking, selection: $picked, matching: .videos, preferredItemEncoding: .current)
        .onChange(of: picked) { _, item in
            guard let item else { return }
            picked = nil
            flow = RideFlow(source: .picked(item), store: store)
        }
        .fullScreenCover(
            item: $flow,
            onDismiss: {
                if pickAgain { pick() }
                pickAgain = false
            }
        ) { flow in
            RideFlowView(flow: flow) { again in
                pickAgain = again
                self.flow = nil
            }
        }
    }

    private func pick() {
        if let video = AppSetup.fixedVideo {
            flow = RideFlow(source: .file(video), store: store)
        } else {
            isPicking = true
        }
    }

    private var welcome: some View {
        ScrollView {
            VStack(spacing: 20) {
                SampleView()
                    .clipShape(RoundedRectangle(cornerRadius: 20))
                Text("選一段滑行影片，看看哪裡可以更好")
                    .font(.title3.weight(.semibold))
                    .multilineTextAlignment(.center)
            }
            .padding(20)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private var list: some View {
        List {
            ForEach(rides) { ride in
                NavigationLink(value: ride) { RideRow(ride: ride) }
            }
            .onDelete { offsets in
                for ride in offsets.map({ rides[$0] }) { store.delete(ride) }
            }
        }
        .listStyle(.plain)
    }
}

private struct RideRow: View {
    let ride: Ride
    @Environment(RideStore.self) private var store
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout =
            typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10)) : AnyLayout(HStackLayout(spacing: 14))
        layout {
            thumbnail
            VStack(alignment: .leading, spacing: 4) {
                Text(summary).font(.headline)
                Text(ride.createdAt, format: .dateTime.year().month().day().hour().minute())
                    .font(.subheadline)
                    .foregroundStyle(Color.quiet)
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("ride")
    }

    private var summary: String {
        if let finding = ride.findings.first { return Advice.text(for: finding).title }
        if let strength = ride.strengths.first { return Advice.text(for: strength).title }
        return String(localized: "沒有明顯需要調整的地方")
    }

    private var thumbnail: some View {
        Color(.secondarySystemFill)
            .frame(width: 96, height: 64)
            .overlay {
                if let image = UIImage(contentsOfFile: store.files(for: ride).thumbnail.path) {
                    Image(uiImage: image).resizable().scaledToFill()
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .accessibilityHidden(true)
    }
}
