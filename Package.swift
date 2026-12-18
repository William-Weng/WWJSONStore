// swift-tools-version: 5.10

import PackageDescription

let package = Package(
    name: "WWJSONStore",
    platforms: [
        .iOS(.v17)
    ],
    products: [
        .library(name: "WWJSONStore", targets: ["WWJSONStore"])
    ],
    targets: [
        .target(name: "WWJSONStore"),
        .testTarget(name: "WWJSONStoreTests", dependencies: ["WWJSONStore"], resources: [.copy("Privacy")])
    ],
    swiftLanguageVersions: [
        .v5
    ]
)
