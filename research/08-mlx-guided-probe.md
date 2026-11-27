# Guided (schema-constrained) output with Qwen3.5-4B, MLX Swift: probe, 2026-11-26

**Stack:** same as research/07, plus `MLXGuidedGeneration` (vendored XGrammar compiled by SwiftPM; it builds fine with Command Line Tools). Standalone API: `TokenizerVocabExtractor` → `GrammarTokenizer` → `GrammarConstraint(jsonSchema:)` → `GuidedGenerationLoop.run`.

**Schema:** `{edits: [≤2 × {category: enum[stacked_hedges, buried_verb, repetition], original: string ≤160, options: [1–3 × string ≤160]}]}`, `additionalProperties: false`.

## Findings

| # | Finding | Detail |
|---|---|---|
| 1 | ✅ **Shape is guaranteed.** | 15/15 replies were valid JSON matching the schema, across three runs |
| 2 | ⚠️ **Gotcha: the constraint is single-use.** | Reusing one `GrammarConstraint` across calls gave **0 tokens / empty output** after the first call. Fix: `try constraint.freshMatcher()` per call, which reuses the compiled grammar. |
| 3 | Grammar compile cost | 1.3–2.1 s once per schema per launch. Pre-warm it in the background at app start, and never compile on the main actor (README warning). |
| 4 | Speed | 1.0–3.2 s per sentence; an empty answer (`{"edits":[]}`, 5 tokens) takes about 1.0 s. Peak memory footprint about 4.4 GB. |
| 5 | ❌ **Without examples, constraining made quality worse** than the unguided run (research/07) | Every flag was labelled `stacked_hedges`; some options were no-ops ("She" → "She", "he thought" → "he thought"); clean sentences were "fixed" with meaning changes ("either of them" → "neither"). |
| 6 | ✅ **Few-shot examples fixed most of it** | 4 example turns, **2 of them with an empty edit list**. Results: clean sentences returned `{"edits":[]}` (2/2 ✅); good hedge trims ("…and then, perhaps he had"; "somewhat possibly" → "somewhat" / "possibly"). |
| 7 | ⚠️ Remaining problems | It **missed** the Agnes sentence (false negative). **Category labels are still unreliable** (a relative-clause problem was labelled `stacked_hedges`). One option broke grammar ("that the committee met on Tuesday"). |
| 8 | Prefix cache with guided output | `GuidedGenerationLoop.run` builds a **fresh KV cache every call**. There is no API to pass in a forked prefix cache, so the "prefill the document once, fork per sentence" plan doesn't apply to guided calls in 3.33.0. A per-sentence call is short (system prompt + examples + sentence), so this costs about 1 s, which is acceptable. |

## Design consequence (important)

**Don't let the model choose spans or categories. Let the rules do that.** The deterministic and NaturalLanguage detectors (HABITS H1–H16) find the span and its category. The model is then asked only for **replacement options for that exact span**. This:
- removes the unreliable category labels (finding 7);
- removes false-positive flags on clean sentences, because the model never flags anything;
- shrinks the composition risk, because the model only ever sees one bounded span to rewrite;
- matches the external sweep's recommendation (research/05: deterministic flagger, LLM proposes replacements).

The LLM's *judgment* role stays for the habits marked L in HABITS (tone drift, unclear reference, abstract subject). Those use the guided "flag" schema above with few-shot empties, and their category labels are ignored or remapped by rules.

The validator stays load-bearing either way: it would have caught the no-ops (V2), the new words ("mused", "neither", V5), and the over-long spans (V3).

Source: `research/probes/mlx-guided/`.
