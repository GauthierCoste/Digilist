// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Digilist",
    platforms: [.macOS(.v26)],
    targets: [
        .target(name: "Noyau"),
        .target(name: "Interface", dependencies: ["Noyau"], swiftSettings: [.defaultIsolation(MainActor.self)]),
        .executableTarget(name: "Digilist", dependencies: ["Interface"], swiftSettings: [.defaultIsolation(MainActor.self)]),
        .executableTarget(name: "Recette", dependencies: ["Interface", "Noyau"], swiftSettings: [.defaultIsolation(MainActor.self)]),
        .testTarget(name: "NoyauTests", dependencies: ["Noyau"]),
    ]
)
