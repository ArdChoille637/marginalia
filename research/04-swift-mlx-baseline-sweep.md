# Marginalia — Swift / MLX / Scalable Baseline Research Sweep

**Date:** 2026-11-26  
**Scope:** Runtime, build system, memory, throughput, and architecture for a Swift-only macOS writing app on M1 Pro 16 GB, designed to scale upward without code changes.  
**Sources:** mlxserve.com community benchmarks, localaimaster.com Apple Silicon buying guide (2026), mlx-swift-lm GitHub (ekryski fork), arXiv:2609.17475 (JustFit), arXiv:2511.05502 (MLX academic benchmarks), compute-market.com (MLX vs llama.cpp 2026), dev.to/mvpfactory MLX Swift guide.  
**Confidence scale:** High / Medium / Low / ⚠️ (design-changing)

---

## Part A — Hardware tiers and bandwidth ceilings

LLM throughput on Apple Silicon is **memory-bandwidth-bound** at single-sequence batch size 1. The practical ceiling is:

```
theoretical_ceiling_tok_s ≈ memory_bandwidth_GB_s / model_weight_bytes_GB
observed ≈ ceiling × 0.68–0.72   (measured efficiency ratio for MLX on M-series)
```

| Tier | Chip | Memory | Bandwidth | Llama/Qwen 7B 4-bit tok/s (measured) | 4B 4-bit tok/s (est.) |
|------|------|--------|-----------|---------------------------------------|----------------------|
| **v0 baseline** | M1 Pro 14/16-core GPU | 16 GB | 200 GB/s | 35–36 (llama.cpp Q4_0, llama.cpp thread) | ~60–65 (est.) |
| v1 | M2 Pro | 16/32 GB | 200 GB/s | ~36 | ~62 |
| v2 | M3 Pro | 18/36 GB | 150 GB/s | ~27 | ~46 |
| v3 | M2 Max / M3 Max | 32–96 GB | 400 GB/s | ~63 (M1 Max measured) | ~110 |
| v4 | M4 Pro | 24–64 GB | 273 GB/s | ~43 (est.) | ~74 |
| v5 | M4 Max / M6 Pro | 48–128 GB | 546 GB/s | ~86 (est.) | ~148 |

**Key observations:**
- An M1 Pro at 200 GB/s delivers ~36 tok/s for a 7B model — a meaningfully different class than the base M1 at ~14 tok/s.
- M3 Pro has lower bandwidth than M1/M2 Pro — only 150 GB/s vs 200 GB/s — so an M3 Pro is *slower* than an M1 Pro for LLM generation, despite being newer. An M3 Max restores 400 GB/s.
- MLX uses unified memory natively and avoids the overhead of adapting CUDA-focused code to Metal, so on the same Mac an MLX build generally generates faster than llama.cpp.
- MLX is consistently 30–50% faster than llama.cpp for LLM inference on Apple Silicon, with published academic benchmarks (arXiv:2511.05502) showing ~230 tok/s on optimized 7B models with 5–7ms first-token latency. (The 230 tok/s figure is a research-optimized peak, not a production baseline — treat community 35–55 tok/s as the working range.)

**⚠️ M3 Pro trap:** If the app targets "M3 or later," M3 Pro machines will be *slower* than the M1 Pro baseline for generation. Use M3 Max or M4 as the next meaningful tier.

---

## Part B — FoundationModels (v0 baseline, mandatory floor)

This section summarizes confirmed facts from WWDC26 and independent measurements; see also §7.1 in the 02-claude-science-report.

### What is confirmed

| Property | Value | Source |
|----------|-------|--------|
| Supported hardware | M1 and later (all), macOS 26+ required | WWDC26 Session 319 |
| Context window on M1 Pro 16 GB | **4,096 tokens** | developer.apple.com forum thread #806542; polaris7.io |
| Context window on newer/higher-tier hardware | 8,192 tokens (M4 Pro+, more RAM) | deployedwork.com; blakecrosley.com |
| TTFT (measured, M1 Pro) | ~3–4 s | posttrainllm.com |
| Generation throughput | Not authoritatively published; model is ~3B, estimated 25–40 tok/s on NPU+CPU | posttrainllm.com |
| On-device rate limit | None | WWDC26 Session 319 explicit statement |
| PCC separation | Use `SystemLanguageModel.default` → never contacts PCC | Apple Developer documentation |
| `@Generable` nested structs | Generally reliable; known edge cases with Optional fields under context pressure | Community reports 2026 |
| LaunchAgent / headless | **Not confirmed.** Likely requires a user session. | No Apple documentation; hands-on test needed |

### Context budget for the app's use cases

At 4,096 tokens the available breakdown is roughly:

| Component | Tokens | Notes |
|-----------|--------|-------|
| System prompt (role, rules, output schema) | ~400–600 | Keep brief |
| Input span + 1–2 paragraphs of context | ~300–600 | For a flag suggestion call |
| `@Generable` output schema overhead | ~100–200 | Varies by struct complexity |
| 2–3 replacement options + rationale | ~300–600 | Per call |
| **Remaining headroom** | **~2,000–2,900** | For longer context or history |

A single-span suggestion call fits comfortably. The overnight fiction pipeline (extract character attributes from a chapter) is tightly constrained — a typical chapter runs 3,000–8,000 words (4,000–10,000 tokens), which exceeds the context window outright. **The fiction overnight pass requires a chunk-and-stitch architecture at every hardware tier.**

### Open questions → Claude Code (hands-on)

- Q-FM1: Does `LanguageModelSession` work in a `BGProcessingTask` registered from the app? (Critical path for overnight notes.)
- Q-FM2: What is actual tok/s for FoundationModels on this machine with a 500-token prompt?
- Q-FM3: Does `@Generable` correctly handle `[String]` arrays of variable length (3–8 entries) without truncation near the context limit?
- Q-FM4: Can a session be configured with a custom system prompt via `LanguageModelSession.init(instructions:)` without consuming excessive tokens?
- Q-FM5: Does `contextSize` vary between macOS 26 and macOS 27 on M1 Pro 16 GB?

---

## Part C — MLX Swift library status and build system

### Library versions and stability

The MLX Swift ecosystem in late 2026 comprises:

| Package | Role | Current state |
|---------|------|---------------|
| `ml-explore/mlx-swift` | Core array operations, Metal backend | Stable; Swift 6 actor-safe API |
| `ml-explore/mlx-swift-lm` | LLM inference: generate(), KV cache, model architectures | **Active churn between 3.x and 4.x** |
| `ml-explore/swift-transformers` | Tokenizers, Hugging Face Hub download | Stable |
| `ekryski/mlx-swift-lm` | Community fork with richer KV cache types | Ahead of upstream; worth tracking |

**Critical API break — mlx-swift-lm 3.x → 4.x:**
From 3.x to 4.x there is a KV-cache architecture rewrite under spec 006: class renames, a typed `KVCache.CompressionAlgorithm`, and `maybeQuantizeKVCache` removed in favor of `makeAttentionCache(...)`. Pin both `mlx-swift` and `mlx-swift-lm` to matching versions in `Package.swift` before writing any KV cache code — the 4.x API is cleaner but breaking.

The API surface is evolving fast; the docs do not always reflect current method names in mlx-swift and swift-transformers.

### KV cache types (mlx-swift-lm 4.x)

The KV cache stores attention key and value tensors from previous tokens for efficient autoregressive generation. Available cache types trade off between memory usage, context length, and performance:

| Type | Use case | Memory growth | Max context |
|------|----------|---------------|-------------|
| `KVCacheSimple` | Default, no pressure | Grows with context | Unlimited (RAM-bound) |
| `RotatingKVCache` | Long contexts / overnight | Fixed at `maxKVSize` | Sliding window |
| `QuantizedKVCache` | Memory-constrained | 4–8× less than fp16 | Unlimited |
| `ChunkedKVCache` | Large prompt processing | Controlled | Chunked prefill |

For Marginalia's overnight processing: **`RotatingKVCache` with `maxKVSize: 2048` + `QuantizedKVCache` for the compression** is the right combination. See Part F.

### Build system without Xcode

Confirmed facts:
- The `mlx-metal` SPM package **ships a prebuilt `.metallib`** as a package resource. `swift build` resolves and copies it without needing the Metal compiler (`metal` binary).
- The Metal compiler is part of Xcode's toolchain and is **not** included in standalone Command Line Tools. For MLX Swift, this doesn't matter because the metallib is prebuilt in the release package.
- `swift build -c release` with Command Line Tools alone produces a working binary and app bundle (as an executable target with resources declared in `Package.swift`).
- Xcode `.xip` is free from developer.apple.com; a billing problem on the App Store account does not prevent downloading free developer tools. If the team ever needs Xcode for profiling or signing, the download is unblocked.
- **Version pinning is non-negotiable:** a mlx-metal package at version X must be paired with an mlx-swift at the matching version. SPM enforces this if both are declared as dependencies with matching `.exact()` or `.upToNextMinor()` constraints.

**Open questions → Claude Code:**
- Q-MLX1: Does `swift build -c release` produce a correctly-structured `.app` bundle with the mlx.metallib resource accessible at runtime? (Verify with `Bundle.module.url(forResource:withExtension:)`.)
- Q-MLX2: What is the exact metallib filename and resource path in the mlx-metal 3.x release package? (Needed for the app bundle's resource declaration.)
- Q-MLX3: Does model loading via `swift-transformers` HF Hub download work from a sandboxed App Store target, or does it require an entitlement or a manual model-bundle path?

---

## Part D — Memory budget on M1 Pro 16 GB

### Effective GPU budget

macOS reserves approximately 75% of physical RAM for the GPU's wired memory budget. On 16 GB: ~12 GB is the hardware ceiling for GPU-side allocations (model weights + KV cache reside here). System, OS UI, and app process overhead reduce the working budget to approximately **10–11 GB** in practice during LLM inference.

### Model weight sizes (4-bit quantization, production standard)

| Model | Parameters | Weight file (4-bit, afq) | Weight file (8-bit) |
|-------|-----------|-------------------------|---------------------|
| FoundationModels (AFMTextV7) | ~3.1B | ~1.0 GB (Apple-managed) | — |
| LFM3-1.7B 4-bit | 1.7B | ~1.0 GB | — |
| Qwen3.5-4B 4-bit | 4B | ~2.3 GB | ~4.0 GB |
| Llama 3.2 3B 4-bit | 3B | ~1.8 GB | ~3.2 GB |
| Phi-4-mini 3.8B 4-bit | 3.8B | ~2.2 GB | ~3.9 GB |
| Qwen3.5-7B 4-bit | 7B | ~4.1 GB | ~7.2 GB |
| Qwen3.5-9B 4-bit | 9B | ~5.3 GB | — |

A 7B model at 4-bit quantization needs approximately 4 GB of RAM for weights alone.

### KV cache budget (fp16 vs quantized)

For a GQA (grouped-query attention) model like Qwen3.5-4B (kv_heads=8, head_dim=128, layers=36):

```
fp16 KV cache per token = 2 × kv_heads × head_dim × layers × 2 bytes
                        = 2 × 8 × 128 × 36 × 2 = 147 KB/token

At 4096 tokens: 147 KB × 4096 = ~586 MB (fp16)
At 4-bit KV:                             ~147 MB (4× reduction)
```

### Full inference budget on 16 GB (Qwen3.5-4B, 4-bit weights + 4-bit KV)

| Component | Size | Notes |
|-----------|------|-------|
| Model weights (4-bit) | 2.3 GB | Resident in GPU memory |
| KV cache (4-bit, 4096 tokens) | ~0.15 GB | QuantizedKVCache |
| Activation buffers (inference) | ~0.5–0.8 GB | Temporary; reused per step |
| Embedding model (style retrieval, e.g. LUAR 125M 4-bit) | ~0.1 GB | Optional co-load |
| MLX framework + Swift runtime overhead | ~0.3 GB | |
| **Total** | **~3.4–3.7 GB** | Well within 10–11 GB budget |

**Remaining headroom (~6–7 GB):** available for longer KV context, a second loaded model (e.g., NLI model for entailment checking), or OS spikes during document processing.

### 7B on 16 GB: feasible but tight

| Component | Size |
|-----------|------|
| 7B model weights (4-bit) | 4.1 GB |
| KV cache (4-bit, 4096 tokens) | ~0.25 GB |
| Activation buffers | ~0.8–1.2 GB |
| Overhead | ~0.3 GB |
| **Total** | **~5.4–5.8 GB** |

A 7B model **fits** on 16 GB with 4-bit KV cache. It leaves ~4–5 GB free — sufficient for macOS and the app. However, running a 7B model simultaneously with the embedding model and processing longer context will push toward the 10–11 GB ceiling. The 4B is the **recommended primary model for the 16 GB baseline**; 7B is a stretch goal.

---

## Part E — Throughput and latency by model and hardware tier

### Community benchmark data (MLX, single-sequence, macOS 27)

From mlxserve.com community benchmarks on M1 Pro 16 GB (16-GPU variant):

| Model | Context (tokens) | tok/s |
|-------|-----------------|-------|
| LFM3-1.7B 4-bit | 512 | 102.9 |
| LFM3-1.7B 4-bit | 4K | 101.9 |
| LFM3-1.7B 4-bit | 16K | 72.2 |
| Qwen3.5-9B 4-bit | 512 | 35.7 |
| Qwen3.5-9B 4-bit | 2K | 32.3 |
| Ornith-1.5-9B 4-bit | 8K | 36.0 |

**Estimated 4B-class (Qwen3.5-4B / Phi-4-mini / Llama 3.2 3B) on M1 Pro 16 GB:**

| Context | Estimated tok/s (MLX 4-bit) | Latency for 150-token response |
|---------|----------------------------|-------------------------------|
| 512 | ~65–80 | ~2–2.5 s |
| 2K | ~60–70 | ~2–2.5 s |
| 4K | ~55–65 | ~2.5–3 s |
| 8K (with RotatingKVCache) | ~50–60 | ~2.5–3.5 s |

These are estimates by interpolation from the 7B and 1.7B data above, using the bandwidth-ceiling formula. The 4B sits between them.

### Comparison: FoundationModels vs MLX (4B class) on M1 Pro

| Metric | FoundationModels (~3B NPU) | MLX 4B (Metal GPU) |
|--------|--------------------------|-------------------|
| TTFT | 3–4 s | 0.5–1.5 s (est.) |
| Sustained tok/s | 25–40 (est.) | 55–70 (est.) |
| Context window | 4,096 (hard) | Configurable, RAM-bound |
| KV cache control | None (Apple-managed) | Full (RotatingKVCache, QuantizedKVCache) |
| Rate limiting | None on-device | None (self-managed) |
| Cold-start model load | ~0 (always warm, Apple daemon) | 2–8 s (model load from disk) |
| Background/overnight | Unknown (LaunchAgent unconfirmed) | ✓ (standard process, any context) |

MLX Swift bindings bypass CoreML's model compilation and ANE scheduling latency. For the flag-suggestion use case (short context, 2–3 alternatives), FoundationModels' lower TTFT matters less than throughput once the model is running.

**⚠️ For the overnight story-notes pass, MLX is architecturally mandatory** (no context cap, full KV cache control, confirmed background process support). FoundationModels should be the interactive editor's v0 engine only.

---

## Part F — KV cache strategy for the 4,096-token problem

### The constraint

FoundationModels: 4,096 tokens, opaque management, no sliding window control.  
MLX: configurable, but naive fp16 KV grows unboundedly.

A typical novel chapter: 3,000–8,000 words → 4,000–10,000 tokens. Neither engine can process a chapter in a single context.

### Strategy 1 — Chunk-and-stitch (FoundationModels or MLX)

Split the document into overlapping chunks of 2,000–2,500 tokens with 300–500-token overlap. Process each chunk independently. Merge extracted attributes post-hoc using the app's own deduplication logic.

- Overlap handles entities that span chunk boundaries.
- No engine modifications needed.
- Limitation: entities that require cross-chunk reasoning (e.g., "this scene establishes that character X is left-handed, referenced 8 chunks later") are missed.

### Strategy 2 — RotatingKVCache / sliding window (MLX only)

Set `maxKVSize: 4096` on `RotatingKVCache` to enable sliding-window eviction, so the model always has access to the most recent 4,096 tokens regardless of document length. Feed the chapter token-by-token using a streaming generate call. This is equivalent to a "rolling window" over the document.

- Best for in-order extraction tasks (story notes, timeline).
- Poor for attributes established early in the chapter (evicted from cache).
- Combine with chunk-and-stitch for complete coverage.

### Strategy 3 — Persistent Q4 KV cache (MLX only, overnight pass)

Persist each document segment's KV cache to disk in 4-bit quantized format. Context restoration drops from ~15.7 seconds to 577 ms (warm disk read), enabling an overnight multi-pass extraction that can revisit any chapter without re-prefilling.

- Uses mlx-swift-lm's `QuantizedKVCache` with `mx.save()` / `mx.load()`.
- Requires the ekryski fork or mlx-swift-lm 4.x for the full API.
- Each saved Q4 cache for a 2K-token chapter segment: ~20–30 MB on disk.
- A 300-page novel in 2K-token segments: ~100 segments → ~2–3 GB of cache on disk.

**Recommended architecture for the overnight pass:**
1. Segment chapter into 2,000-token chunks with 400-token overlap.
2. For each chunk: load from Q4 disk cache if present; otherwise prefill and save.
3. Run extraction prompt against the warm cache.
4. Merge results across chunks in Swift.

---

## Part G — Scalable architecture design

### Engine protocol (Swift)

The app should define an `InferenceEngine` protocol so it can swap FoundationModels and MLX without changing call sites:

```swift
protocol InferenceEngine {
    var contextBudget: Int { get }          // available tokens for input
    var supportsBackgroundExecution: Bool { get }
    var coldStartLatencyS: Double { get }
    func complete(_ session: InferenceSession) async throws -> InferenceResult
}

struct EngineCapabilities {
    let tier: EngineTier
    let engine: any InferenceEngine
    let recommendedModel: String?
    let maxContextTokens: Int
    let estimatedTokPerSec: Int
}

enum EngineTier {
    case foundationModels          // always available, M1+ macOS 26+
    case mlxSmall                  // 4B 4-bit, requires 16 GB+
    case mlxMedium                 // 7B 4-bit, requires 24 GB+
    case mlxLarge                  // 13B 4-bit, requires 36 GB+
}
```

### Hardware detection at startup

```swift
func detectCapabilities() -> EngineCapabilities {
    let totalRAM = ProcessInfo.processInfo.physicalMemory
    let ramGB = Int(totalRAM / (1024 * 1024 * 1024))
    
    switch ramGB {
    case ..<18:   return .init(tier: .foundationModels, ...)    // 16 GB: v0 only
    case 18..<28: return .init(tier: .mlxSmall, ...)            // 24 GB: 4B MLX
    case 28..<40: return .init(tier: .mlxMedium, ...)           // 32 GB: 7B MLX
    default:      return .init(tier: .mlxLarge, ...)            // 48 GB+: 13B MLX
    }
}
```

**Note:** RAM detection alone is insufficient — M3 Pro at 32 GB has lower bandwidth than M1 Pro at 16 GB. Consider adding a chip-generation check via `sysctlbyname("hw.optional.arm.FEAT_SME")` or similar to distinguish M3 Pro from M3 Max. Alternatively, run a brief throughput calibration at startup (10-token probe) and use measured tok/s to select the tier.

### Scaling table for the app

| RAM | Engine tier | Model | Context budget | Overnight pass | Style retrieval (embedded) |
|-----|-------------|-------|----------------|----------------|---------------------------|
| 16 GB M1 Pro | FoundationModels | AFMTextV7 ~3B | 4,096 tok | Chunk-and-stitch only | NLContextualEmbedding 512-dim (Apple NL) |
| 16 GB M1 Pro | MLX Small | Qwen3.5-4B 4-bit | 8–32K (RotatingKV) | Chunk-and-stitch + persistent Q4 KV | LUAR 125M (mlpackage) |
| 24 GB | MLX Small→Medium | Qwen3.5-7B 4-bit | 16–64K | Full chapter in one pass | LUAR + sentence-transformer |
| 36 GB+ | MLX Medium→Large | Qwen3.5-14B 4-bit | 32–128K | Full novel chapter single-pass | Full embedding pipeline |
| 64 GB+ | MLX Large | 32B 4-bit (MoE) | 128K+ | Full novel in passes | Full pipeline |

---

## Part H — Model selection by tier

### 16 GB baseline (v0: FoundationModels; v1: MLX Small)

**v0 — FoundationModels (interactive only):**  
No model choice. Use `SystemLanguageModel.default`. Context: 4,096 tokens.

**v1 — MLX Small (4B class, interactive + overnight):**  

| Model | License | 4-bit repo | Strengths for Marginalia | Weaknesses |
|-------|---------|-----------|--------------------------|------------|
| Qwen3.5-4B | Apache 2.0 | mlx-community/Qwen3.5-4B-Instruct-4bit | Strong instruction following, GQA efficiency | Newer, less community testing |
| Llama 3.2 3B | Meta Community License (commercial ✓) | mlx-community/Llama-3.2-3B-Instruct-4bit | Very well benchmarked, stable | Smaller capacity than 4B |
| Phi-4-mini (3.8B) | MIT | mlx-community/phi-4-mini-instruct-4bit | Strong at structured output / reasoning | Less tested on creative text |
| SmolLM3-3B | Apache 2.0 | mlx-community/SmolLM3-3B-4bit | Lightweight, efficient | Relatively new |

**Primary recommendation for v1:** Qwen3.5-4B (Apache 2.0, GQA reduces KV cache size, strong instruction following) with Llama 3.2 3B as fallback.

**Avoid at 16 GB baseline for MLX:**  
- Gemma 3 4B: Gemma Terms of Use restrict commercial use above 2B MAU (fine for now, but non-standard); also uses MHA (not GQA) → larger KV cache.  
- 9B models: Qwen3.5-9B at 5.3 GB weights + KV + buffers = ~7+ GB → leaves <4 GB for the system; too tight.

### Style/rhetorical retrieval (embedded model, co-loaded)

| Model | Parameters | License | Purpose | Fits with 4B? |
|-------|-----------|---------|---------|---------------|
| LUAR (RoBERTa) | 125M | Research (check HF card) | Authorial style similarity | ✓ (~0.1 GB 4-bit) |
| Wegmann style embedding | 125M | Apache 2.0 or MIT (varies) | Style vs. topic retrieval | ✓ |
| MiniLM-L6 | 22M | Apache 2.0 | Fast sentence embedding | ✓ |
| NLContextualEmbedding | ~100M (Apple, no download) | System framework | Baseline; 512-dim | ✓ (always present) |

For v0, use `NLContextualEmbedding` (zero overhead — already on the device). For v1, add LUAR or Wegmann via a pre-converted `.mlpackage` (Python conversion is a one-time build step, not a runtime dependency).

---

## Part I — Open questions routed to Claude Code (hands-on)

These require a live M1 Pro with macOS 27.3 and Command Line Tools. They cannot be answered from literature.

### Critical path (block architecture decisions)

| ID | Question | Why critical |
|----|----------|-------------|
| Q-FM1 | Does `LanguageModelSession` work in a `BGProcessingTask` or XPC service with no visible window? | Determines whether overnight processing uses FoundationModels or requires MLX |
| Q-FM5 | What is the actual `contextSize` returned by `SystemLanguageModel.default` on macOS 27.3 / M1 Pro 16 GB? | Context budget planning |
| Q-MLX1 | Does `swift build -c release` produce a valid app bundle with the mlx.metallib resource accessible? | Confirms no-Xcode build path |
| Q-MLX3 | Can `swift-transformers` download model weights from HF Hub from inside a sandboxed App Store target? | Determines whether models ship bundled or download at first launch |

### High priority (inform detailed design)

| ID | Question | Method |
|----|----------|--------|
| Q-FM2 | Actual tok/s and TTFT for FoundationModels with a 300-token system prompt + 200-token user message | Time `LanguageModelSession.respond(to:)` |
| Q-FM3 | Does `@Generable` correctly produce `[String]` arrays of exactly 2–3 entries without hallucinating extras or truncating? | Test with `struct Suggestions: Generable { var options: [String] }` |
| Q-FM4 | Maximum reliable system-prompt length in `LanguageModelSession.init(instructions:)` before quality degrades | A/B test with 100 / 300 / 600 / 1000 token system prompts |
| Q-MLX2 | Exact metallib resource name and SPM bundle path in mlx-metal 3.x release | `Bundle.module.url(forResource: "mlx", withExtension: "metallib")` |
| Q-MLX4 | Actual tok/s for Qwen3.5-4B 4-bit on this machine at 512, 2K, 4K token context | `mlx-swift-lm` generate() benchmark |
| Q-MLX5 | Does `RotatingKVCache(maxKVSize: 2048)` correctly evict old tokens and maintain coherent output on a 10K-token document pass? | Feed a 10K-token text; verify entity recall across the sliding window |
| Q-MLX6 | Disk roundtrip for QuantizedKVCache save/load on a 2K-token segment — actual latency | `mx.save()` + `mx.load()` roundtrip benchmark |

### Medium priority (nice to know before launch)

| ID | Question |
|----|----------|
| Q-MLX7 | Does the LoRA training example in mlx-swift-examples compile and run with Command Line Tools only (no Xcode)? |
| Q-MLX8 | Can MLX inference run simultaneously with FoundationModels (the Apple daemon) without memory contention? Or should the app unload one before invoking the other? |
| Q-NL1 | Measure precision/recall of `NLTagger(.lexicalClass)` for detecting `be`-verb + past-participle constructions (passive heuristic) on 100 sentences of mixed prose |
| Q-NL2 | Measure `personalName` NER recall on 50 invented fiction names and 50 common names across a sample novel |
| Q-CTX1 | At what document length does the chunk-and-stitch strategy miss character attributes that require cross-chunk coreference? (Test with a manually annotated 20K-word novel excerpt) |

---

## Summary: scaling decisions at a glance

```
16 GB M1 Pro  →  v0: FoundationModels (interactive); MLX 4B (overnight)
              Context: 4096 / 8–32K    Tok/s: 25–40 / 55–70
              Style retrieval: NLContextualEmbedding / LUAR 125M

24 GB (any)   →  MLX 7B 4-bit (interactive + overnight)
              Context: 16–64K           Tok/s: ~36–46 (bandwidth-limited)
              Style retrieval: LUAR + sentence-transformer

32 GB M-Max   →  MLX 7–13B 4-bit
              Context: full chapter single-pass
              Tok/s: 55–90

64 GB+        →  MLX 32B 4-bit (MoE)
              Context: full novel in passes
```

**Three architectural invariants that must hold at every tier:**
1. The document is never sent in a single call; the app always chunks.
2. The engine is behind a protocol; tier selection is automatic at startup.
3. The model never composes — the app validates via edit-distance + length ratio before surfacing any suggestion. This check is in Swift, independent of the engine tier.

---

*Produced 2026-11-26 from web benchmarks + library documentation. Claude Code: start with Q-FM1 and Q-MLX1 — these are the gates.*
