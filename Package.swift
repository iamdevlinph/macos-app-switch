// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "QuickSwitch",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "QuickSwitch", targets: ["QuickSwitch"])],
    targets: [
        .executableTarget(name: "QuickSwitch"),
        .testTarget(name: "QuickSwitchTests", dependencies: ["QuickSwitch"])
    ]
)
