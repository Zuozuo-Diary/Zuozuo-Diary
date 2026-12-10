// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ZuozuoCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "ZuozuoCore", targets: ["ZuozuoCore"])],
    targets: [
        .target(name: "ZuozuoCore"),
        .testTarget(name: "ZuozuoCoreTests", dependencies: ["ZuozuoCore"], resources: [.copy("Fixtures")])
    ]
)
