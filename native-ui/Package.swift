// swift-tools-version: 5.9
// Copyright 2026 1AliceLiu. SPDX-License-Identifier: GPL-2.0-or-later
import PackageDescription

let package = Package(
    name: "ZuozuoViews",
    platforms: [.iOS(.v17)],
    products: [.library(name: "ZuozuoViews", targets: ["ZuozuoViews"])],
    dependencies: [
        .package(path: "../native-core"),
        .package(url: "https://github.com/weichsel/ZIPFoundation.git", exact: "0.9.21")
    ],
    targets: [
        .target(name: "ZuozuoViews", dependencies: [
            .product(name: "ZuozuoCore", package: "native-core"), "ZIPFoundation"
        ], resources: [.process("Assets.xcassets"), .process("Resources")]),
        .testTarget(name: "ZuozuoViewsTests", dependencies: [
            "ZuozuoViews", .product(name: "ZuozuoCore", package: "native-core"), "ZIPFoundation"
        ])
    ]
)
