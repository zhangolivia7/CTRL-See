// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "CTRLSee",
    platforms: [.macOS(.v13)],
    targets: [
        .target(
            name: "CTRLSeeCore",
            path: "Sources/CTRLSeeCore"
        ),
        .executableTarget(
            name: "CTRLSee",
            dependencies: ["CTRLSeeCore"],
            path: "Sources/CTRLSee"
        ),
        .testTarget(
            name: "CTRLSeeCoreTests",
            dependencies: ["CTRLSeeCore"],
            path: "Tests"
        ),
    ],
    swiftLanguageVersions: [.v5]
)
