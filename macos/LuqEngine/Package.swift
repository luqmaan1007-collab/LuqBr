// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Lino",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "Lino", targets: ["LinoApp"]),
        .executable(name: "luqengine-mcp", targets: ["LinoMCP"])
    ],
    targets: [
        .executableTarget(
            name: "LinoApp",
            path: "Sources/LinoApp",
            resources: [.process("Shaders")]
        ),
        .executableTarget(name: "LinoMCP", path: "Sources/LinoMCP")
    ]
)
