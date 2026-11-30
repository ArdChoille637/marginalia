// swift-tools-version: 5.9
// Contradiction-finder probe (BUILD-PLAN slice 4). Build kit and outputs: see README.md.
import PackageDescription
let package = Package(
  name: "contraprobe",
  platforms: [.macOS(.v14)],
  dependencies: [
    .package(path: "/Volumes/ExtSSD/Claude/marginalia-build/local/mlx-swift"),   // patched: skips .metal sources
    .package(url: "https://github.com/ml-explore/mlx-swift-lm", exact: "3.33.0"),
    .package(url: "https://github.com/huggingface/swift-huggingface", from: "0.9.0"),
    .package(url: "https://github.com/huggingface/swift-transformers", from: "1.3.0"),
  ],
  targets: [.executableTarget(name: "contraprobe", dependencies: [
    .product(name: "MLX", package: "mlx-swift"),
    .product(name: "MLXLLM", package: "mlx-swift-lm"),
    .product(name: "MLXLMCommon", package: "mlx-swift-lm"),
    .product(name: "MLXHuggingFace", package: "mlx-swift-lm"),
    .product(name: "MLXGuidedGeneration", package: "mlx-swift-lm"),
    .product(name: "MLXEmbedders", package: "mlx-swift-lm"),
    .product(name: "HuggingFace", package: "swift-huggingface"),
    .product(name: "Tokenizers", package: "swift-transformers"),
  ])]
)
