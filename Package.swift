// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "AmigaFileProvider",
    platforms: [
        .macOS(.v13),
    ],
    products: [
        .library(
            name: "PFSCore",
            targets: ["PFSCore"]
        ),
        .executable(
            name: "pfscli",
            targets: ["PFSCLI"]
        ),
        .executable(
            name: "pfspreview",
            targets: ["PFSPreviewApp"]
        ),
    ],
    targets: [
        .target(
            name: "PFSCore"
        ),
        .executableTarget(
            name: "PFSCLI",
            dependencies: ["PFSCore"]
        ),
        .executableTarget(
            name: "PFSPreviewApp",
            dependencies: ["PFSCore"]
        ),
        .testTarget(
            name: "PFSCoreTests",
            dependencies: ["PFSCore"]
        ),
    ]
)
