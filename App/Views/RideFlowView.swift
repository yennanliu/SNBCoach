import RideAnalysis
import SwiftUI

/// Shows the current step of one analysis.
struct RideFlowView: View {
    let flow: RideFlow
    /// Passes true to pick another video straight away.
    let close: (_ pickAgain: Bool) -> Void
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        NavigationStack {
            content
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        if case .result = flow.step {
                            Button("完成") { finish() }
                        } else {
                            Button("取消") { finish() }
                        }
                    }
                }
        }
        .onChange(of: scenePhase) { _, phase in flow.appMoved(to: phase) }
        .onChange(of: isWorking, initial: true) { _, working in UIApplication.shared.isIdleTimerDisabled = working }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    @ViewBuilder private var content: some View {
        switch flow.step {
        case .loading(let progress): LoadingView(progress: progress)
        case .setup(let setup): SetupView(setup: setup, start: flow.start)
        case .analysing(let preview): AnalysingView(preview: preview)
        case .result(let ride): ResultView(ride: ride, onDelete: finish)
        case .problem(let problem): ProblemView(problem: problem) { finish(pickAgain: true) }
        }
    }

    private var isWorking: Bool {
        if case .analysing = flow.step { true } else { false }
    }

    private func finish() { finish(pickAgain: false) }

    private func finish(pickAgain: Bool) {
        flow.close()
        close(pickAgain)
    }
}

private struct LoadingView: View {
    let progress: Progress?

    var body: some View {
        VStack(spacing: 16) {
            if let progress {
                ProgressView(progress).labelsHidden().frame(maxWidth: 220)
            } else {
                ProgressView()
            }
            Text("正在載入影片").foregroundStyle(Color.quiet)
        }
        .padding(40)
    }
}

struct AnalysingView: View {
    let preview: RideFlow.Preview?

    var body: some View {
        VStack(spacing: 24) {
            Spacer(minLength: 0)
            if let preview {
                Image(decorative: preview.image, scale: 1)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .overlay { SkeletonView(joints: preview.joints, pictureSize: preview.size) }
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            } else {
                ProgressView().controlSize(.large)
            }
            VStack(spacing: 12) {
                ProgressView(value: min(preview?.share ?? 0, 1))
                    .accessibilityLabel("分析進度")
                Text("正在看你的動作").font(.headline)
            }
            .padding(.horizontal, 20)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .accessibilityIdentifier("analysing")
    }
}

struct ProblemView: View {
    let problem: Problem
    let pickAnother: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Image(systemName: problem.symbol)
                    .font(.system(size: 52))
                    .foregroundStyle(Color.quiet)
                    .padding(.bottom, 8)
                    .accessibilityHidden(true)
                Text(problem.title).font(.title2.bold())
                Text(problem.tip).foregroundStyle(Color.quiet)
            }
            .multilineTextAlignment(.center)
            .padding(32)
            .frame(maxWidth: .infinity)
            .containerRelativeFrame(.vertical, alignment: .center) { height, _ in height * 0.8 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaInset(edge: .bottom) {
            MainButton(title: "換一支影片", action: pickAnother).padding(20)
        }
    }
}
