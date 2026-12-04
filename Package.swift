// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "WeChatManager",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "WeChatManager",
            path: "Sources/WeChatManager",
            linkerSettings: [
                .linkedFramework("LocalAuthentication"),
                .linkedFramework("Carbon"),
            ]
        ),
        .testTarget(
            name: "WeChatManagerTests",
            dependencies: ["WeChatManager"],
            path: "Tests/WeChatManagerTests"
        ),
    ]
)
