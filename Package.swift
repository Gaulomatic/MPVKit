// swift-tools-version:5.9

import PackageDescription

let package = Package(
    name: "MPVKit",
    platforms: [.macOS(.v12), .iOS(.v15), .tvOS(.v15), .visionOS(.v1)],
    products: [
        .library(
            name: "MPVKit",
            targets: ["_MPVKit"]
        ),
    ],
    targets: [
        .target(
            name: "_MPVKit",
            dependencies: ["Libmpv"],
            path: "Sources/_MPVKit"
        ),
        //AUTO_GENERATE_TARGETS_BEGIN//

        .binaryTarget(
            name: "Libmpv",
            url: "https://github.com/Gaulomatic/MPVKit/releases/download/1.0.0-lumiere.6/Libmpv.xcframework.zip",
            checksum: "c83b0c8059a0978653baabf95932c3fe82d69fb0e0f996e2bad0cfe2f394fe88"
        ),
        //AUTO_GENERATE_TARGETS_END//
    ]
)
