// swift-tools-version: 6.0
// Marginalia — the app (docs/BUILD-PLAN.md).
// Build (Command Line Tools only; Xcode beta's xcrun is broken on this Mac):
//   DEVELOPER_DIR=/Library/Developer/CommandLineTools swift build -c release \
//     --scratch-path /Volumes/ExtSSD/Claude/marginalia-build/app-build
//   ./bundle.sh
// MLX needs the patched local mlx-swift (skips .metal sources) and the prebuilt mlx.metallib next to the
// binary; both live in the build kit on ExtSSD (research/probes/prompt-test/REBUILD.md).
import PackageDescription

let package = Package(
  name: "Marginalia",
  platforms: [.macOS(.v15)],
  products: [.library(name: "MarginaliaKit", targets: ["MarginaliaKit"])],
  dependencies: [
    .package(path: "/Volumes/ExtSSD/Claude/marginalia-build/local/mlx-swift"),
    .package(url: "https://github.com/ml-explore/mlx-swift-lm", exact: "3.33.0"),
    .package(url: "https://github.com/huggingface/swift-huggingface", from: "0.9.0"),
    .package(url: "https://github.com/huggingface/swift-transformers", from: "1.3.0"),
  ],
  targets: [
    // Pure Swift: files, essay pipeline rules, database. No model inside, so it's testable headless.
    .target(name: "MarginaliaKit"),
    // The only part that touches MLX: the two reader calls and the same-topic embedder.
    .target(name: "MarginaliaEngine", dependencies: [
      "MarginaliaKit",
      .product(name: "MLX", package: "mlx-swift"),
      .product(name: "MLXLLM", package: "mlx-swift-lm"),
      .product(name: "MLXLMCommon", package: "mlx-swift-lm"),
      .product(name: "MLXHuggingFace", package: "mlx-swift-lm"),
      .product(name: "MLXGuidedGeneration", package: "mlx-swift-lm"),
      .product(name: "MLXEmbedders", package: "mlx-swift-lm"),
      .product(name: "HuggingFace", package: "swift-huggingface"),
      .product(name: "Tokenizers", package: "swift-transformers"),
    ]),
    .executableTarget(name: "Marginalia", dependencies: ["MarginaliaKit", "MarginaliaEngine"]),
    .executableTarget(name: "marginalia-selftest", dependencies: ["MarginaliaKit"]),
    // CMUdict lookups, syllables and rhyme classes, headless (Phase B, research/21). No model.
    .executableTarget(name: "marginalia-pronounce", dependencies: ["MarginaliaKit"]),
    .executableTarget(name: "marginalia-check", dependencies: ["MarginaliaKit", "MarginaliaEngine"]),
  ],
  swiftLanguageModes: [.v5]
)
