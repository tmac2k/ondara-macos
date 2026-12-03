// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "OndaraMenu",
    platforms: [.macOS(.v14)],
    targets: [
        // Search, ranking, config, themes, and the keyboard state machine.
        // No AppKit, so it is testable headless and portable to other frontends.
        .target(name: "OndaraMenuCore"),
        // The optional Omarchy theme integration: palette parsing, the adapter
        // to Ondara's appearance contract, storage, Git, and catalogs. It may use
        // Core; Core never uses it. Leave it out and the app builds without it.
        .target(name: "OndaraOmarchy", dependencies: ["OndaraMenuCore"]),
        // The resident AppKit launcher. The same binary is the `ondara-menu` CLI.
        .executableTarget(
            name: "OndaraMenu",
            dependencies: ["OndaraMenuCore", "OndaraOmarchy"],
            swiftSettings: [.defaultIsolation(MainActor.self)],
            linkerSettings: [.linkedFramework("Carbon")]
        ),
        .testTarget(name: "OndaraSocketTests", dependencies: ["OndaraMenu"]),
        .testTarget(name: "OndaraMenuCoreTests", dependencies: ["OndaraMenuCore"]),
        .testTarget(name: "OndaraOmarchyTests", dependencies: ["OndaraOmarchy", "OndaraMenuCore"]),
    ]
)
