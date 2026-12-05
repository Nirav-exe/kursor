// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Kursor",
    platforms: [.macOS(.v15)],
    products: [
        .executable(name: "KursorApp", targets: ["KursorApp"]),
        .executable(name: "kursor-probe", targets: ["kursor-probe"]),
        .library(name: "KursorCore", targets: ["KursorCore"]),
    ],
    targets: [
        // Device protocols, profiles and storage. No UI, fully unit-testable.
        .target(
            name: "KursorCore",
            linkerSettings: [.linkedFramework("IOKit")]
        ),
        // The menu bar + dashboard app.
        .executableTarget(
            name: "KursorApp",
            dependencies: ["KursorCore"]
        ),
        // Command-line tool used to discover and test devices on real hardware.
        .executableTarget(
            name: "kursor-probe",
            dependencies: ["KursorCore"]
        ),
        .testTarget(
            name: "KursorCoreTests",
            dependencies: ["KursorCore"]
        ),
    ],
    swiftLanguageModes: [.v5]
)
