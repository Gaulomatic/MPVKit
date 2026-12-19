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
            url: "https://github.com/Gaulomatic/MPVKit/releases/download/1.0.0-lumiere.5/Libmpv.xcframework.zip",
            checksum: "98ca4bcef5f6317a93188d6922d06c72840abb086d290827f33bcd7caa5cf984"
        ),
        //AUTO_GENERATE_TARGETS_END//
    ]
)
