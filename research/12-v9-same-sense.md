# V9 "same sense" check — test, 2026-11-26

**Question** (from [research/11](11-gemma-ab.md)): can a guided yes/no call catch options that pass V1–V8 but change the meaning or break the grammar?

**Test set:** 18 real options the two models produced in research/10–11, each applied to its public-domain sentence.

| Expected verdict | Options |
|---|---|
| yes (same sense) | 10 |
| no | 6 |
| either (not scored) | 2 |

The labels are my judgment.

The judge sees the original and revised sentences and answers with guided JSON, using 6 PD-based few-shot examples. Three are good edits and three are deliberately bad ones (lost content, a broken fragment, a changed word).

Logs: [Qwen](probes/prompt-test/run-v9-qwen.md) · [Gemma](probes/prompt-test/run-v9-gemma.md). Harness mode: `promptprobe <model> v9`.

## Results

| Judge | Prompt | Right | Bad options let through | Good options dropped | Time |
|---|---|---|---|---|---|
| Qwen3.5-4B | plain yes/no | 11/16 | **4 of 6** | 1 | 1.7 s |
| Gemma 4 E4B | plain yes/no | 11/16 | **5 of 6** | 0 | 2.0 s |
| **Qwen3.5-4B** | **difference first, then verdict** | **14/16** | **1 of 6** | 1 | 2.1 s |
| Gemma 4 E4B | difference first, then verdict | 10/16 | 6 of 6 | 0 | 1.4 s |

**What changed:** the schema gained a `difference` field (≤100 characters) *before* `verdict`. It asks what the original says that the revised doesn't, or what is broken. Having to name the difference first is what made Qwen catch the following:
- "in consequence of which" → "and": "the causal link is lost"
- "There is no reason that" → "No reason that": "missing subject 'There'"
- "It" → "The party": "added subject"
- "The bare statement of the alternative shows" → "The alternative statement shows"

## Verdict
- **V9 = Qwen3.5-4B, difference-first prompt.** It lets through 1 bad option in 6 and drops 1 good option in 10, for about 2 s per option.
  - A sentence with 2–3 options costs about 4–6 s extra.
  - So V9 runs **after** the margin mark appears: options fill in as they pass, and the mark never waits.
- **Gemma is not used as the judge.** It said "yes" to nearly everything under both prompts, so the cross-model judging idea from research/11 is dropped.

## Remaining misses, and the deterministic backstop
- **"ascertain" → "know" let through.** The judge's own difference text trailed off into "…wait –" mid-thought: it noticed something and then said yes anyway.
  - Backstop: **H10 options come only from a curated plain-word table** (ascertain → *find out*, *learn*; commence → *begin*, *start*; …), never from the model. Single-word swaps are exactly where a table beats a judge.
- **"the belief of one God" → "belief in one God" dropped.** The judge treated the preposition change as a meaning change. That's conservative and acceptable, since the rule is "drop when unsure".

## Caveats
- The test set is small (16 scored), and **I revised the prompt once on this same set**. The change was generic (name the difference first), not tuned to particular cases, but the 14/16 needs re-checking on fresh options from your gold set.
- The judge is the same model that wrote most of the options it judges. A model checking its own work is the weak spot noted in research/11. The difference-first prompt narrows the gap but doesn't remove it.
- V9 can't see style damage (rhythm, voice). That stays your call: options are always choices, never automatic.
