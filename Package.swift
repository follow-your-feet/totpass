// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "TOTPass",
    platforms: [.macOS(.v13)],
    targets: [.executableTarget(name: "TOTPass", path: "Sources", exclude: ["TOTPassiOS", "Shared/en.lproj", "Shared/de.lproj", "Shared/es.lproj", "Shared/fr.lproj", "Shared/it.lproj", "Shared/nl.lproj", "Shared/pl.lproj", "Shared/pt-BR.lproj", "Shared/pt-PT.lproj", "Shared/ru.lproj", "Shared/tr.lproj", "Shared/uk.lproj"])]
)
