import XCTest

/// Measures on screen how far the skeleton is from the picture while the clip plays.
/// In this clip the rider and a magenta bar move sideways together at 110 pixels per second.
final class SyncUITests: RideUITestCase {
    private let pictureSize = CGSize(width: 1280, height: 720)
    private let speed = 110.0
    private let analysedFrame = 1.0 / 20

    func testSkeletonStaysWithinOneAnalysedFrameOfTheVideo() throws {
        app.launchEnvironment["RIDE_VIDEO"] = fixture("moving-bar.mov").path
        app.launchEnvironment["RIDE_POSES"] = fixture("moving-bar.json").path
        app.launch()
        analyseToResult()
        let video = app.descendants(matching: .any)["video"].firstMatch.frame

        // At the first frame the skeleton and the picture have exactly the same time.
        let position = app.descendants(matching: .any)["播放位置"].firstMatch
        position.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.2, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5)))
        sleep(2)
        let still = try XCTUnwrap(distance(in: video))

        for name in ["1×", "0.5×"] {
            if name == "0.5×" { app.buttons["播放速度"].tap() }
            app.buttons["播放"].tap()
            var delays: [Double] = []  // Below zero when the skeleton is ahead of the picture.
            for _ in 0..<12 {
                if let now = distance(in: video) { delays.append((now - still) / speed) }
                usleep(120_000)
            }
            let list = delays.map { String(format: "%.0f", $0 * 1000) }.joined(separator: ", ")
            print("SYNC \(name): \(list) ms")
            XCTAssertGreaterThan(delays.count, 8, "the bar or the skeleton was not found")
            XCTAssertLessThanOrEqual(try XCTUnwrap(delays.map(abs).max()), analysedFrame, "\(name): \(list) ms")
            let pause = app.buttons["暫停"]
            if pause.exists { pause.tap() }
        }
    }

    /// Pixels in the clip between the yellow upper body and the magenta bar.
    private func distance(in video: CGRect) -> Double? {
        let screenshot = XCUIScreen.main.screenshot().image
        let scale = Double(screenshot.scale)
        let rows = 340.0 / pictureSize.height...470.0 / pictureSize.height
        let area = CGRect(
            x: video.minX * scale, y: (video.minY + video.height * rows.lowerBound) * scale,
            width: video.width * scale, height: video.height * (rows.upperBound - rows.lowerBound) * scale
        ).integral
        guard let image = screenshot.cgImage?.cropping(to: area) else { return nil }
        let width = image.width, height = image.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        CGContext(
            data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        var yellow = (sum: 0.0, count: 0.0), magenta = (sum: 0.0, count: 0.0)
        for index in 0..<width * height {
            let red = pixels[index * 4], green = pixels[index * 4 + 1], blue = pixels[index * 4 + 2]
            let x = Double(index % width)
            if red > 200, green > 150, blue < 100 { yellow = (yellow.sum + x, yellow.count + 1) }
            if red > 180, green < 110, blue > 180 { magenta = (magenta.sum + x, magenta.count + 1) }
        }
        guard yellow.count > 50, magenta.count > 50 else { return nil }
        return (magenta.sum / magenta.count - yellow.sum / yellow.count) * pictureSize.width / Double(width)
    }
}
