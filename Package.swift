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
            url: "https://github.com/Gaulomatic/MPVKit/releases/download/1.0.0-lumiere.4/Libmpv.xcframework.zip",
            checksum: "47fb51c6a9977d9c71b125ff3c1968648c4d3bf111d683d4fb25decfc4ac7444"
        ),
        //AUTO_GENERATE_TARGETS_END//
    ]
)
