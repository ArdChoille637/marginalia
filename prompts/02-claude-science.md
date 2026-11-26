# Claude Science prompt: focused follow-up research — v1

**Status:** v1 · drafted 2026-11-26 from the sweep's open-questions list ([research/01-sweep-report.md](../research/01-sweep-report.md), questions 1–40)
**How to use:** paste everything below the line into Claude Science. Save its answer to `research/02-claude-science-report.md`, then tell Claude Code it's there.

## Iteration log
| Version | Date | Change |
|---|---|---|
| v1 | 2026-11-26 | First draft. Covers only questions answerable from literature and primary sources. Local hands-on experiments (the MLX metallib workaround, latency measurements, validator threshold tuning, BookNLP on arm64, TextKit benchmarks) are deliberately **left out**; Claude Code runs them on the Mac during the build phase. |

## Routing: what went where
| Sweep Q# | Where it goes |
|---|---|
| 3 (partly), 7, 10–16, 17–20, 22–23, 25–28, 32, 34–35 | **This prompt** |
| 1, 2, 4, 5, 6, 8, 9, 21, 24, 29, 30, 33, 36–40 | Hands-on tests on the Mac by Claude Code during the build |
| 31 | Michael — locate the debate-analysis project |

---

You are helping with the design of a **native macOS writing app**, working title *Marginalia*. It runs entirely on-device on an M1 Pro with 16 GB of memory (macOS 27.3), using a 4B-class open model via MLX. The app is a beta reader and line editor bound by one hard rule: **the model never composes**. It may only flag a span of the author's text and offer 2–3 self-contained replacement options for that span, each paired with a real public-domain passage that shows the same pattern handled well. The app has a fiction mode (a pixel-sprite storyboard; overnight story notes and character sheets that are strictly extractive and cited) and an essay mode (argument inventory and argument map; the app never judges or writes arguments). It is deliberately **not a coach**: no praise, scores, streaks, or lectures. The primary user is an autistic writer who edits constantly in their head.

A broad sweep has already been done. I need **narrow, primary-source answers** to the questions below. For each one, give: the answer, the sources (with links and dates), your confidence, and what is still unknown. When evidence is thin, say so plainly rather than extrapolating. Use only unclassified, publicly available sources. Today is 2026-11-26.

### 1. Writing-clarity science (sets which flags the app shows by default)
1.1 Is there any **controlled study** (keystroke logging, eye-tracking, or experiment) comparing **live** style/grammar underlining with **deferred** review, for adult writers in their first language? What outcomes were measured: composition fluency, pauses, revision count, text quality?
1.2 Is there empirical work on **autistic or ADHD adult writers**: tolerance of live feedback, perfectionism in revision, or compulsive self-editing as a measured construct? Search PsycINFO-indexed literature for revision × ADHD/autism × perfectionism. Give specific citations, or report that none exist.
1.3 From primary sources (Williams & Bizup, *Style: Lessons in Clarity and Grace*; Pinker, *The Sense of Style*; the US Federal Plain Language Guidelines), list each clarity principle with the rationale the author gives and any empirical citations they offer. **Which principles have experimental support** beyond dependency-locality theory (Gibson) and processing fluency (Oppenheimer 2006)? Pay particular attention to hedging (including Oba & Berger), nominalization, and the agentless passive.
1.4 Does **Apple's NaturalLanguage framework** (macOS 26/27) provide dependency parsing? If not, which on-device parser is most accurate on long, messy prose for subject–verb distance and passive (`nsubjpass`) detection: spaCy, Stanza, or a Core ML conversion? Cite published accuracy figures.

### 2. Keeping suggestions to minimal edits (the no-composition validator)
2.1 How does **ERRANT** classify style-level edits (concision, hedge removal, de-nominalization)? Do they mostly fall into `R:OTHER`? Is there a better published edit-typing scheme for **style** edits, as opposed to grammar corrections?
2.2 Karpo & Chernodub (EMNLP Findings 2026) and Goto et al. (BEA 2026) report fewer over-edits from batching and edit-level majority voting. What exact batch sizes, sample counts *k*, and voting thresholds did they use? Is there any evidence for models below 7B?
2.3 Has anyone evaluated **copy-bias / logit-bias toward source tokens** as a way to keep LLM grammar correction minimal (rather than as a speed trick)?
2.4 Are there published **thresholds** (edit-distance ratio, length ratio, semantic-similarity bounds) for separating minimal edits from rewrites? Any false-accept and false-reject figures?

### 3. Public-domain exemplar corpus
3.1 Read the **current Project Gutenberg License and Permissions pages in full**. Does a paid App Store app that bundles texts derived from Project Gutenberg, with all references to it removed, owe anything? Does a plain acknowledgment line count as trademark use?
3.2 For the **EU, UK, Australia, and Canada**, does the filter "published ≤1930 AND author (and translator) died ≤1955" suffice for worldwide distribution? Cover the rule of the shorter term, wartime extensions (e.g. France), and posthumous-publication rights.
3.3 **Standard Ebooks:** current CC0 title count, split into fiction vs. essays/oratory/rhetoric; its spelling-modernization policy; and whether the corpus can be assembled from free single-book downloads.
3.4 Which **embedding models or methods capture stylistic rather than topical similarity** (style-embedding research, authorship-attribution encoders, e.g. Wegmann et al. style embeddings, LUAR, STEL)? Is there a benchmark for retrieving passages that show the same **rhetorical or syntactic pattern**? Which models are small enough (≤150M parameters) to run on-device?

### 4. Fiction pipeline (story notes, character sheets, storyboard)
4.1 **Scene segmentation:** what F1 do the NAACL 2025 models (Zehe, Fischer & Hotho) and LitSeg (2026) achieve on English fiction? Has any prompted 3–9B LLM been measured on this task?
4.2 How accurate is **MiniCheck**, or an equivalent small NLI/fact-checking model, on **literary text**: figurative language, irony, unreliable narrators, characters' false beliefs? Are there any evaluations at all?
4.3 What **hallucination or misattribution rates** do 4–9B models show when extracting character appearance and setting attributes from fiction using quote-first ("cite-then-claim") output? Is there any dataset to evaluate against (e.g. CROSS character profiles)?
4.4 Is **BookNLP**'s pretrained-weight licence the same as its MIT code licence?
4.5 **LPC sprite licensing:** confirm the licence on the original Liberated Pixel Cup entries (CC-BY-SA 3.0 + GPL 3.0 dual?). How large is the **CC0 + OGA-BY** subset of the Universal LPC generator, broken down by slot (body, hair, torso, legs, headwear)? Which Kenney packs provide layered character parts?

### 5. Essay mode (argument analysis)
5.1 What licence covers **PERSUADE 2.0 / Feedback Prize** data? Is it non-commercial? What licences cover the **Stab & Gurevych Argument Annotated Essays** corpus and other argument-component datasets usable in a commercial app?
5.2 For surface-level fallacy hints (either/or phrasing, universal quantifiers next to anecdote, personal-attack wording), what **false-positive rates** appear on valid arguments that share a fallacy's structure (Touché 2026 hard negatives, "Scheme Foils", arXiv 2609.18644)?
5.3 Is there **user research** on which argument-map form (indented tree, node-link graph, other) best helps writers *revise*? Does a "no counterargument found" nudge improve essays or make them formulaic?

### 6. Prior art and platform
6.1 What does **Apple Intelligence Writing Tools → Proofread** do on macOS 27: on-device or not, span-level or whole-text output? Which API lets an `NSTextView`-based app **disable or restrict Writing Tools** (e.g. `writingToolsBehavior`)?
6.2 Is the **Foundation Models** framework available on M1-series Macs under macOS 27? What is its on-device context length, and are there any published latency figures?
6.3 Is there research showing that **writer-chosen, span-limited suggestions homogenize style less** than whole-sentence rewrites?
6.4 Verify from the Hugging Face model cards: the licence and mlx-community 4-bit/8-bit repo names for Qwen3.5-4B/9B, Gemma 3 4B / 3n, Llama 3.2 3B, Phi-4-mini, a 3B-class Granite, and SmolLM3-3B. Are there any 2025–2026 results for these on **text-editing benchmarks** (CoEdIT, EditEval, BEA-2019, JFLEG)?

**Output format:** use numbered sections matching the above. End with (a) a table of every answer with its confidence, and (b) any finding that should **change** a design decision, marked ⚠️.
