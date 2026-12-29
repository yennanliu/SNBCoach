// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "RideAnalysis",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "RideAnalysis", targets: ["RideAnalysis"]),
        .library(name: "RideVideo", targets: ["RideVideo"]),
        .library(name: "RideFixtures", targets: ["RideFixtures"]),  // For the app's unit tests. The app does not link it.
        .executable(name: "ride-tool", targets: ["ride-tool"]),
    ],
    targets: [
        .target(name: "RideAnalysis"),
        .target(name: "RideVideo", dependencies: ["RideAnalysis"]),
        .target(name: "RideFixtures", dependencies: ["RideAnalysis"]),
        .executableTarget(name: "ride-tool", dependencies: ["RideAnalysis", "RideVideo", "RideFixtures"]),
        .testTarget(name: "RideAnalysisTests", dependencies: ["RideAnalysis", "RideFixtures"]),
        .testTarget(name: "RideVideoTests", dependencies: ["RideVideo", "RideFixtures"]),
    ]
)
