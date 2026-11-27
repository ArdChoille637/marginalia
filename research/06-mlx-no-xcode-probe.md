# MLX Swift without Xcode: probe result, 2026-11-26

**Result: ✅ MLX Swift runs on this M1 Pro's GPU with Command Line Tools only. No Xcode, no Python runtime.**

## Recipe

1. Clone `ml-explore/mlx-swift` at tag **0.33.0**, with submodules. This is the version mlx-swift-lm 3.33.0 uses, and its `MLX_VERSION` is 0.32.0.
2. Patch its `Package.swift` with one line in the `Cmlx` target's `exclude:` list: `"mlx-generated/metal"`. Swift 6.4's SwiftPM otherwise tries to compile the `.metal` files with the `metal` compiler, which Command Line Tools don't have, and the build fails at `CompileMetalFile … scaled_dot_product_attention.metal`.
3. Depend on that local copy (`.package(path: …)`) and run `swift build -c release`. It finished in **79 s**.
4. Place the prebuilt **`mlx.metallib` from mlx-metal 0.32.0** (162 MB, a compiled Metal binary) **next to the executable**. Without it you get "Failed to load the default metallib". With it, MLX runs.

## Measurements

- `Device(gpu, 0)`
- 10 × 2048² fp32 matmul: 0.043 s, which is **≈ 3.96 TFLOP/s**. That's plausible for the 16-core M1 Pro GPU.
- Elementwise and reduction sum check: correct (≈ 4.19 M for 4.19 M elements of 2·N(0,1)+1).

## What's still unproven

- **Transformer kernels**: quantized matmul, scaled-dot-product attention, RoPE, and the Gated-DeltaNet ops Qwen3.5 uses. Only matmul, elementwise and reduce were exercised. If the 0.32.0 metallib were missing a kernel that mlx-swift 0.33.0 calls, it would fail at that op. **The next test is a real Qwen3.5-4B generation through mlx-swift-lm 3.33.0.** That needs a model download of about 2.5–3 GB.
- **Where the shader file comes from**: today it's copied from an existing install (`~/ds/…/mlx/lib/mlx.metallib`). For the real project, the plan is to pin it as a checked-in or downloaded binary with a recorded SHA-256. Fetching the release file from PyPI is a plain HTTPS download of a zip. No Python is executed.
- App-bundle placement (`Contents/MacOS/mlx.metallib` vs. `Resources/`) still needs checking during the M1 bundling script.

Source: `research/probes/mlx-no-xcode/`. Its `Package.swift` points at the patched local mlx-swift. The patch is the one line above.
