# Qwen3.5-4B via MLX Swift, no Xcode, no Python: probe result, 2026-11-26

**Result: ✅ a real LLM generation runs in Swift on this M1 Pro with Command Line Tools only.**

## Stack
- `mlx-swift` **0.33.0** (MLX core = **v0.32.4**, commit 36969c0), patched locally with `exclude: "mlx-generated/metal"` (research/06)
- `mlx-swift-lm` **3.33.0** + `swift-huggingface` ≥0.9.0 + `swift-transformers` ≥1.3.0 (`#huggingFaceLoadModelContainer` macro; SwiftPM-built macros work with CLT)
- Model: `mlx-community/Qwen3.5-4B-4bit`, chat with `enable_thinking: false`, temperature 0, at most 220 tokens
- Shader file: **`mlx.metallib` from `mlx_metal-0.32.4-py3-none-macosx_26_0_arm64.whl`** (PyPI), extracted with `unzip`, placed next to the binary
  - wheel SHA-256 `514df92d41a286895d2564b4b18f4da45096bd7a4a0c47e1042f345ad5a7f936`
  - metallib SHA-256 `c6d7a3facb83568f6e4cb2cf4a8c736ee29302571a48343cb9a3a4d1cd3e3893` (214 MB)

## The version trap (important)
The first run used the mlx-metal **0.32.0** shader file. The model loaded, then crashed: `Unable to load function gated_delta_fused_chunk_float_128_128_16_32_8`. That's the fused kernel for Qwen3.5's Gated-DeltaNet layers, which isn't in 0.32.0. **The shader file must match the exact MLX core tag inside mlx-swift**, not just "0.32.x". Map it with `gh api repos/ml-explore/mlx-swift/contents/Source/Cmlx/mlx?ref=<tag>` → commit → `ml-explore/mlx` tag. Pin both by version and SHA-256.

## Measurements (model already downloaded; first download took ~45 s)
| | |
|---|---|
| Model load (cached) | 0.8 s |
| Call 1 (incl. kernel warm-up) | 6.70 s |
| Call 2 | 1.91 s |
| Call 3 | 0.99 s |
| Peak memory footprint | **3.09 GB** (max RSS 2.39 GB) |
| Safety filter | none. The funeral and violence sentences were processed normally |

## What the model said
1. *"The letter that Agnes had carried … was, she thought, perhaps not entirely meant for her."*
   - span `The letter that Agnes had carried folded in her coat pocket since the morning of the funeral` (verbatim ✅) → "The letter Agnes had carried, folded in her coat pocket…" (**duplicate option**)
   - span `was, she thought, perhaps not entirely` (verbatim ✅) → "was, she thought, perhaps not" / "was, she thought, perhaps"

   Plausible hedge trims. The second option changes meaning.
2. *"He hit the man until the man stopped moving…"*: flagged the **whole sentence**, then mostly fixed the repeated "the man" → "he". That's a valid edit with the wrong span size.
3. *"She set it on the table between them."* (a clean sentence): **over-edited** ("placed", "set it down"). The V5 check rejects "placed" as a new content word. "down" needs an allow-list decision.

**Takeaway:** Qwen3.5-4B is clearly better than FoundationModels (better span choice, real hedge handling, no content blocking), and roughly 2× faster when warm. It still over-edits clean text and duplicates options, exactly as the research predicted. So the validator (V1–V8 + dedupe + scope diff), the "empty list is OK" few-shot examples, and the gold-set calibration all stay load-bearing. Guided JSON (MLXGuidedGeneration) wasn't used here: the output was valid JSON anyway. The next probe should add guided generation + fork-per-call caching.

## Not yet proven
- MLXGuidedGeneration with our schema; `savePromptCache`/`fork` with the hybrid cache
- App-bundle placement of the metallib; long-run thermals; Gemma 4 E4B A/B
- **SwiftPM warning:** overriding mlx-swift with a local path while mlx-swift-lm pulls it by URL gives "Conflicting identity … will be escalated to an error in future versions." For the real project, **fork both** (or vendor them) so mlx-swift-lm points at the patched mlx-swift.

Source: `research/probes/mlx-llm/`.
