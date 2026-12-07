// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "make-packs",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "make-packs", path: "Sources/make-packs"),
    ]
)
