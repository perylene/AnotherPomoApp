// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AnotherPomoApp",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "AnotherPomoApp", targets: ["AnotherPomoApp"])
    ],
    targets: [
        .executableTarget(name: "AnotherPomoApp"),
        .testTarget(name: "AnotherPomoAppTests", dependencies: ["AnotherPomoApp"])
    ]
)
