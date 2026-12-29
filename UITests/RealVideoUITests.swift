import XCTest

/// Shows a real video in the app, with the joints that ride-tool found on the Mac. Apple Vision does not run
/// in the simulator. Skipped unless both paths are set, because this repository has no footage we may publish.
/// Usage: TEST_RUNNER_REAL_VIDEO=<video> TEST_RUNNER_REAL_POSES=<the "track" part of result.json> xcodebuild test ...
final class RealVideoUITests: RideUITestCase {
    func testARealVideo() throws {
        let paths = ProcessInfo.processInfo.environment
        guard let video = paths["REAL_VIDEO"], let poses = paths["REAL_POSES"] else {
            throw XCTSkip("REAL_VIDEO and REAL_POSES are not set")
        }
        app.launchEnvironment["RIDE_VIDEO"] = video
        app.launchEnvironment["RIDE_POSES"] = poses
        app.launch()
        openSetup()
        let start = app.buttons["開始分析"]
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: start)
        waitForExpectations(timeout: 30)
        try capture("real-setup")
        start.tap()
        usleep(1_800_000)
        try capture("real-analysing")
        XCTAssertTrue(app.staticTexts["分析結果"].waitForExistence(timeout: 60))
        sleep(1)
        try capture("real-result")
    }

    func testAFailedSearchIsNotReportedAsAnEmptySlope() throws {
        app.launchEnvironment["RIDE_POSES"] = nil
        app.launch()
        openSetup()
        #if targetEnvironment(simulator)
        XCTAssertTrue(app.staticTexts["這台裝置無法分析這支影片，請換一支試試"].waitForExistence(timeout: 30))
        XCTAssertFalse(app.buttons["開始分析"].isEnabled)
        #endif
    }
}
