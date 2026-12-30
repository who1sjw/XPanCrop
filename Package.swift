// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "XPanCrop",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "XPanCrop", targets: ["XPanCrop"])
    ],
    targets: [
        .executableTarget(
            name: "XPanCrop",
            path: "Sources/XPanCrop",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreImage"),
                .linkedFramework("ImageIO"),
                .linkedFramework("UniformTypeIdentifiers")
            ]
        ),
        .testTarget(
            name: "XPanCropTests",
            dependencies: ["XPanCrop"],
            path: "Tests/XPanCropTests",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        )
    ]
)
