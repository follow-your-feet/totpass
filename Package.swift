// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "TOTPass",
    platforms: [.macOS(.v13)],
    targets: [.executableTarget(name: "TOTPass", path: "Sources", exclude: ["TOTPassiOS", "Shared/en.lproj", "Shared/de.lproj"])]
)
