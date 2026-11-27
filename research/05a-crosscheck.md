# Cross-check of the external deep-research sweep v1 — 2026-11-26

File: `research/05-deep-research-sweep-v1-external.md` (pasted by Michael). Overall it **agrees with our sweep (01) and the probe (03)**, and is more careful than the 04 sweep. Only new or conflicting points are listed here.

## Verified today
| Claim | Check | Result |
|---|---|---|
| mlx-swift-lm 3.33.0 has `fork(history:)`, guided generation, QuantizedKVCache prefill | GitHub release notes | ✅ released 2026-11-17; #641, #715/#731, #703 present |
| Full Xcode needed: "SwiftPM (command line) cannot build the Metal shaders" | mlx-swift README | ✅ (contradicts the 04 sweep) |
| Gemma 4 E4B is Apache 2.0 | HF API | ✅ upstream `google/gemma-4-E4B-it` = apache-2.0, ungated. ⚠️ The mlx-community 4-bit card's metadata says `gemma` (probably stale). Real repo: `mlx-community/gemma-4-e4b-it-4bit` |
| MLX core version for the no-Xcode metallib lead | Package.swift | mlx-swift 0.33.0 (used by mlx-swift-lm 3.33.0) still defines `MLX_VERSION 0.32.0`, the same as the local prebuilt `mlx.metallib` (mlx-metal 0.32.0). The lead still holds, but the kernel *set* could differ between submodule commits, so only a test will tell |

## New and worth adopting
- **Gemma 4 E4B as the A/B model** against Qwen3.5-4B. Both are Apache 2.0.
- **Fork, don't trim.** Qwen3.5's hybrid layers and Gemma's sliding window can't be trimmed back to a shared prefix. So the plan is to prefill the document prefix once, `savePromptCache` keyed by a paragraph-level hash, and `fork` it per call. This replaces "trim to prefix" in ARCHITECTURE.
- **Feedback-timing evidence:** Conijn, van Zaanen & van Waes (EC-TEL 2019) found immediate feedback "significantly more disruptive" than revision-only feedback (η² = .40), with no difference in revisions. This directly supports the **Drafting-mode default**. A preprint also links immediate AI feedback to "uncritical uptake", which is exactly the voice-erosion risk we want to avoid.
- **Schema detail:** `rationale_code` and `pattern_id` as enums (no free-text advice), and a `maxLength` around 1.3× the span.
- **Validator additions:**
  - a scope check: re-insert the option and diff the whole sentence; any change outside the span means rejection;
  - a length-ratio band of 0.4–1.3;
  - an upper cosine bound (~0.995) to reject no-ops;
  - an exposed "editing strictness" setting.
- **Provenance as a product feature:** an exportable acceptance log, per-suggestion edit-distance badges, and an offline-only network entitlement.
- **Quote attribution works well when the model is given a character roster.** This supports a **user-confirmable character roster** that conditions extraction. It fits our conservative NL-name approach.
- **Sprites:** select the **OGA-BY grant** on multi-licensed LPC parts. Render with SwiftUI `Canvas`, `.interpolation(.none)`, and a cached `CGImage` per character state.
- **Annotations in a range-tracked side model**, not in the attributed string.

## Conflicts with our decisions (we keep ours)
| External sweep | Our decision | Why |
|---|---|---|
| "Prototype prompts in mlx-lm Python" | No Python, even for prototyping | Michael's rule |
| ERRANT-style alignment | Swift token aligner | No Python; same idea |
| `.manuscript` package bundle | Plain folder of `.md` files + hidden `.marginalia/` | Obsidian compatibility (Michael uses Obsidian) |
| mlx-lm LoRA for essay tags | mlx-swift LoRA (M9) | No Python |

## Still open (merged into the Science/hands-on queue)
- Fork cost and warm time-to-first-token with Qwen3.5's hybrid cache in mlx-swift-lm 3.33.
- Which JSON-Schema keywords MLXGuidedGeneration enforces, and whether maxLength/enum hurt 4B quality.
- Validator thresholds on ~500 labelled stylistic edits. Our gold set is the start.
