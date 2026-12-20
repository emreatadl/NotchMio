// swift-tools-version:5.9
import PackageDescription

// NotchMioCore is plain Foundation so its logic can be unit-tested on any platform.
// The NotchMio app target needs AppKit/SwiftUI and therefore only exists on macOS.
var targets: [Target] = [
    .target(name: "NotchMioCore"),
    .testTarget(name: "NotchMioCoreTests", dependencies: ["NotchMioCore"]),
]
var products: [Product] = [
    .library(name: "NotchMioCore", targets: ["NotchMioCore"]),
]

#if os(macOS)
targets.append(
    .executableTarget(
        name: "NotchMio",
        dependencies: ["NotchMioCore"],
        path: "Sources/NotchMio"
    )
)
targets.append(.testTarget(name: "NotchMioTests", dependencies: ["NotchMio", "NotchMioCore"]))
products.append(.executable(name: "NotchMio", targets: ["NotchMio"]))
#endif

let package = Package(
    name: "NotchMio",
    platforms: [.macOS(.v14)],
    products: products,
    targets: targets
)
