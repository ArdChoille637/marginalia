# Call 6 pair test: Gemma finds fallacies, Qwen judges — 2026-11-26

**Question** (from [research/13](13-call6-analyze-test.md)): Qwen was the better judge in the same-sense test (research/12). Does Qwen judging Gemma's fallacy flags beat Gemma judging its own?

**How it ran:** the same way the app would load models on demand.
1. Gemma 4 E4B ran Call 6, applied its own judge, and saved its raw outputs ([c6-gen-gemma.json](probes/prompt-test/c6-gen-gemma.json)).
2. A separate process loaded Qwen3.5-4B, which re-judged those same outputs with the same threshold, the C1 check and the same judge prompt.

Only one model was in memory at a time.

**Test set:** the 7 paragraphs from research/13, plus 4 new held-out public-domain ones, all verbatim. That's **4 that should be flagged, 6 that shouldn't, and 1 either way**. The 4 new ones:
- **Should be flagged:** Burke, "I believe every honest man sympathizes…"; Paine, "…every thinking man's heart must fail him". Both are appeals to who counts as honest or thinking (no true Scotsman / bandwagon).
- **Shouldn't be flagged:**
  - Federalist 38, which only *reports* opponents' "tendency to monarchy … it will end in aristocracy". That looks like a slippery slope but isn't the author's own argument.
  - Federalist, "the ablest men", which looks like an appeal to authority but isn't one.

The labels are my judgment.

Logs: [Gemma, self-judged](probes/prompt-test/run-c6-gemma-v2-11cases.md) · [Gemma generates, Qwen judges](probes/prompt-test/run-c6-gemma-gen-qwen-judge.md)

## Results

| Pipeline | Real fallacies caught | Clean passages left clean |
|---|---|---|
| **Gemma generates + Gemma judges** | **1/4** | **6/6** |
| Gemma generates + Qwen judges | 0/4 | 6/6 |

Gemma made only **two candidates in 11 paragraphs**:
1. **Tories: `ad-hominem` 0.91.**
   - Gemma's judge: "attacks the character of Tories instead of their views" → yes.
   - **Qwen's judge: "defines a group by a negative trait to dismiss them" → no.** Qwen's own description is an ad hominem, but its verdict contradicts it.
2. **Age of Reason polemic: `loaded-question` 0.91.** Both judges said no, which is correct.

## Verdict
- **Keep Gemma judging its own flags for Call 6.** The pair is worse. Qwen's judge, the strong one for line edits, rejected the one real fallacy while correctly describing it. Judging fallacies isn't the same skill as judging whether a meaning stayed the same.
- **Precision is good:** 6 of 6 clean passages, including both new look-alikes, were never shown a false fallacy.
- **Recall is the bottleneck: 1 of 4.**
  - Gemma produced no candidate at all for "Whig or Tory in a lump", "every honest man", or "every thinking man".
  - So neither the thresholds nor the judge are the cause. The generator never considers these.
- Possible fixes, to test next, each as a generic change rather than one tuned to these cases:
  - (a) Add a Tier 2 example (no true Scotsman / bandwagon) from PD text that isn't in the test set.
  - (b) Run a separate per-sentence "candidate screen" that lists *possible* fallacies at low confidence, so the judge decides.
  - (c) Let the screen use rule-based cue phrases ("every honest man", "must be either … or", "all reasonable men") to propose spans, the same "rules pick the span" design as line editing.

## Caveats
- The test is tiny (4 must-flag cases), and the labels are mine. These are evidence of direction, not accuracy.
- Greedy decoding, so Gemma's candidates were identical across runs. This compares the judges on exactly the same input.
