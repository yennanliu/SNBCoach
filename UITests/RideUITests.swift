import XCTest

/// Runs the app with a drawn rider and its exact joints. The app's files go to a folder that these tests
/// can read, so they check the disk directly instead of asking the app.
class RideUITestCase: XCTestCase {
    let app = XCUIApplication()
    var root: URL!

    override func setUpWithError() throws {
        continueAfterFailure = false
        root = FileManager.default.temporaryDirectory.appending(path: "ride-ui-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        app.launchEnvironment["RIDE_ROOT"] = root.path
        app.launchEnvironment["RIDE_VIDEO"] = fixture("synthetic-ride.mov").path
        app.launchEnvironment["RIDE_POSES"] = fixture("synthetic-ride.json").path
        // Set TEST_RUNNER_DARK=1 to take every screenshot in dark mode.
        app.launchEnvironment["RIDE_DARK"] = ProcessInfo.processInfo.environment["DARK"]
    }

    override func tearDownWithError() throws {
        app.terminate()
        try FileManager.default.removeItem(at: root)
    }

    func fixture(_ name: String) -> URL {
        Bundle(for: RideUITestCase.self).resourceURL!.appending(path: "Fixtures/\(name)")
    }

    func files(in folder: String) throws -> Set<String> {
        let paths = try FileManager.default.subpathsOfDirectory(atPath: root.appending(path: folder).path)
        return Set(paths.map { ($0 as NSString).lastPathComponent })
    }

    func capture(_ name: String) throws {
        guard let folder = ProcessInfo.processInfo.environment["SHOTS"] else { return }
        let url = URL(filePath: folder).appending(path: "\(name).png")
        try XCUIScreen.main.screenshot().pngRepresentation.write(to: url)
    }

    func openSetup() {
        app.buttons["分析一段滑行"].tap()
        XCTAssertTrue(app.buttons["開始分析"].waitForExistence(timeout: 10))
    }

    func startAnalysis() {
        let start = app.buttons["開始分析"]
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: start)
        waitForExpectations(timeout: 10)
        start.tap()
    }

    func analyseToResult() {
        openSetup()
        startAnalysis()
        XCTAssertTrue(app.staticTexts["分析結果"].waitForExistence(timeout: 30))
    }

    /// Changes the saved joints before the app reads them.
    func changePoses(_ change: (_ index: Int, _ count: Int, _ joints: inout [String: Any]) -> Void) throws {
        var track = try JSONSerialization.jsonObject(with: Data(contentsOf: fixture("synthetic-ride.json"))) as! [String: Any]
        var frames = track["frames"] as! [[String: Any]]
        for index in frames.indices {
            var joints = frames[index]["joints"] as! [String: Any]
            change(index, frames.count, &joints)
            frames[index]["joints"] = joints
        }
        track["frames"] = frames
        let file = root.appending(path: "poses.json")
        try JSONSerialization.data(withJSONObject: track).write(to: file)
        app.launchEnvironment["RIDE_POSES"] = file.path
    }
}

final class RideUITests: RideUITestCase {
    func testSetupAnalyseResultDeleteLeavesNoFiles() throws {
        app.launch()
        XCTAssertTrue(app.otherElements["sample"].exists || app.images["sample"].exists)
        analyseToResult()

        let card = app.descendants(matching: .any)["card"].firstMatch
        XCTAssertTrue(card.label.contains("再蹲低一點，彎曲膝蓋和髖部"), card.label)
        XCTAssertTrue(card.label.contains("下一趟試試"))
        XCTAssertTrue(app.staticTexts["自動產生的建議，不能取代合格教練的現場指導"].exists)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: root.appending(path: "Rides").path).count, 1)
        let saved = try files(in: "Rides").subtracting(FileManager.default.contentsOfDirectory(atPath: root.appending(path: "Rides").path))
        XCTAssertEqual(saved, ["clip.mov", "poses.json", "thumbnail.jpg"])
        XCTAssertEqual(try files(in: "Drafts"), [])

        app.buttons["更多"].tap()
        app.buttons["刪除"].tap()
        app.alerts.buttons["刪除"].tap()
        XCTAssertTrue(app.staticTexts["選一段滑行影片，看看哪裡可以更好"].waitForExistence(timeout: 5))
        XCTAssertEqual(try files(in: "Rides"), [])
        XCTAssertEqual(try files(in: "Drafts"), [])
        app.terminate()
        app.launch()
        XCTAssertTrue(app.staticTexts["選一段滑行影片，看看哪裡可以更好"].waitForExistence(timeout: 5), "the ride is still in the database")
    }

    func testAFinishedRideIsSavedAndReopensWithTheSameResult() throws {
        app.launch()
        analyseToResult()
        let card = app.descendants(matching: .any)["card"].firstMatch.label
        let range = app.buttons["range"].firstMatch.label
        app.terminate()
        app.launch()
        app.buttons["ride"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["分析結果"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.descendants(matching: .any)["card"].firstMatch.label, card)
        XCTAssertEqual(app.buttons["range"].firstMatch.label, range)

        app.buttons["range"].firstMatch.tap()
        app.buttons["更多"].tap()
        app.buttons["刪除"].tap()
        app.alerts.buttons["刪除"].tap()
        XCTAssertTrue(app.staticTexts["選一段滑行影片，看看哪裡可以更好"].waitForExistence(timeout: 5))
        XCTAssertEqual(try files(in: "Rides"), [])
    }

    func testLeavingDuringTheAnalysisStartsItAgainOnReturn() throws {
        app.launch()
        openSetup()
        startAnalysis()
        XCTAssertTrue(app.staticTexts["正在看你的動作"].waitForExistence(timeout: 5))
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 5) || app.state == .runningBackgroundSuspended)
        XCTAssertEqual(try files(in: "Rides"), [], "the analysis finished before the app was in the background")
        app.activate()
        XCTAssertTrue(app.staticTexts["分析結果"].waitForExistence(timeout: 30))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: root.appending(path: "Rides").path).count, 1)
        XCTAssertEqual(try files(in: "Drafts"), [])
    }

    func testTheTimesOnScreenAddUp() throws {
        app.launch()
        openSetup()
        let end = app.descendants(matching: .any)["結束時間"].firstMatch
        let label = app.staticTexts.matching(NSPredicate(format: "label CONTAINS '共'")).firstMatch
        for shift in [-37.0, -31, -23] {
            let grip = end.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            grip.press(forDuration: 0.2, thenDragTo: grip.withOffset(CGVector(dx: shift, dy: 0)))
            let numbers = label.label.components(separatedBy: CharacterSet.decimalDigits.inverted).compactMap(Int.init)
            XCTAssertEqual(numbers[3] - numbers[1], numbers[4], label.label)
        }
    }

    func testTheResultIsAsLongAsTheChosenRange() throws {
        app.launch()
        openSetup()
        XCTAssertTrue(app.staticTexts["0:00 – 0:08，共 8 秒"].exists)
        startAnalysis()
        XCTAssertTrue(app.staticTexts["分析結果"].waitForExistence(timeout: 30))
        XCTAssertTrue(app.staticTexts["0:08"].exists, "the timeline ends at another time")
    }

    func testARangeCanBeReplayedAfterItEnds() throws {
        app.launch()
        analyseToResult()
        for _ in 0..<2 {
            app.buttons["range"].firstMatch.tap()
            sleep(1)
            XCTAssertTrue(app.buttons["暫停"].exists, "the range stopped as soon as it started")
            XCTAssertTrue(app.buttons["播放"].waitForExistence(timeout: 15))
        }
    }

    func testTheChosenRiderStaysChosenAfterTrimming() throws {
        app.launchEnvironment["RIDE_BYSTANDER"] = "99"
        app.launch()
        openSetup()
        let second = app.buttons["滑行者 2"]
        XCTAssertTrue(second.waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["滑行者 1"].isSelected, "the largest person is selected first")
        second.tap()
        XCTAssertTrue(second.isSelected)
        let end = app.descendants(matching: .any)["結束時間"].firstMatch
        end.press(forDuration: 0.2, thenDragTo: app.descendants(matching: .any)["開始時間"].firstMatch)
        let start = app.descendants(matching: .any)["開始時間"].firstMatch
        start.press(forDuration: 0.2, thenDragTo: end)
        XCTAssertNotEqual(start.value as? String, "0:00")
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: app.buttons["開始分析"])
        waitForExpectations(timeout: 10)
        XCTAssertTrue(second.isSelected)
        try capture("setup-two-people")
    }

    func testAsksAgainWhenTheChosenRiderIsGone() throws {
        app.launchEnvironment["RIDE_BYSTANDER"] = "0.5"
        app.launch()
        openSetup()
        XCTAssertTrue(app.buttons["滑行者 2"].waitForExistence(timeout: 10))
        app.buttons["滑行者 2"].tap()
        let start = app.descendants(matching: .any)["開始時間"].firstMatch
        start.press(forDuration: 0.2, thenDragTo: app.descendants(matching: .any)["結束時間"].firstMatch)
        XCTAssertTrue(app.staticTexts["請點選要分析的人"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["開始分析"].isEnabled)
        app.buttons["滑行者 1"].tap()
        XCTAssertTrue(app.buttons["開始分析"].isEnabled)
    }

    func testMarkerCaptionCardAndTimelineAgree() throws {
        app.launch()
        analyseToResult()
        let video = app.descendants(matching: .any)["video"].firstMatch
        XCTAssertTrue(video.label.contains("再蹲低一點"), "opens on the most important moment: \(video.label)")
        XCTAssertTrue(app.buttons["range"].firstMatch.label.hasPrefix("可以調整 1，腿太直"))

        app.buttons["range"].firstMatch.tap()
        XCTAssertTrue(app.buttons["暫停"].waitForExistence(timeout: 3))
        XCTAssertEqual(app.buttons["播放速度"].value as? String, "0.5 倍")
        XCTAssertTrue(video.label.contains("再蹲低一點"))
    }

    func testSwipingToDeleteRemovesTheFiles() throws {
        app.launch()
        analyseToResult()
        app.buttons["完成"].tap()
        let ride = app.buttons["ride"].firstMatch
        XCTAssertTrue(ride.waitForExistence(timeout: 5))
        ride.swipeLeft()
        app.buttons["刪除"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["選一段滑行影片，看看哪裡可以更好"].waitForExistence(timeout: 5))
        XCTAssertEqual(try files(in: "Rides"), [])
    }

    func testCancellingLeavesNoFiles() throws {
        app.launch()
        openSetup()
        app.buttons["取消"].tap()
        XCTAssertTrue(app.buttons["分析一段滑行"].waitForExistence(timeout: 5))
        XCTAssertEqual(try files(in: "Rides"), [])
        XCTAssertEqual(try files(in: "Drafts"), [])
    }
}

final class RefusalUITests: RideUITestCase {
    private func expectProblem(_ title: String, _ tip: String, shot: String) throws {
        XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 30))
        XCTAssertTrue(app.staticTexts[tip].exists)
        XCTAssertTrue(app.buttons["換一支影片"].exists)
        XCTAssertEqual(try files(in: "Rides"), [])
        try capture(shot)
    }

    func testSmallRider() throws {
        try changePoses { _, _, joints in
            for (name, value) in joints {
                var joint = value as! [String: Any]
                let position = joint["position"] as! [String: Double]
                joint["position"] = ["x": 600 + (position["x"]! - 640) * 0.3, "y": 500 + (position["y"]! - 612) * 0.3]
                joints[name] = joint
            }
        }
        app.launch()
        openSetup()
        startAnalysis()
        try expectProblem("人物太小", "下次靠近一點拍，讓全身占畫面一半以上。", shot: "problem-small")
    }

    func testHiddenLegs() throws {
        try changePoses { _, _, joints in
            joints["leftAnkle"] = nil
            joints["rightAnkle"] = nil
        }
        app.launch()
        openSetup()
        startAnalysis()
        try expectProblem("看不清楚腿部", "拍攝時讓全身入鏡，從頭到腳都不要被擋住。", shot: "problem-hidden")
    }

    func testLostRiderThenAnotherVideo() throws {
        try changePoses { index, count, joints in if index > count / 2 { joints = [:] } }
        app.launch()
        openSetup()
        startAnalysis()
        try expectProblem("跟丟滑行者了", "選一段滑行者一直在畫面中、旁邊的人比較少的影片。", shot: "problem-lost")
        app.buttons["換一支影片"].tap()
        XCTAssertTrue(app.buttons["開始分析"].waitForExistence(timeout: 10))
        XCTAssertEqual(try files(in: "Rides"), [])
    }

    func testTooLittleUsableVideoAfterTrimming() throws {
        try changePoses { index, _, joints in if (20..<34).contains(index) { joints = [:] } }
        app.launch()
        openSetup()
        let end = app.descendants(matching: .any)["結束時間"].firstMatch
        end.press(forDuration: 0.2, thenDragTo: app.descendants(matching: .any)["開始時間"].firstMatch)
        XCTAssertEqual(end.value as? String, "0:05")
        startAnalysis()
        try expectProblem("可用的片段太短", "選一段滑行者完整出現 5 秒以上的影片。", shot: "problem-short")
    }

    func testAButtonThatIsDisabledSaysWhy() throws {
        try changePoses { _, _, joints in joints = [:] }
        app.launch()
        openSetup()
        XCTAssertTrue(app.staticTexts["這一段找不到人，請移動下方的範圍"].waitForExistence(timeout: 30))
        XCTAssertFalse(app.buttons["開始分析"].isEnabled)
        app.terminate()

        app.launchEnvironment["RIDE_VIDEO"] = fixture("short-ride.mov").path
        app.launch()
        openSetup()
        XCTAssertTrue(app.staticTexts["影片太短，請換一支 5 秒以上的影片"].waitForExistence(timeout: 30))
        XCTAssertFalse(app.buttons["開始分析"].isEnabled)
    }

    func testAFileThatIsNotAVideo() throws {
        app.launchEnvironment["RIDE_VIDEO"] = fixture("synthetic-ride.json").path
        app.launch()
        app.buttons["分析一段滑行"].tap()
        try expectProblem(
            "無法讀取這支影片", "檔案可能還沒下載完成，或格式不支援。請先確認能在「照片」中播放。", shot: "problem-unreadable"
        )
    }
}

final class AppearanceUITests: RideUITestCase {
    private func walkThrough(_ suffix: String) throws {
        app.launch()
        _ = app.buttons["分析一段滑行"].waitForExistence(timeout: 5)
        try capture("home-first-\(suffix)")
        openSetup()
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: app.buttons["開始分析"])
        waitForExpectations(timeout: 10)
        try capture("setup-\(suffix)")
        app.buttons["開始分析"].tap()
        _ = app.staticTexts["正在看你的動作"].waitForExistence(timeout: 5)
        usleep(500_000)
        try capture("analysing-\(suffix)")
        XCTAssertTrue(app.staticTexts["分析結果"].waitForExistence(timeout: 30))
        sleep(1)
        try capture("result-\(suffix)")
        app.buttons["完成"].tap()
        XCTAssertTrue(app.buttons["ride"].firstMatch.waitForExistence(timeout: 5))
        try capture("home-list-\(suffix)")
    }

    /// Brightness of the empty background, to prove which appearance is on screen.
    private func cornerBrightness() -> CGFloat {
        let image = XCUIScreen.main.screenshot().image.cgImage!
        let area = image.cropping(to: CGRect(x: 4, y: image.height / 2, width: 4, height: 4))!
        var pixel = [UInt8](repeating: 0, count: 4)
        let context = CGContext(
            data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.draw(area, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        return CGFloat(pixel[0]) / 255
    }

    func testLight() throws {
        try walkThrough("light")
        XCTAssertGreaterThan(cornerBrightness(), 0.8)
    }

    func testDark() throws {
        app.launchEnvironment["RIDE_DARK"] = "1"
        try walkThrough("dark")
        XCTAssertLessThan(cornerBrightness(), 0.2)
    }

    func testLargestText() throws {
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        try walkThrough("largest-text")
    }
}

final class AccessibilityUITests: RideUITestCase {
    /// Text and controls next to the picture stop growing at a set size, so they do not cover the rider.
    /// The same words are in the card, which grows fully. The top bar buttons belong to iOS.
    private static func isAccepted(_ issue: XCUIAccessibilityAuditIssue, fading: [String]) -> Bool {
        let label = issue.element?.label ?? ""
        if ["取消", "完成", "更多"].contains(label) { return true }
        let limited = ["示意圖", "再蹲低一點", "再蹲低一點，彎曲膝蓋和髖部", "0:04", "0:05", "1", "骨架", "1×"]
        return (issue.auditType == .dynamicType && limited.contains(label))
            || (issue.auditType == .contrast && fading.contains(label))
    }

    private func audit(fading: [String] = []) throws {
        var issues: [String] = []
        try app.performAccessibilityAudit { issue in
            guard !Self.isAccepted(issue, fading: fading) else { return true }
            issues.append("\(issue.compactDescription) | \(issue.element?.label ?? "?") | \(issue.element?.frame ?? .zero)")
            return true
        }
        XCTAssertEqual(issues, [])
    }

    func testHome() throws {
        app.launch()
        _ = app.buttons["分析一段滑行"].waitForExistence(timeout: 5)
        // The drawing fades its caption in and out, which the contrast check can catch halfway.
        try audit(fading: ["1", "0:04", "再蹲低一點"])
    }

    func testSetup() throws {
        app.launch()
        openSetup()
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: app.buttons["開始分析"])
        waitForExpectations(timeout: 10)
        try audit()
    }

    func testResultAndList() throws {
        app.launch()
        analyseToResult()
        try audit()
        app.buttons["完成"].tap()
        XCTAssertTrue(app.buttons["ride"].firstMatch.waitForExistence(timeout: 5))
        try audit()
    }
}
