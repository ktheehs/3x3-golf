// swift-tools-version: 5.10
import PackageDescription
let package = Package(name: "GolfCore", targets: [
    .target(name: "GolfCore", path: "Golf/Core"),
    .testTarget(name: "GolfCoreTests", dependencies: ["GolfCore"], path: "Tests")
])
