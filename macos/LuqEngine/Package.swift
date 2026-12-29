// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LuqEngine",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "LuqEngine", targets: ["LuqEngineApp"]),
        .executable(name: "luqengine-mcp", targets: ["LuqEngineMCP"])
    ],
    targets: [
        .executableTarget(
            name: "LuqEngineApp",
            path: "Sources/LuqEngineApp",
            resources: [.process("Shaders")]
        ),
        .executableTarget(name: "LuqEngineMCP", path: "Sources/LuqEngineMCP")
    ]
)
