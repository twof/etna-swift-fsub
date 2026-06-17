// swift-tools-version: 6.2
import PackageDescription
import Foundation

// PropertyTestingKit requires the patched Swift toolchain (parameter packs) and
// macOS 26. Build via ./scripts/swift-toolchain.sh, not system `swift`.
//
// `-sanitize-coverage=edge,pc-table` instruments the code under test so PTK's
// SanCovHooks can observe edge coverage; `-sanitize=undefined` matches PTK's own
// build. Any product linking the instrumented `FSUB` module must also link PTK
// (which provides the SanitizerCoverage callbacks).
// Compiler-generated edges are filtered at COMPILE time by PropertyTestingKit's
// TagCompilerGenerated LLVM pass plugin (PTK deleted its runtime edge filter).
// The dylib is built by ../PropertyTestingKit/scripts/build-llvm-plugins.sh,
// which swift-toolchain.sh invokes before building.
let ptkPluginDir = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent()
    .appendingPathComponent("../PropertyTestingKit/.build/llvm-plugins")
    .standardizedFileURL
func loadPass(_ name: String) -> [String] {
    ["-Xfrontend", "-load-pass-plugin=\(ptkPluginDir.appendingPathComponent(name + ".dylib").path)"]
}

let sanitize: [SwiftSetting] = [
    .unsafeFlags(["-sanitize=undefined", "-sanitize-coverage=edge,pc-table"] + loadPass("TagCompilerGenerated"))
]

let package = Package(
    name: "etna-swift-fsub",
    platforms: [.macOS(.v26)],
    products: [
        .executable(name: "fsub", targets: ["Solve"]),
        .executable(name: "fsub-sampler", targets: ["fsub-sampler"]),
        .executable(name: "fsub-diff", targets: ["fsub-diff"]),
    ],
    dependencies: [
        .package(path: "../PropertyTestingKit"),
    ],
    targets: [
        // System under test + spec + decoders. Instrumented for coverage.
        .target(
            name: "FSUB",
            swiftSettings: sanitize
        ),
        // PTK-backed bespoke generator + coverage-guided solve/sample strategy.
        .target(
            name: "FSUBGen",
            dependencies: [
                "FSUB",
                .product(name: "PropertyTestingKit", package: "PropertyTestingKit"),
            ],
            swiftSettings: sanitize
        ),
        // Target dir is `Solve` (not `fsub`) to avoid a case-insensitive
        // filesystem clash with the `FSUB` library; the product is still `fsub`.
        .executableTarget(
            name: "Solve",
            dependencies: ["FSUBGen"],
            swiftSettings: sanitize
        ),
        .executableTarget(
            name: "fsub-sampler",
            dependencies: ["FSUBGen"],
            swiftSettings: sanitize
        ),
        // Differential-oracle helper: stdin terms -> type + normal form, for
        // cross-checking against the independent Haskell reference implementation.
        .executableTarget(
            name: "fsub-diff",
            dependencies: [
                "FSUB",
                // Provides the SanitizerCoverage runtime for the instrumented FSUB module.
                .product(name: "PropertyTestingKit", package: "PropertyTestingKit"),
            ],
            swiftSettings: sanitize
        ),
        .testTarget(
            name: "FSUBTests",
            dependencies: [
                "FSUB",
                // GeneratorTests exercises the bespoke generator's well-typedness invariant.
                "FSUBGen",
                // Provides the SanitizerCoverage runtime for the instrumented FSUB module.
                .product(name: "PropertyTestingKit", package: "PropertyTestingKit"),
            ],
            swiftSettings: sanitize
        ),
    ]
)
