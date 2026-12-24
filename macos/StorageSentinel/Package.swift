// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "StorageSentinel",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "StorageSentinel", targets: ["StorageSentinel"])],
    targets: [.executableTarget(name: "StorageSentinel")]
)
