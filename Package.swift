// swift-tools-version:5.9
// Only used to test the app's logic without Xcode: `swift test`.
// The app itself is built from Motil.xcodeproj.
import PackageDescription

let package = Package(
    name: "MotilCore",
    targets: [
        .target(name: "MotilCore", path: "Motil/Core"),
        .testTarget(name: "CoreTests", dependencies: ["MotilCore"], path: "Tests/CoreTests"),
    ]
)
