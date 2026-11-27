# Call 6 `analyze` (essay Lead Analyst) test — 2026-11-26

This tests [PROMPTS.md](../docs/PROMPTS.md) Call 6: your debate project's Lead Analyst, adapted to essays, with your seven rules and three tiers verbatim. Every fallacy goes through:
1. the tier threshold (enforced in Swift);
2. C1, exact evidence words;
3. a second-pass judge, using the difference-first pattern from V9 (states "what the words do", then yes/no/unclear).

Harness mode: `promptprobe <model> c6`. Logs:
- [Qwen v1](probes/prompt-test/run-c6-qwen-v1.md)
- [Qwen v2](probes/prompt-test/run-c6-qwen-v2.md)
- [Gemma v2](probes/prompt-test/run-c6-gemma-v2.md)

**Examples** (3, all from PD, all verbatim):
- a real false dilemma: Paine, "men must be either rogues or fools that will not see it";
- strong style, not a fallacy: "These are the times that try men's souls…";
- a true either/or, not a fallacy: Federalist 10, "two methods of curing the mischiefs of faction".

**Held-out tests:** 7 paragraphs from *The American Crisis*, *The Age of Reason*, the Federalist Papers and *On Liberty*.

| Kind | Count | Passages |
|---|---|---|
| **Must flag** | 2 | "Every Tory is a coward; for … fear is the foundation of Toryism" (ad hominem / hasty generalization / circular); "must be a Whig or a Tory in a lump" (false dilemma) |
| **Must not flag** | 4 | a deterrence argument that looks like a slippery slope; Paine's "trash … rubbish" polemic; a Federalist causal claim; Mill |
| Either way | 1 | "either the amazing ignorance or the wilful dishonesty" |

The labels are my judgment.

## Results

| | Real fallacies caught | Clean passages left clean | Claims quoted verbatim | Time per paragraph |
|---|---|---|---|---|
| Qwen3.5-4B, v1 prompt | **0/2** | 4/4 | 12/13 | 4.8 s |
| Qwen3.5-4B, v2 prompt | **0/2** | 4/4 | 6/7 | 4.6 s |
| **Gemma 4 E4B, v2 prompt** | **1/2** | **4/4** | 7/8 | **4.1 s** |

### v1 → v2 changes
Both are generic, and both move toward your original prompt.
- I **removed a line I had added** ("Most paragraphs contain no fallacy. An empty fallacies list is a good answer."). It isn't in your Lead Analyst.
- I **put `fallacies` before `claims`** in the output, so the model weighs fallacies before it settles into describing claims.

Qwen still flagged nothing that cleared a threshold. Its only candidate was an ad hominem at 0.78, just under Tier 1's 0.8.

### Gemma in detail
- **Tories:** `ad-hominem` (circumstantial) at 0.91. The judge said "attacks the character of Tories instead of their views" → yes, **shown**. ✅
- **Age of Reason polemic:** `loaded-question` at 0.91. The judge said "attacks the Bible's authority using strong negative terms" → **no, dropped**. ✅ The second pass did its job: your rule 3 ("strong style is not a fallacy") held because of the judge, not the first call.
- **Whig or Tory in a lump:** missed. ❌ No candidate.

## What this means
- **The two models swap roles.** Qwen is the better line editor (research/10–12), but it's too cautious to name fallacies. Gemma over-edits, but it finds fallacies, and the judge catches its false ones.
  - **Proposal:** the engine picks a model per call. `analyze` uses Gemma 4 E4B; everything else uses Qwen.
  - Both loaded at once is about 9 GB, tight on 16 GB. Essay analysis runs on request or overnight, though, so the app can load Gemma only for that pass, at a cost of about 5 s to load from ExtSSD.
- **The judge is load-bearing here too**, as entail was for character notes. Keep it mandatory.
- **Scores look canned.** Across 21 paragraph runs, `logic_score` only ever came out as 45, 55, 75 or 85, mostly 55 and 75. Claim strength stayed in 4–8.
  - These are logged and hidden anyway (SPEC §3.5).
  - The Phase 2 recap shouldn't lean on them until they're shown to separate good arguments from bad. A larger labelled set would test that.
- **C1 caught one invented quote:** Qwen added a leading "..." to a claim. The exact-words check is why that can't reach you.

## Caveats
- **Very small test:** 2 must-flag cases. "Gemma caught 1 of 2" is not an accuracy figure.
- I revised the prompt once (v1 → v2) and scored both versions on the same 7 cases. The changes were generic and match your original prompt, but they still need fresh cases.
- Each judge in this run was the same model as its generator. Gemma judging itself was weak in research/12, and Qwen was the better V9 judge. **Still to test:** Gemma generates, Qwen judges.
- Still to do:
  - more must-flag passages (PD logic-textbook examples, or your own essays from the gold set);
  - Tier 2 and Tier 3 fallacies, which got no test cases;
  - the contradiction finder, not tested at all.
