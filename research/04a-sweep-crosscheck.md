# Cross-check of the Swift/MLX baseline sweep — 2026-11-26

This checks `research/04-swift-mlx-baseline-sweep.md` (from Michael's Downloads, filed as `03-swift-mlx-baseline-sweep.md`) against primary sources and against this Mac's own probe (`03-foundationmodels-probe.md`). The "02-claude-science-report" it cites was **not** in Downloads.

## ❌ Contradicted by primary sources or by the probe

| Sweep claim | What's actually true | Evidence |
|---|---|---|
| **Part C:** "The `mlx-metal` SPM package ships a prebuilt `.metallib`… `swift build` works without the Metal compiler" | **False as stated.** The official README says: "SwiftPM (command line) cannot build the Metal shaders so the ultimate build has to be done via Xcode." `ml-explore` has no official `mlx-metal` Swift package. | `ml-explore/mlx-swift` README lines 89–90; `gh` search of `ml-explore` repos |
| `@Generable` "generally reliable" (Part B) | On this Mac the **`@Generable`/`@Guide` macros don't compile**. The `FoundationModelsMacros` plugin ships only with Xcode, not Command Line Tools. A runtime `DynamicGenerationSchema` works instead. | probe, 2026-11-26 |
| No mention of safety filtering | **Structured mode blocks ordinary dark fiction** ("…morning of the funeral…" → "May contain sensitive content"), even with permissive guardrails. Only plain-text + permissive gets through. | probe |
| Recommended repo `mlx-community/Qwen3.5-4B-Instruct-4bit` | **Doesn't exist.** The real repos are `mlx-community/Qwen3.5-4B-4bit` and `mlx-community/Qwen3.5-4B-MLX-4bit`. | HF API: 401 vs 200 |
| "Qwen3.5-7B 4-bit" (memory, tier, and scaling tables) | **No Qwen3.5-7B exists** in mlx-community. The Qwen3.5 dense sizes found are 4B, 9B, and 27B. | HF API: 401 |
| `BGProcessingTask` for overnight (Q-FM1) | `BGTaskScheduler` is an iOS API. macOS uses a LaunchAgent / `NSBackgroundActivityScheduler` (sweep §F). | earlier sweep F notes |
| `detectCapabilities()`: 16 GB → FoundationModels only | It contradicts its own scaling table and Part D, which both say a 4B MLX model fits on 16 GB with 6–7 GB to spare. **Our plan:** 16 GB runs MLX 4B. | internal inconsistency |
| LUAR/Wegmann via `.mlpackage` with "one-time Python conversion" | Breaks the **no-Python rule**. For now style retrieval uses `NLContextualEmbedding` and style features. An embedding model only gets in if it's available pre-converted or loads in MLX Swift directly. | DECISIONS 2026-11-26 |

## ⚠️ Plausible but unverified (treat numbers as estimates)

- **KV-cache arithmetic for Qwen3.5-4B** assumes standard attention in every layer. Earlier research found Qwen3.5 is a **hybrid (Gated DeltaNet + attention)** design. Most layers carry a recurrent state, not a KV cache. So the memory figures are likely *overestimates*, which is safe, but `RotatingKVCache` and saved-to-disk caches may not apply to the recurrent layers. This needs testing.
- **Benchmark sources** such as mlxserve.com and posttrainllm.com, and model names like "LFM3-1.7B", "Ornith-1.5-9B", and "AFMTextV7", weren't checked. The 9B ≈ 32–36 tok/s figure is consistent with the earlier sweep's ≈30 tok/s.
- **mlx-swift-lm 3.x → 4.x API break and the ekryski fork:** not checked. Pin exact versions either way.
- Small naming slips: `swift-transformers` is `huggingface/swift-transformers`, not ml-explore. `mx.save()` is the Python name; Swift uses `MLX.save(arrays:url:)`.

## ✅ Consistent and worth adopting

- **Three invariants:** always chunk, so no whole document goes in one call; the engine sits behind a protocol with automatic tier selection; the Swift validator is independent of the engine. These match our architecture.
- **FoundationModels context ≈ 4,096 tokens on M1 Pro;** first-token time ≈ 3–4 s. The probe measured 3.35 s cold and 1.28 s warm.
- **Chunk-and-stitch for the overnight pass:** about 2,000-token chunks with a 400-token overlap, merged in Swift.
- **The M3 Pro bandwidth trap:** 150 GB/s, below the M1 Pro's 200 GB/s. Pick tiers by *measured* tok/s (a startup calibration probe), not by chip name or RAM.
- **Memory:** 4B 4-bit runs about 3.5 GB total and fits comfortably; 9B is too tight for the 16 GB baseline.
- **Xcode `.xip` is free from developer.apple.com.**

## 🔎 New lead found during the cross-check (no-Xcode MLX route)

- `mlx-swift`'s SwiftPM build uses **precompiled (non-JIT) kernels**. At runtime it looks for `default.metallib` inside the `mlx-swift_Cmlx` resource bundle. It pins **MLX_VERSION 0.32.0** (Package.swift lines 256–257, 320, 341).
- This Mac already has the **matching prebuilt `mlx.metallib` from mlx-metal 0.32.0** (162 MB). It sits in `~/ds/…/site-packages/mlx/lib/` and is a compiled Metal binary, not Python.
- **Hypothesis:** a `swift build` of mlx-swift, with that file copied in as `mlx-swift_Cmlx.bundle/default.metallib`, runs MLX on the GPU with no Xcode.
- One build-and-run test would confirm it. It's the sweep's gate Q-MLX1, answered by a different mechanism than the sweep proposed.

## Gate status

| Gate | Status |
|---|---|
| Q-FM5 FoundationModels runs on M1 Pro | ✅ (probe) |
| Q-FM1 FoundationModels from a headless background process | ⏳ needs a test |
| **Q-MLX1 MLX Swift without Xcode** | ⏳ **metallib-copy test** (lead above) |
| Q-MLX3 model download in a sandboxed app | ⏳ (only matters for App Store distribution) |
