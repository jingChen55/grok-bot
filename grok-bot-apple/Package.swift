// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "GrokBotApple",
    defaultLocalization: "zh-Hans",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "GrokBotCore",
            targets: ["GrokBotCore"]
        ),
        .executable(
            name: "GrokBotApp",
            targets: ["GrokBotApp"]
        ),
        .executable(
            name: "GrokBotSelfTest",
            targets: ["GrokBotSelfTest"]
        )
    ],
    targets: [
        .target(
            name: "GrokBotCore",
            path: "Sources/GrokBotCore",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),
        .executableTarget(
            name: "GrokBotApp",
            dependencies: ["GrokBotCore"],
            path: "Sources/GrokBotApp",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        ),
        .executableTarget(
            name: "GrokBotSelfTest",
            dependencies: ["GrokBotCore"],
            path: "Sources/GrokBotSelfTest",
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ]
        )
    ]
)
