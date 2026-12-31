// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "LuqAIVideoStudio",
    platforms: [.macOS(.v14)],
    products: [.executable(name: "LuqAIVideoStudio", targets: ["LuqAIVideoStudio"])],
    targets: [.executableTarget(name: "LuqAIVideoStudio")]
)
