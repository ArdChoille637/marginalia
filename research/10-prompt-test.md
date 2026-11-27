# Prompt design test on Qwen3.5-4B — 2026-11-26

This test ran [docs/PROMPTS.md](../docs/PROMPTS.md) v0.2 on this Mac, using the four calls exactly as written. All four used guided JSON through MLXGuidedGeneration, with thinking off and greedy decoding. The model was `mlx-community/Qwen3.5-4B-4bit`, built with Command Line Tools only (the same recipe as research/06–08).

- Harness: [probes/prompt-test/](probes/prompt-test/)
- Full log: [run-final.md](probes/prompt-test/run-qwen3.5-4b.md)

**Test set:** 33 **held-out** cases, all verbatim CC0 Standard Ebooks text. None of them appears in any prompt example.

| Call | Cases |
|---|---|
| Call 1 | 14 |
| Call 2 | 8 |
| Call 3 | 5 windows |
| Call 4 | 6 |

The "acceptable" labels are **my judgment, not a gold standard**. Several cases accept more than one decision, because a good editor could go either way.

## Results

| Call | Result | Speed |
|---|---|---|
| Format | **100% valid JSON, all calls, all runs** | grammar compile 1.3–1.7 s, once per schema |
| 1 `options` | decision acceptable **13/14**; options passing V2–V5 **7/9**; decision/options consistent 14/14; note-hygiene fails 0 | **1.9 s** mean |
| 2 `flag` | **8/8** acceptable (all "empty") | 2.7 s |
| 3 `attributes`, raw | 5 correct, 2 wrong, 0 missed (after fix A below) | 4.8 s per ~60-word window |
| 4 `entail` | 5/6 acceptable; **1 false "yes"** | 1.0 s |
| **Full overnight pipeline** (3 → C1 → name-in-sentence → 4) | **kept 5, all correct; wrong facts kept 0; correct facts lost 0** | — |

**Peak GPU memory:** 3.82 GB. That's comfortable on 16 GB.

## What went right
- **Hedge stacks (H9):** clean, minimal fixes that pass every check: "might possibly be supposed" → "might be supposed" / "could be supposed".
- **`keep` works.** Mill's "There is no reason that…", Douglass's "It is necessary to darken…", and Paine's "the belief of one God" were all kept, as they should be.
- **Notes never addressed the writer.** There was no "you", no praise, and no advice.
- **No made-up quotes.** Every Call 3 quote was verbatim (C1 0 fails).
- **The support check caught the model's guesses:** Krook's cat as `carried=book`, and Gatsby shading his eyes as `eyewear=eyepatch`.

## What went wrong, and the fixes
1. **"none" values invite assertions of absence.** The first run produced `carried=none` ("with his cat upon his shoulder") and `eyewear=none`.
   - **Fix A (adopted):** the model can never extract `none`. Absence is almost never stated. "none" stays as a value **you** can set.
   - After the fix, the model picked wrong concrete values instead ("book", "eyepatch"), and entail rejected both. **Entail is load-bearing; never skip it.**
2. **Name check at the wrong level.** Checking that the *quote* contains the name dropped 4 correct facts: the model quotes "in his spectacles", and the name is earlier in the same sentence.
   - **Fix B (adopted):** the **sentence containing the quote** must name the character. This matches ARCHITECTURE's rule.
   - Fix B also removes the pronoun-only case: "She was an old lady in a large cap" was dropped on the second run. On the first run, entail had wrongly said *yes* to it.
3. **Call 3 ignores its own "named only" instruction.** In the first run it extracted from a sentence that names nobody. So the deterministic name check, not the prompt, is what enforces the rule.
4. **Call 1 leans toward `keep`.** Everything outside H8/H9 came back `keep`, including Dickens's "sought to **ascertain** whether I knew", where a plain-word option ("find out", "learn") was the expected answer. Two possible causes:
   - The H10 examples are 2 keep to 1 revise.
   - The keep notes ("fits the formal tone") are an easy way out.
   
   **Not tuned to this test set**, which would be overfitting. Re-check on your gold set, and try 1:1 example balance per category.
5. **Notes get copied from the examples.** All three H9 answers reused the example note word for word ("Two hedges on one verb; one carries the doubt."). It's harmless here, but notes will look canned.
   - Options: let the app write the note from a template per category, or keep the model's note but drop it when it matches the example exactly.
6. **H8 options broke V5.** For "so very distressing", the model offered "quite" and "rather", which are themselves intensifiers or hedges. V5 rejected both correctly. The H8 allow-list should be *deletions only*.
7. **Call 2 never flagged anything.** All 8 cases accepted "empty", so this test shows only that it doesn't over-flag. **Its ability to find H13–H16 is untested.** That needs must-flag cases, which public-domain prose rarely has by accident. Your gold set is the source.

## What this does and doesn't show
- ✅ The pipeline shape works on this Mac at interactive speed. Format is guaranteed, and the checks downstream catch the model's guesses.
- ✅ Over-editing is low: no rewrites, no new facts, no invented quotes.
- ⚠️ The sample is tiny (33 cases, my labels). The numbers are **evidence the design works, not accuracy figures**.
- ❌ Not yet measured:
  - recall on real problems (needs the gold set);
  - Gemma 4 E4B A/B;
  - V7 voting;
  - long windows (~2,000 tokens) for Call 3;
  - your own prose.
