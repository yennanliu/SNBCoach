import Observation
import RideAnalysis
import RideVideo
import SwiftData
import UIKit

@Model
final class Ride {
    @Attribute(.unique) var id: UUID
    var createdAt: Date
    var sport: Sport
    var view: CameraView
    var findings: [Moment]
    var strengths: [Moment]
    var analysisVersion: String

    init(id: UUID, sport: Sport, result: RideResult) {
        self.id = id
        createdAt = .now
        self.sport = sport
        view = result.view
        findings = result.findings
        strengths = result.strengths
        analysisVersion = Tuning.version
    }
}

/// Saved rides. The database holds the results, and each ride has one folder for its files,
/// so removing the folder removes everything.
@MainActor @Observable
final class RideStore {
    struct Files {
        let folder: URL
        var clip: URL { folder.appending(path: "clip.mov") }
        var poses: URL { folder.appending(path: "poses.json") }
        var thumbnail: URL { folder.appending(path: "thumbnail.jpg") }
    }

    let container: ModelContainer
    private let ridesFolder: URL
    private let draftsFolder: URL

    init(root: URL) {
        ridesFolder = root.appending(path: "Rides")
        draftsFolder = root.appending(path: "Drafts")
        do {
            try? FileManager.default.removeItem(at: draftsFolder)
            for folder in [ridesFolder, draftsFolder] {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            }
            container = try ModelContainer(
                for: Ride.self, configurations: ModelConfiguration(url: root.appending(path: "rides.store"))
            )
        } catch {
            fatalError("Cannot open the ride database: \(error)")
        }
        removeFoldersWithoutRide()
    }

    func files(for ride: Ride) -> Files { Files(folder: ridesFolder.appending(path: ride.id.uuidString)) }

    func makeDraft() throws -> Files {
        let draft = Files(folder: draftsFolder.appending(path: UUID().uuidString))
        try FileManager.default.createDirectory(at: draft.folder, withIntermediateDirectories: true)
        return draft
    }

    func discard(_ draft: Files) {
        try? FileManager.default.removeItem(at: draft.folder)
    }

    func save(_ result: RideResult, sport: Sport, draft: Files) async throws -> Ride {
        try JSONEncoder().encode(result.track).write(to: draft.poses)
        let moment = result.findings.first ?? result.strengths.first
        let clip = try await VideoFile(url: draft.clip)
        let picture = try await clip.image(at: moment?.peak ?? clip.duration / 2, maxPixels: 480)
        try UIImage(cgImage: picture).jpegData(compressionQuality: 0.8)?.write(to: draft.thumbnail)

        try Task.checkCancellation()
        for file in try FileManager.default.contentsOfDirectory(at: draft.folder, includingPropertiesForKeys: nil)
        where ![draft.clip, draft.poses, draft.thumbnail].map(\.lastPathComponent).contains(file.lastPathComponent) {
            try FileManager.default.removeItem(at: file)
        }
        let ride = Ride(id: UUID(), sport: sport, result: result)
        try FileManager.default.moveItem(at: draft.folder, to: files(for: ride).folder)
        container.mainContext.insert(ride)
        try container.mainContext.save()
        return ride
    }

    func delete(_ ride: Ride) {
        let folder = files(for: ride).folder
        container.mainContext.delete(ride)
        do {
            try container.mainContext.save()
        } catch {
            return container.mainContext.rollback()
        }
        try? FileManager.default.removeItem(at: folder)
    }

    /// Cleans up if the app stopped between saving files and saving the ride, or while deleting.
    private func removeFoldersWithoutRide() {
        guard let rides = try? container.mainContext.fetch(FetchDescriptor<Ride>()),
              let folders = try? FileManager.default.contentsOfDirectory(at: ridesFolder, includingPropertiesForKeys: nil)
        else { return }
        let known = Set(rides.map(\.id.uuidString))
        for folder in folders where !known.contains(folder.lastPathComponent) {
            try? FileManager.default.removeItem(at: folder)
        }
    }
}
