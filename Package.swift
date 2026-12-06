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
            url: "https://github.com/Gaulomatic/MPVKit/releases/download/1.0.0-lumiere.3-rc1/Libmpv.xcframework.zip",
            checksum: "9a4cf8e961c3649fd392445be9991ff8afb29928fc8bbffe60ee2f5ef0e0a9d8"
        ),
        //AUTO_GENERATE_TARGETS_END//
    ]
)
