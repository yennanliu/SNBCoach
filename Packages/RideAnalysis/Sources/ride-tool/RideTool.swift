import AVFoundation
import RideAnalysis
import RideFixtures
import RideVideo

@main
struct RideTool {
    static let usage = """
        Usage:
          ride-tool analyze <video> --out <folder> [--start <s>] [--seconds <s>] [--rider <x>,<y>]
          ride-tool synthetic --out <folder>

        analyze    Runs Apple Vision and the ride analysis. Writes clip.mov, result.json and annotated.mov.
                   --rider is a point on the rider in pixels, on the first frame with people in it.
        synthetic  Writes videos of a drawn rider and its exact joints, for the UI tests.
        """

    static func main() async {
        do {
            var arguments = Array(CommandLine.arguments.dropFirst())
            guard !arguments.isEmpty else { throw Failure(usage) }
            let command = arguments.removeFirst()
            let video = command == "analyze" && !arguments.isEmpty ? arguments.removeFirst() : nil
            var options: [String: String] = [:]
            while arguments.count >= 2 { options[arguments.removeFirst()] = arguments.removeFirst() }
            guard arguments.isEmpty, let out = options["--out"] else { throw Failure(usage) }
            let folder = URL(filePath: out)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

            switch (command, video) {
            case ("analyze", let video?): try await analyze(URL(filePath: video), options: options, folder: folder)
            case ("synthetic", _): try await synthetic(folder: folder)
            default: throw Failure(usage)
            }
        } catch {
            FileHandle.standardError.write(Data("\(error)\n".utf8))
            exit(1)
        }
    }

    static func analyze(_ url: URL, options: [String: String], folder: URL) async throws {
        let reader = RideReader()
        let source = try await VideoFile(url: url)
        var range = try await reader.suggestedRange(in: source)
        if let start = options["--start"].flatMap(Double.init) {
            range = start...min(start + (options["--seconds"].flatMap(Double.init) ?? 15), source.duration)
        }
        print("video   \(Int(source.size.width))x\(Int(source.size.height)), \(format(source.duration)) s")
        print("range   \(format(range.lowerBound)) to \(format(range.upperBound)) s")

        guard let found = try await reader.firstPeople(in: source, range: range) else {
            print("REFUSED \(Refusal.riderLost.rawValue): nobody found")
            return
        }
        var rider = found.people[0].box
        if let point = options["--rider"]?.split(separator: ",").compactMap({ Double($0) }), point.count == 2 {
            let target = Point(x: point[0], y: point[1])
            guard let chosen = found.people.first(where: { $0.box.contains(target) }) else {
                throw Failure("No one at \(point[0]),\(point[1]). People: \(found.people.map(\.box))")
            }
            rider = chosen.box
        }
        print("rider   \(Int(rider.length)) px long, \(found.people.count) people at \(format(found.time)) s")
        let (clip, mark) = try await reader.prepare(
            source, range: range, rider: RiderMark(box: rider, time: found.time),
            output: folder.appending(path: "clip.mov")
        )

        let began = Date()
        do {
            let result = try await reader.analyze(clip, rider: mark, sport: .snowboard)
            let seconds = Date().timeIntervalSince(began)
            print("frames  \(result.track.frames.count) in \(format(seconds)) s")
            print("follow  \(result.track.frames.filter { !$0.joints.isEmpty }.count) of \(result.track.frames.count) frames")
            print("view    \(result.view.rawValue)")
            for moment in result.findings { print("ADJUST  \(describe(moment))") }
            for moment in result.strengths { print("GOOD    \(describe(moment))") }
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
            try encoder.encode(result).write(to: folder.appending(path: "result.json"))
            try await VideoPainter.annotate(clip, with: result, to: folder.appending(path: "annotated.mov"))
        } catch let refusal as Refusal {
            print("REFUSED \(refusal.rawValue)")
        }
    }

    /// Sorted keys, so the same input always gives the same file.
    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return encoder
    }()

    static func synthetic(folder: URL) async throws {
        let ride = SyntheticRide.straightLegsRide
        try encoder.encode(ride.track).write(to: folder.appending(path: "synthetic-ride.json"))
        try await ride.write(to: folder.appending(path: "synthetic-ride.mov"))
        var short = ride
        short.seconds = 3
        try await short.write(to: folder.appending(path: "short-ride.mov"))
        try await movingBar(folder: folder)
    }

    /// A still pose and a magenta bar that move sideways together at 110 pixels per second. They never turn
    /// back, because smoothing rounds off sudden turns. Any distance that
    /// opens up between the skeleton and the bar on screen is a delay.
    static func movingBar(folder: URL) async throws {
        let ride = SyntheticRide.straightLegsRide
        let pose = ride.joints(at: 3)
        func shift(at time: TimeInterval) -> Double { time * 110 - 450 }
        var track = ride.track
        for index in track.frames.indices {
            let shift = shift(at: track.frames[index].time)
            track.frames[index].joints = pose.mapValues { joint in
                JointPoint(position: Point(x: joint.position.x + shift, y: joint.position.y), confidence: joint.confidence)
            }
        }
        try encoder.encode(track).write(to: folder.appending(path: "moving-bar.json"))
        let size = CGSize(width: ride.width, height: ride.height)
        let writer = try FrameWriter(url: folder.appending(path: "moving-bar.mov"), size: size)
        for index in 0..<Int(ride.seconds * 30) {
            let time = Double(index) / 30
            try writer.write(at: time) { context in
                context.setFillColor(CGColor(gray: 0.3, alpha: 1))
                context.fill(CGRect(origin: .zero, size: size))
                context.setFillColor(CGColor(red: 1, green: 0, blue: 1, alpha: 1))
                context.fill(CGRect(x: 760 + shift(at: time), y: size.height - 480, width: 16, height: 150))
            }
        }
        try await writer.finish()
    }

    static func describe(_ moment: Moment) -> String {
        "\(moment.number) \(moment.rule.rawValue) \(format(moment.start))-\(format(moment.end)) s, "
            + "peak \(format(moment.peak)) s, confidence \(format(moment.confidence))"
    }

    static func format(_ value: Double) -> String { String(format: "%.2f", value) }
}

struct Failure: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}
