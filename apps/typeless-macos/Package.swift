// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "TypelessMacOSApp",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(
            name: "TypelessMacOSApp",
            targets: ["TypelessMacOSApp"]
        )
    ],
    targets: [
        .executableTarget(
            name: "TypelessMacOSApp",
            path: "Sources"
        )
    ]
)
