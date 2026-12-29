import RideAnalysis
import RideFixtures
import SwiftData
import XCTest

@testable import SNBCoach

final class RideStoreTests: FolderTestCase {
    private let result = try! RideAnalyzer.analyze(SyntheticRide.straightLegsRide.track, sport: .snowboard)

    private func names(in folder: String) throws -> Set<String> {
        Set(try FileManager.default.contentsOfDirectory(atPath: root.appending(path: folder).path))
    }

    private func rides(in store: RideStore) throws -> [Ride] {
        try store.container.mainContext.fetch(FetchDescriptor<Ride>())
    }

    private func saveRide(in store: RideStore) async throws -> Ride {
        let draft = try store.makeDraft()
        try await makeVideo(seconds: 8, at: draft.clip)
        return try await store.save(result, sport: .snowboard, draft: draft)
    }

    func testASavedRideIsThereAfterTheAppRestarts() async throws {
        let store = RideStore(root: root)
        let id = try await saveRide(in: store).id

        let reopened = RideStore(root: root)
        let ride = try XCTUnwrap(rides(in: reopened).first)
        XCTAssertEqual(ride.id, id)
        XCTAssertEqual(ride.findings, result.findings)
        XCTAssertEqual(ride.strengths, result.strengths)
        XCTAssertEqual(ride.view, result.view)
        let poses = try Data(contentsOf: reopened.files(for: ride).poses)
        XCTAssertEqual(try JSONDecoder().decode(PoseTrack.self, from: poses), result.track)
    }

    func testSavingKeepsOnlyTheFilesOfTheResult() async throws {
        let store = RideStore(root: root)
        let draft = try store.makeDraft()
        try await makeVideo(seconds: 8, at: draft.clip)
        try Data("the full original".utf8).write(to: draft.folder.appending(path: "original.mov"))

        let ride = try await store.save(result, sport: .snowboard, draft: draft)

        XCTAssertEqual(try names(in: "Rides/\(ride.id.uuidString)"), ["clip.mov", "poses.json", "thumbnail.jpg"])
        XCTAssertEqual(try names(in: "Drafts"), [])
    }

    func testARideThatCannotBeSavedDoesNotAppear() async throws {
        let store = RideStore(root: root)
        let draft = try store.makeDraft()
        try Data("not a video".utf8).write(to: draft.clip)

        do {
            _ = try await store.save(result, sport: .snowboard, draft: draft)
            XCTFail("Saved a ride without a readable clip")
        } catch {}

        XCTAssertEqual(try rides(in: store).count, 0)
        XCTAssertEqual(try names(in: "Rides"), [])
    }

    func testACancelledSaveDoesNotAppear() async throws {
        let store = RideStore(root: root)
        let draft = try store.makeDraft()
        try await makeVideo(seconds: 8, at: draft.clip)

        let save = Task { _ = try await store.save(result, sport: .snowboard, draft: draft) }
        save.cancel()

        let outcome = await save.result
        XCTAssertThrowsError(try outcome.get())
        XCTAssertEqual(try rides(in: store).count, 0)
        XCTAssertEqual(try names(in: "Rides"), [])
    }

    func testDeletingARideRemovesItsFilesAndKeepsTheOthers() async throws {
        let store = RideStore(root: root)
        let first = try await saveRide(in: store)
        let second = try await saveRide(in: store)

        store.delete(first)

        XCTAssertEqual(try rides(in: store).map(\.id), [second.id])
        XCTAssertEqual(try names(in: "Rides"), [second.id.uuidString])
    }

    func testDiscardingADraftRemovesItsFiles() throws {
        let store = RideStore(root: root)
        let draft = try store.makeDraft()
        try Data("clip".utf8).write(to: draft.clip)

        store.discard(draft)

        XCTAssertEqual(try names(in: "Drafts"), [])
    }

    func testStartingRemovesFilesThatBelongToNoRide() async throws {
        let store = RideStore(root: root)
        let ride = try await saveRide(in: store)
        let leftover = root.appending(path: "Rides/\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: leftover, withIntermediateDirectories: true)
        _ = try store.makeDraft()

        _ = RideStore(root: root)

        XCTAssertEqual(try names(in: "Rides"), [ride.id.uuidString])
        XCTAssertEqual(try names(in: "Drafts"), [])
    }
}
