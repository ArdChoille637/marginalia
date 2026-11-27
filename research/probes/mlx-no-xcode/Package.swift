// swift-tools-version: 5.9
import PackageDescription
let package = Package(
  name: "mlxprobe",
  platforms: [.macOS(.v14)],
  dependencies: [.package(path: "../local/mlx-swift")],
  targets: [.executableTarget(name: "mlxprobe", dependencies: [.product(name: "MLX", package: "mlx-swift")])]
)
