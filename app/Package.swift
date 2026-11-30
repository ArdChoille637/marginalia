// swift-tools-version: 6.0
// Marginalia — the app (BUILD-PLAN.md). Slice 1: writing shell, no AI, no dependencies.
// Build (Command Line Tools only; Xcode beta's xcrun is broken on this Mac):
//   DEVELOPER_DIR=/Library/Developer/CommandLineTools swift build -c release \
//     --scratch-path /Volumes/ExtSSD/Claude/marginalia-build/app-build
//   ./bundle.sh
import PackageDescription

let package = Package(
  name: "Marginalia",
  platforms: [.macOS(.v15)],
  products: [.library(name: "MarginaliaKit", targets: ["MarginaliaKit"])],
  targets: [
    .target(name: "MarginaliaKit"),
    .executableTarget(name: "Marginalia", dependencies: ["MarginaliaKit"]),
    .executableTarget(name: "marginalia-selftest", dependencies: ["MarginaliaKit"]),
  ],
  swiftLanguageModes: [.v5]
)
