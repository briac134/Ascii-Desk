// swift-tools-version:5.7
import PackageDescription

let package = Package(
    name: "AsciiDesk",
    platforms: [.macOS(.v12)],
    targets: [
        .executableTarget(
            name: "AsciiDesk",
            path: "Sources/AsciiDesk",
            linkerSettings: [.linkedLibrary("util")]
        )
    ]
)
