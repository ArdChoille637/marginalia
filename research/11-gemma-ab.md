# A/B: Gemma 4 E4B vs Qwen3.5-4B on the prompt test — 2026-11-26

This reruns the same harness, prompts (PROMPTS.md v0.3) and 33 held-out public-domain cases as [research/10](10-prompt-test.md), this time on `mlx-community/gemma-4-e4b-it-4bit`.
- The model (5.15 GB) is stored on ExtSSD: `HF_HUB_CACHE=/Volumes/ExtSSD/Models/huggingface/hub`.
- It loads with mlx-swift-lm 3.33.0's `gemma4` model type. No code changes were needed.
- Logs: [Qwen](probes/prompt-test/run-qwen3.5-4b.md) · [Gemma](probes/prompt-test/run-gemma-4-e4b.md)

| | **Qwen3.5-4B** | **Gemma 4 E4B** |
|---|---|---|
| Valid JSON | 100% | 100% |
| Call 1 decisions acceptable | **13/14** | 9/14 |
| Call 1 tendency | leans **keep** (kept 10 of 14) | leans **revise** (revised 14 of 14) |
| Call 1 options passing V2–V5 | 7/9 | 20/24 |
| Empty notes | 0 | 2 |
| Call 2 acceptable (no over-flagging) | **8/8** | 6/8 |
| Call 3 raw: correct / wrong / missed | 5 / 2 / 0 | 1 / 0 / 4 |
| **Overnight pipeline: correct facts kept** | **5 of 5** | 1 of 5 |
| Call 4 entail | 5/6 (same false yes) | 5/6 (same false yes) |
| Speed, edit call | 1.9 s | 2.2 s |
| Peak memory | **3.8 GB** | 5.1 GB |

## Verdict
**Qwen3.5-4B stays the default.** Gemma revises everything, flags clean sentences, and finds a fifth of the character facts, while using 1.3 GB more memory. Both share the same false "yes" on the support check (a pronoun-only "old lady"); the sentence-level name check handles that case for both.

Gemma is better in one place: when a fix is wanted, it gives one, and its fixes pass the size and new-word checks.
- It fixed "sought to **ascertain**" and "so very distressing" → "so distressing" / "very distressing", both of which Qwen missed or got wrong.
- So Gemma's revise answers make a useful **second opinion** for cases Qwen keeps. That's a possible later "ask another reader" button, not a v0 feature.

## New problem the A/B exposed: the checks can't see meaning
Gemma's fixes passed V2–V5 even when they were wrong:
- "ascertain" → "know" / "understand" — **changes the meaning** ("sought to find out" ≠ "sought to know").
- "There is no reason that" → "No reason that" — **ungrammatical**.
- "The bare statement of the alternative shows" → "The alternative statement shows" — **changes the meaning**.
- "in consequence of which" → "and" / "so" — drops the causal link.

V2–V5 check size and new words, not sense. Qwen hid this problem by rarely revising. **Proposed V9 "same sense" check:**
- a guided yes/no call: "Does the sentence with the replacement say the same thing, grammatically?";
- an extra ~1 s per surviving option;
- options that fail are dropped and logged.

The second model could act as the V9 judge (Gemma judging Qwen's fixes, or the reverse). A model checking its own fix is weaker. This needs testing.

## Smaller fixes
- **Note `minLength: 3`** in the schema. Gemma returned empty notes twice.
- **Call 2 over-flagged for Gemma:**
  - "It was the pleasantest family party" (clear antecedent);
  - Paine's repeated "this is the trash… this is the collection…", deliberate anaphora.
  
  For Gemma, Call 2 would need more look-alike examples. For Qwen there's no change.
- **Call 3 recall for Gemma:** it returned one whole-sentence quote and then stopped. Raising recall would mean more examples with multiple facts. Not pursued, since Qwen is the default.

## Status
- ✅ The A/B is done on the same harness.
- ⏳ V9 is designed here but not built.
- ⏳ Accuracy on real problems is still not measured. That needs your gold set, for both models.
