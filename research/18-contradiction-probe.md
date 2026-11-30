# Contradiction finder probe — 2026-11-29

**Question** (BUILD-PLAN slice 4; ARCHITECTURE essay flow step 5): can the app find places where your own documents contradict a claim? The design was: embed every claim with `NLContextualEmbedding`, take the nearest claims, then ask the model "contradicts? direct / partial / contextual / no". It only ships if the probe passes.

**Your go-ahead:** "Yes, start the probe."

**Verdict: FAIL. The contradiction finder does not ship as designed.** On unseen prose it showed **42 contradictions, and all 42 were false**. Both halves contribute: nearest-neighbour search on real prose returns unrelated sentences, and the judge calls many of them contradictions.

Harness: [probes/contradiction/](probes/contradiction). Swift only, Gemma 4 E4B (the only reader model on disk), offline. Nothing was downloaded. Apple's embedding models were already installed.

## The test set (made up, so it flatters)
[gold.tsv](probes/contradiction/gold.tsv) has **34 pairs I wrote**: 8 direct, 6 partial, 6 contextual and 14 not contradictions. The 14 include traps:
- "critics say X" next to "not X";
- same-topic sentences that agree;
- a sentence that supports the other.

None of it is your writing. Because I wrote it, it's easier than real text. That's why Part C exists.

## Part A: does the partner sentence come up as a near neighbour?
The pool is the 68 test sentences plus 300 decoys from Mill, *On Liberty*. For each contradiction (both directions), I checked where the partner ranks.

| Embedder | top 3 | top 5 | top 10 | top 20 |
|---|---|---|---|---|
| `NLEmbedding` sentence | 19/40 | 27/40 | 31/40 | 33/40 |
| `NLContextualEmbedding`, mean of token vectors | **32/40** | 33/40 | 33/40 | 35/40 |

Contextual found every direct and partial pair in the top 3. Its misses were only the subtle contextual pairs. **It looked like a pass, but Part C shows why it isn't one:** the test pairs share obvious words, and real prose doesn't.

## Part B: the judge on the test set
Grammar-constrained Gemma, no example sentences in the prompt.

| Version | Caught (of 20) | False alarms (of 14) | Grade right |
|---|---|---|---|
| v1 raw verdict | 18 | 2 (bridge unsafe vs council closes it; coal deaths supporting nuclear safety) | 9 |
| v1 + rule (same subject, own claims, can't both be true) | 12 | 1 | 8 |
| v2 raw (relation field + conflicting words) | 18 | 1 | 0 |
| **v2 + rule** (exact words from B, any piece) | **13** | **0** | 6 |

- **Grading doesn't work.** v1 calls almost everything "direct", and v2 calls almost everything "opposite". The model can't tell direct from partial from contextual.
- v1's "same subject" field said "no" for counterexamples ("every department" against "the parks department"), so requiring it hurt recall.

## Part C: unseen sweep, Paine (the check that counts)
Paine's *Essays*, *The American Crisis* and *The Age of Reason* are one author across several documents, which is how the finder would read your folder.

- 1,500 claim-like sentences (8–40 words, no questions, not quotations).
- 150 seeds, each paired with its top-3 neighbours from other paragraphs: **447 pairs**.
- v2 judge, 20 minutes.

| | Count |
|---|---|
| Model said "contradiction" | 68 |
| **Shown after the rule** | **42, all graded "direct"** |
| My labels | **0 plausible, 0 borderline, 42 false** |
| Invalid answers (JSON cut off at the token cap) | 29 |

All the labels are in [sweep-paine-v2.md](probes/contradiction/sweep-paine-v2.md). Typical false flags:
- the cost of one war against the cost of an earlier war;
- the dates two different works were written;
- "Cultivation is one of the greatest natural improvements" against a sentence about wartime grief.

### Why it fails
1. **Retrieval:** every neighbour pair scored cosine 0.92–0.97, related or not. Mean-pooled contextual vectors share a large common direction, so "nearest" carries little meaning on real prose. The judge is mostly being handed unrelated pairs.
2. **The judge:** given two unrelated sentences, it often finds a "contradiction" anyway, so 68 of 447 pairs were raw positives. The exact-words check helped on the test set but not here: the model quotes long runs of both sentences, and any short piece of B passes (one passed on the single word "principle").
3. **Crash found and fixed:** a JSON answer cut off at the token cap stopped the first run. Failed pairs now count as invalid and the run continues.

## What could work instead (your call)
- **(a) Stop here.** Slice 4 stays off. The app is complete for essays at slices 1–3.
- **(b) "You also wrote about this."** Show your other sentences on the same topic, with no verdict, so you judge whether they conflict. There's no model verdict, so no false contradictions. It still needs better retrieval:
  - subtract the pool's mean vector (fixes the 0.9+ baseline);
  - require shared content words (nouns found by `NLTagger`);
  - test with a small probe of on-topic rate on Paine.
- **(c) Another round at real contradictions:** (b)'s retrieval fix plus a stricter judge (a single exact span of B, a second-pass check like the essay judge), then a new Paine sweep. The dilemma probes (research/16–17) suggest Gemma E4B's judging on unseen text is the hard limit, so this may also fail.

My recommendation is **(b)**. It keeps what you'd want from the finder (seeing where you wrote about the same thing), and it needs no model judgment.
