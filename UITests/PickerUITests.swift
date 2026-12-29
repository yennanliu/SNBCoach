import XCTest

/// Uses the real photo picker. scripts/test.sh adds the drawn ride to the simulator's Photos first.
final class PickerUITests: RideUITestCase {
    func testThreeTapsFromHomeToAnalysis() throws {
        app.launchEnvironment["RIDE_VIDEO"] = nil
        app.launch()
        app.buttons["分析一段滑行"].tap()
        let video = app.scrollViews.images.matching(NSPredicate(format: "label CONTAINS[c] 'video' OR label CONTAINS '影片'")).firstMatch
        guard video.waitForExistence(timeout: 20) else {
            print(app.debugDescription)
            return XCTFail("no video in Photos; run scripts/test.sh")
        }
        try capture("picker")
        video.tap()
        let start = app.buttons["開始分析"]
        XCTAssertTrue(start.waitForExistence(timeout: 20))
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: start)
        waitForExpectations(timeout: 20)
        XCTAssertTrue(try files(in: "Drafts").contains { $0.hasPrefix("original") }, "the picked video is copied into the app")
        start.tap()
        XCTAssertTrue(app.staticTexts["分析結果"].waitForExistence(timeout: 30))
        XCTAssertEqual(try files(in: "Drafts"), [], "the copy is removed after the analysis")
    }
}
