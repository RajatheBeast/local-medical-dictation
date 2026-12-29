// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "CTUScribe",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "CTUScribe", targets: ["CTUScribe"])
    ],
    targets: [
        .executableTarget(
            name: "CTUScribe",
            path: "Sources/CTUScribe",
            linkerSettings: [
                .linkedFramework("AVFoundation"),
                .linkedFramework("AppKit")
            ]
        )
    ]
)
