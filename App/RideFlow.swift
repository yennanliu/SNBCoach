import CoreImage
import Observation
import PhotosUI
import RideAnalysis
import RideVideo
import SwiftUI

enum Problem: Hashable {
    case refused(Refusal)
    case unreadable
    case failed
}

/// One analysis, from picking a video to its result.
@MainActor @Observable
final class RideFlow: Identifiable {
    enum Step {
        case loading(Progress?)
        case setup(RideSetup)
        case analysing(Preview?)
        case result(Ride)
        case problem(Problem)
    }

    struct Preview {
        let image: CGImage
        let size: CGSize
        let joints: Joints
        let share: Double
    }

    enum Source {
        case picked(PhotosPickerItem)
        case file(URL)
    }

    private(set) var step = Step.loading(nil)
    private let store: RideStore
    private let reader = RideReader(estimator: AppSetup.poseEstimator)
    private var draft: RideStore.Files?
    private var setup: RideSetup?
    private var work: Task<Void, Never>?
    private var isInterrupted = false

    init(source: Source, store: RideStore) {
        self.store = store
        work = Task { await load(source) }
    }

    private func load(_ source: Source) async {
        do {
            let draft = try store.makeDraft()
            self.draft = draft
            let url: URL
            switch source {
            case .file(let file): url = file
            case .picked(let item): url = try await copy(item, into: draft.folder)
            }
            let setup = RideSetup(video: try await VideoFile(url: url), reader: reader)
            self.setup = setup
            step = .setup(setup)
            await setup.prepare()
        } catch is CancellationError {
        } catch {
            step = .problem(.unreadable)
        }
    }

    private func copy(_ item: PhotosPickerItem, into folder: URL) async throws -> URL {
        let video: PickedVideo? = try await withCheckedThrowingContinuation { continuation in
            let progress = item.loadTransferable(type: PickedVideo.self) { continuation.resume(with: $0) }
            step = .loading(progress)
        }
        guard let video else { throw VideoError.unreadable }
        try Task.checkCancellation()
        let url = folder.appending(path: "original").appendingPathExtension(video.url.pathExtension)
        try FileManager.default.moveItem(at: video.url, to: url)
        return url
    }

    func start() {
        guard let setup, let rider = setup.mark, setup.blocker == nil, let draft else { return }
        step = .analysing(nil)
        isInterrupted = false
        let reader = reader, video = setup.video, range = setup.range, sport = setup.sport
        let previews = PreviewMaker()
        work = Task {
            do {
                let result = try await Task.detachedWithCancellation {
                    let ready = try await reader.prepare(video, range: range, rider: rider, output: draft.clip)
                    return try await reader.analyze(ready.clip, rider: ready.rider, sport: sport) { frame, joints, share in
                        guard let image = previews.image(for: frame) else { return }
                        let preview = Preview(image: image, size: frame.size, joints: joints, share: share)
                        Task { @MainActor in
                            if case .analysing = self.step { self.step = .analysing(preview) }
                        }
                    }
                }
                try Task.checkCancellation()
                removeOriginal(from: draft)
                step = .result(try await store.save(result, sport: sport, draft: draft))
                self.draft = nil
            } catch is CancellationError {
            } catch let refusal as Refusal {
                step = .problem(.refused(refusal))
            } catch {
                if !isInterrupted { step = .problem(.failed) }
            }
        }
    }

    private func removeOriginal(from draft: RideStore.Files) {
        let files = (try? FileManager.default.contentsOfDirectory(at: draft.folder, includingPropertiesForKeys: nil)) ?? []
        for file in files where file.lastPathComponent.hasPrefix("original") {
            try? FileManager.default.removeItem(at: file)
        }
    }

    /// iOS stops video work in the background, so stop cleanly and start again on return.
    func appMoved(to phase: ScenePhase) {
        guard case .analysing = step else { return }
        if phase == .background {
            isInterrupted = true
            work?.cancel()
        } else if phase == .active, isInterrupted {
            start()
        }
    }

    func close() {
        work?.cancel()
        if let draft { store.discard(draft) }
        draft = nil
    }
}

private struct PickedVideo: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .movie) { received in
            let copy = FileManager.default.temporaryDirectory
                .appending(path: UUID().uuidString)
                .appendingPathExtension(received.file.pathExtension)
            try FileManager.default.copyItem(at: received.file, to: copy)
            return PickedVideo(url: copy)
        }
    }
}

/// Makes small pictures for the analysing screen. Skips most frames to leave time for the analysis.
private final class PreviewMaker: @unchecked Sendable {
    private let context = CIContext()
    private var count = 0

    func image(for frame: VideoFrame) -> CGImage? {
        defer { count += 1 }
        guard count.isMultiple(of: 3) else { return nil }
        let image = CIImage(cvPixelBuffer: frame.image).oriented(frame.orientation)
        let scale = min(1, 960 / max(image.extent.width, image.extent.height))
        let small = image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        return context.createCGImage(small, from: small.extent)
    }
}

private extension Task where Failure == Error {
    /// Leaves the main actor, and still stops when the caller is cancelled.
    static func detachedWithCancellation(_ work: @escaping @Sendable () async throws -> Success) async throws -> Success {
        let task = Task.detached(operation: work)
        return try await withTaskCancellationHandler { try await task.value } onCancel: { task.cancel() }
    }
}
