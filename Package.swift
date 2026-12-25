// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "NotchBar",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "NotchBarCore", targets: ["NotchBarCore"]),
        .executable(name: "NotchBar", targets: ["NotchBar"])
    ],
    targets: [
        .target(
            name: "NotchBarCore",
            path: "Sources/NotchBarCore",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("Carbon"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("ServiceManagement")
            ]
        ),
        .executableTarget(
            name: "NotchBar",
            dependencies: ["NotchBarCore"],
            path: "Sources/NotchBar"
        ),
        .testTarget(
            name: "NotchBarTests",
            dependencies: ["NotchBarCore"],
            path: "Tests/NotchBarTests"
        )
    ]
)
