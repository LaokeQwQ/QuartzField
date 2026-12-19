// swift-tools-version: 5.10
import PackageDescription
let package = Package(
    name: "QuartzField",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "FieldCore"),
        .executableTarget(name: "QuartzField", dependencies: ["FieldCore"]),
        .testTarget(name: "FieldCoreTests", dependencies: ["FieldCore"])
    ]
)
