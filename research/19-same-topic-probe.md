# Same-topic view probe — 2026-11-29

**Question** (option (b) from [research/18](18-contradiction-probe.md)): when you select a claim, can the app show your other sentences **on the same topic**, with no verdict, so you judge whether they conflict? No model verdict means no false contradictions. It still needs retrieval that actually finds same-topic sentences.

**Your go-ahead:** "Same-topic view (b)."

**Verdict: FAIL with Apple's built-in embeddings.** No method and no cutoff met the bar.

## The bar (set before running)
- Of the sentences the view shows, **at least 70% on the same topic** and **at most 10% unrelated**.
- It shows something for **at least half** of your claims.
- On the 34 test pairs (all same-topic), the partner is in the **top 3 at least 90%** of the time.

## Method
- The same Paine pool as research/18: 1,500 claim-like sentences from *Essays*, *The American Crisis* and *The Age of Reason*.
- 30 seed sentences. For each, every method's nearest sentence from another paragraph.
- Five methods:
  - **M1:** `NLContextualEmbedding`, raw, the research/18 baseline;
  - **M2:** the same, **centered** (the pool's mean vector subtracted, which fixes the 0.9+ baseline);
  - **M3:** M2 **plus a shared-noun gate** (at least one content noun lemma in common, via `NLTagger`, generic nouns excluded);
  - **M4:** `NLEmbedding` sentence, centered, plus the shared-noun gate;
  - **M5:** plain TF-IDF over noun, verb and adjective lemmas, with no embeddings.
- **Blind labels:** the 113 distinct pairs were shuffled into [topic-blind.tsv](probes/contradiction/topic-blind.tsv) with no method or score shown. I labelled each:
  - **S**: same topic ("you also wrote about this here");
  - **L**: loosely related, sharing a theme or word but making a different point;
  - **U**: unrelated.

  Then I joined the labels to [topic-key.tsv](probes/contradiction/topic-key.tsv). The labels are in [topic-labels.txt](probes/contradiction/topic-labels.txt).

## Results

**Nearest sentence for every seed:**

| Method | S | L | U |
|---|---|---|---|
| M1 contextual raw | 23% | 33% | 43% |
| M2 contextual centered | 20% | 40% | 40% |
| M3 centered + shared noun | 25% | 39% | 36% |
| **M4 sentence centered + shared noun** | **36%** | 25% | 39% |
| M5 TF-IDF | 23% | 20% | 57% |

**With a cutoff** (show only matches above a score; best case per method at half coverage or more):

| Method | Shown for | S | U |
|---|---|---|---|
| M4 | 50% of seeds | 40% | 26% |
| M3 | 50% | 26% | 26% |
| M1 | 50% | 26% | 20% |

Only a method's 2–3 strongest matches overall reach 50–66% same-topic, which covers 6–10% of seeds. That's nowhere near useful.

**Test pairs (same-topic recall@3, bar 90%):**

| Method | Recall@3 |
|---|---|
| M2 | 53/68 |
| **M3** | **57/68 (84%)** |
| M4 | 56/68 |
| M5 | 50/68 |

All below the bar.

## What it means
- **Centering fixes the scale but not the ranking.** Scores spread out (0.36–0.69 against 0.94–0.97), but the order barely improves.
- **Typical misses:** two sentences share a word in different senses (the policy of a title against "the worst of all policies"; "field of battle" against "field of politics"), or have the same rhythm with no shared subject.
- **A caveat in the method's favour:** a random 1,500-sentence sample may hold no real same-topic partner for some seeds. Then "nothing above the cutoff" is the right answer, but the scores don't separate those seeds either.
- **Paine is 18th-century prose,** and Apple's embedders may do better on modern writing. I can't test on yours: the gold set isn't in, and your prose stays private.

## Options (your call)
- **(b2) Try a model built for sentence similarity.** mlx-swift-lm (already in the app) includes `MLXEmbedders`, which supports dedicated embedding models. Two candidates, both needing a **one-time download** to ExtSSD, offline after that:
  - `BAAI/bge-small-en-v1.5` (about 130 MB), small and well tested;
  - `mlx-community/Qwen3-Embedding-0.6B-4bit-DWQ` (about 350 MB), stronger and newer.

  Same probe, same bar, same blind labelling.
- **(a) Stop at slice 3.** Essay mode is complete without slice 4.

---

## Round 2: bge-small (2026-11-29)

**Your go-ahead:** "Yes, download bge-small."

**Download:** `BAAI/bge-small-en-v1.5` via `MLXEmbedders`, 128 MB into the ExtSSD model cache. The files are weights, tokenizer and configs, including the model's own pooling config. It loads in 2.4 s and embeds 1,500 sentences in seconds.

**Setup:** same pool, same 30 seeds, two new methods:
- **M6:** bge-small;
- **M7:** bge-small plus the shared-noun gate.

The 113 pairs found before keep their labels ([topic-labels-bge.txt](probes/contradiction/topic-labels-bge.txt)). I labelled the 33 new pairs without scores, but I knew they came from bge, so **this round is only partly blind**.

| Method | S | L | U |
|---|---|---|---|
| M4 (best Apple, round 1) | 36% | 25% | 39% |
| M6 bge-small | 43% | 33% | 23% |
| **M7 bge-small + shared noun** | **54%** | 21% | 25% |

**With a cutoff (M7):**

| Shown for | S | U |
|---|---|---|
| 30% of seeds | 66% | 11% |
| **50% of seeds (bar)** | **66%** | **13%** |
| 60% of seeds | 66% | 16% |

M6 (bge alone) at 50% coverage: 33% same topic, 20% unrelated. The shared-noun gate is what lifts it.

**Test pairs:** M6 and M7 each have recall@3 of 56/68 (82%), the same as Apple's embedders.

**Verdict: still FAIL, but close.**
- At the coverage the bar asks for, M7 gives 66% same topic and 13% unrelated. The bar is 70% and 10%.
- The 66% rests on 15 pairs, so the uncertainty is about ±12 points.
- In practice, about 2 in 3 suggestions would be on topic and 1 in 8 unrelated.

**Options:**
- **(c1) Ship it anyway, labelled as "may be related".** This means accepting a miss against the bar, which is your call, not mine.
- **(c2) Try `mlx-community/Qwen3-Embedding-0.6B-4bit-DWQ`.** It's a stronger, newer embedding model: about 350 MB more download, same probe, same bar.
- **(a) Stop at slice 3.**

---

## Round 3: Qwen3-Embedding 0.6B (2026-11-29)

**Your go-ahead:** "Try Qwen3 (350 MB)."

**Download:** `mlx-community/Qwen3-Embedding-0.6B-4bit-DWQ`, 333 MB into the ExtSSD model cache. It's already supported by `MLXEmbedders` (the same library, no new code dependency) and runs offline. It loads in 6 s.

**Setup:**
- It uses last-token pooling, with the padding mask passed so the right token is picked.
- The tokenizer adds `<|endoftext|>` itself.
- Both sentences get the same instruction ("Find sentences by the same author that discuss the same topic").
- Same pool, same 30 seeds, two new methods:
  - **M8:** Qwen3;
  - **M9:** Qwen3 plus the shared-noun gate.

Earlier labels were carried over by sentence text (116 pairs). I labelled the 27 new pairs without seeing scores or methods, but again knowing they came from Qwen3. Files: [topic-labels-qwen.txt](probes/contradiction/topic-labels-qwen.txt), [topic-scored-qwen.tsv](probes/contradiction/topic-scored-qwen.tsv).

| Method | S | L | U |
|---|---|---|---|
| M7 bge-small + shared noun (round 2) | 54% | 21% | 25% |
| **M8 Qwen3** | **53%** | 37% | **10%** |
| M9 Qwen3 + shared noun | 42% | 43% | 14% |

The noun gate *hurts* Qwen3, so M8 is the one to judge.

**With a cutoff (M8):**

| Shown for | S | U |
|---|---|---|
| 20% of seeds | 83% | 0% |
| 30% of seeds | 77% | 0% |
| 40% of seeds | 66% | 0% |
| **50% of seeds (bar)** | **60%** | **0%** |
| 70% of seeds | 57% | 4% |

**Test pairs (recall@3):**
- **M8: 63/68 (93%). Passes the 90% bar,** the first method to do so.
- M9: 58/68.

**Verdict: passes two of the three tests, misses the third.**

| Test | Bar | M8 at half coverage | Result |
|---|---|---|---|
| Unrelated | ≤ 10% | **0%** | pass |
| Test pairs in top 3 | ≥ 90% | **93%** | pass |
| Same topic | ≥ 70% | **60%** | miss |

- **What changed:** whatever isn't "same topic" is now "loosely related" (same theme, a different point), not unrelated. At half coverage, none of the 15 shown were unrelated.
- **What the reader would see:** about 3 in 5 suggestions are on the same topic. The rest share a theme but make a different point, for example the 1776 campaign against a different 1776 event, or the Book of Job for a different reason.
- **Small samples:** these figures rest on 15 pairs, so the uncertainty is about ±12 points.
- **Trade-off at 40% coverage:** 66% same topic, 0% unrelated.

**Options:**
- **(d1) Build it with Qwen3, no noun gate, cutoff about 0.62, labelled "You also wrote about this (may be loosely related)".** It never shows a verdict. This misses the 70% same-topic bar, and the bar is yours to relax. The cost is 333 MB on disk and a 6 s load the first time the view is opened.
- **(d2) Same, with a stricter cutoff (about 0.67):** about 77% same topic and 0% unrelated. It meets the bar except for coverage (shows something for 30% of claims, not 50%).
- **(a) Stop at slice 3.**
