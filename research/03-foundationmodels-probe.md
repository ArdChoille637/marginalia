# FoundationModels probe — 2026-11-26

This was a throwaway test on this Mac: M1 Pro, 16 GB, macOS 27.3, Command Line Tools only. The source is in `research/probes/`. Build it with `swiftc -O <file> -o probe`.

## Results

| Check | Result |
|---|---|
| Model available on M1 Pro | ✅ `availability: available` |
| `@Generable` / `@Guide` macros | ❌ **Not with Command Line Tools.** The `FoundationModelsMacros` compiler plugin ships only with Xcode. |
| Structured output without macros | ✅ `DynamicGenerationSchema` + `GenerationSchema` (built at runtime) works with plain `swiftc`. Shape is guaranteed. |
| Latency (structured, 1 sentence) | 3.35 s first call, **1.28 s** warm (same session) |
| Quoted span exact? | ✅ `"was, I think, perhaps not entirely"` was found verbatim |
| Option quality | ⚠️ Weak. It offered "was", "seems", "appears"; the last two change the meaning. The V5 check (no new content words) would reject them. |
| Safety filter, fiction | ❌ "…since the morning of the funeral…" → **"May contain sensitive content"**, with both default and `.permissiveContentTransformations` guardrails, in structured mode |
| Permissive + plain-text output | ✅ Dark content goes through (a funeral; a violent sentence). ⚠️ Output shape is not guaranteed. Replies came wrapped in a ```json code fence; once `options` was a string, not an array; one option changed meaning ("stopped moving" → "stopped.") and another flagged the whole sentence just to delete "that". |

## What this means

1. **The plumbing works without Xcode or Python.** Apple's on-device model runs on this Mac, and structured output is available through runtime schemas.
2. **For fiction, structured mode is unusable** because its safety filter blocks ordinary dark material (death, violence). The engine therefore needs a **plain-text permissive mode with a lenient JSON parser**. The validator (V1–V8) is now load-bearing, not just a safety net, because the model's output can't be trusted for shape *or* content.
3. **Edit quality from Apple's ~3B model is low.** It makes meaning-changing synonym swaps and targets the wrong spans. That strengthens the case for the **MLX Swift back end (Qwen3.5-4B)** as the real editor, with FoundationModels as a fallback or for quick tasks.
4. The fastest route to the MLX back end is the free Xcode `.xip` from developer.apple.com. It would also enable `@Generable` macros.
