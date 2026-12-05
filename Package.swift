// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PomoMenuBar",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "PomoMenuBar", targets: ["PomoMenuBar"])
    ],
    targets: [
        .executableTarget(name: "PomoMenuBar")
    ]
)
