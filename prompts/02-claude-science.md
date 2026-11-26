# Claude Science prompt: focused follow-up research — v2

**Status:** v2 · revised 2026-11-26 for the Swift-native, no-Python decision (v1 drafted the same day) from the sweep's open-questions list ([research/01-sweep-report.md](../research/01-sweep-report.md), questions 1–40)
**How to use:** paste everything below the line into Claude Science. Save its answer to `research/02-claude-science-report.md`, then tell Claude Code it's there.

## Iteration log
| Version | Date | Change |
|---|---|---|
| v2 | 2026-11-26 | **Swift-native, no Python.** Q1.4 now asks about NaturalLanguage/Core ML instead of spaCy. Q2.1 now asks about edit typing for a Swift aligner instead of ERRANT. Q4.2/4.4 now ask about Swift-runnable entailment and character attribution instead of MiniCheck/BookNLP. Q6.2 expanded into a FoundationModels section (§7). New §7 adds MLX-Swift-without-Xcode questions. |
| v1 | 2026-11-26 | First draft. Covers only questions answerable from literature and primary sources. Local hands-on experiments (the MLX metallib workaround, latency measurements, validator threshold tuning, BookNLP on arm64, TextKit benchmarks) are deliberately **left out**; Claude Code runs them on the Mac during the build phase. |

## Routing: what went where
| Sweep Q# | Where it goes |
|---|---|
| 3 (partly), 7, 10–16, 17–20, 22–23, 25–28, 32, 34–35 | **This prompt** |
| 1, 2, 4, 5, 6, 8, 9, 21, 24, 29, 30, 33, 36–40 | Hands-on tests on the Mac by Claude Code during the build |
| 31 | Michael — locate the debate-analysis project |

---

You are helping with the design of a **native macOS writing app**, working title *Marginalia*. It runs entirely on-device on an M1 Pro with 16 GB of memory (macOS 27.3), in **Swift only, with no Python anywhere**. The v0 engine is Apple's on-device **FoundationModels** framework, and MLX Swift (Qwen3.5-4B) is a later upgrade. Only Command Line Tools are installed; there is no Xcode. The app is a beta reader and line editor bound by one hard rule: **the model never composes**. It may only flag a span of the author's text and offer 2–3 self-contained replacement options for that span, each paired with a real public-domain passage that shows the same pattern handled well. The app has a fiction mode (a pixel-sprite storyboard; overnight story notes and character sheets that are strictly extractive and cited) and an essay mode (argument inventory and argument map; the app never judges or writes arguments). It is deliberately **not a coach**: no praise, scores, streaks, or lectures. The primary user is an autistic writer who edits constantly in their head.

A broad sweep has already been done. I need **narrow, primary-source answers** to the questions below. For each one, give: the answer, the sources (with links and dates), your confidence, and what is still unknown. When evidence is thin, say so plainly rather than extrapolating. Use only unclassified, publicly available sources. Today is 2026-11-26.

### 1. Writing-clarity science (sets which flags the app shows by default)
1.1 Is there any **controlled study** (keystroke logging, eye-tracking, or experiment) comparing **live** style/grammar underlining with **deferred** review, for adult writers in their first language? What outcomes were measured: composition fluency, pauses, revision count, text quality?
1.2 Is there empirical work on **autistic or ADHD adult writers**: tolerance of live feedback, perfectionism in revision, or compulsive self-editing as a measured construct? Search PsycINFO-indexed literature for revision × ADHD/autism × perfectionism. Give specific citations, or report that none exist.
1.3 From primary sources (Williams & Bizup, *Style: Lessons in Clarity and Grace*; Pinker, *The Sense of Style*; the US Federal Plain Language Guidelines), list each clarity principle with the rationale the author gives and any empirical citations they offer. **Which principles have experimental support** beyond dependency-locality theory (Gibson) and processing fluency (Oppenheimer 2006)? Pay particular attention to hedging (including Oba & Berger), nominalization, and the agentless passive.
1.4 Exactly what does **Apple's NaturalLanguage framework** (macOS 26/27) provide: tag schemes, lemma quality, NER types, any dependency or constituency parsing, `NLContextualEmbedding` dimensions and languages? If there is no dependency parse, is there a **pre-converted Core ML dependency parser** (a Hugging Face `.mlpackage`/`.mlmodel`) that needs no Python to obtain? How accurate are POS-tag heuristics compared with a real parse for detecting subject–verb distance and agentless passives? Cite figures.

### 2. Keeping suggestions to minimal edits (the no-composition validator)
2.1 We will align original and replacement with our own Swift token aligner (Levenshtein + lemmas) instead of ERRANT. Is there a published **edit-typing scheme for style edits** (concision, hedge removal, de-nominalization, reordering) that we should implement? What does ERRANT do with these edits (mostly `R:OTHER`?)? Are there published algorithms for detecting *moves* or reorders in token alignment?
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
4.2 We will check "does this quote support this attribute?" with a guided yes/no/unclear call to a **small on-device LLM** (FoundationModels ~3B), not MiniCheck. How reliable is LLM-as-entailment-judge at 3–4B, and especially on **literary text** (figurative language, irony, unreliable narrators, characters' false beliefs)? Is there a small NLI model available as **Core ML** or runnable in **MLX Swift** without any Python conversion step?
4.3 What **hallucination or misattribution rates** do 4–9B models show when extracting character appearance and setting attributes from fiction using quote-first ("cite-then-claim") output? Is there any dataset to evaluate against (e.g. CROSS character profiles)?
4.4 Without BookNLP, characters come from NaturalLanguage `personalName` NER plus alias rules. A trait is cited only from a quote that **names** the character, or from a single-character scene. What recall does this conservative approach lose on typical novels: what share of physical description is attached to a name vs. only to a pronoun? How accurate is Apple's NER on fiction names (invented names, single first names, titles like "the miller")? Is there any Swift-runnable coreference model?
4.5 **LPC sprite licensing:** confirm the licence on the original Liberated Pixel Cup entries (CC-BY-SA 3.0 + GPL 3.0 dual?). How large is the **CC0 + OGA-BY** subset of the Universal LPC generator, broken down by slot (body, hair, torso, legs, headwear)? Which Kenney packs provide layered character parts?

### 5. Essay mode (argument analysis)
5.1 What licence covers **PERSUADE 2.0 / Feedback Prize** data? Is it non-commercial? What licences cover the **Stab & Gurevych Argument Annotated Essays** corpus and other argument-component datasets usable in a commercial app?
5.2 For surface-level fallacy hints (either/or phrasing, universal quantifiers next to anecdote, personal-attack wording), what **false-positive rates** appear on valid arguments that share a fallacy's structure (Touché 2026 hard negatives, "Scheme Foils", arXiv 2609.18644)?
5.3 Is there **user research** on which argument-map form (indented tree, node-link graph, other) best helps writers *revise*? Does a "no counterargument found" nudge improve essays or make them formulaic?

### 6. Prior art and platform
6.1 What does **Apple Intelligence Writing Tools → Proofread** do on macOS 27: on-device or not, span-level or whole-text output? Which API lets an `NSTextView`-based app **disable or restrict Writing Tools** (e.g. `writingToolsBehavior`)?
6.2 Is there research showing that **writer-chosen, span-limited suggestions homogenize style less** than whole-sentence rewrites?
6.3 Verify from the Hugging Face model cards: the licence and mlx-community 4-bit/8-bit repo names for Qwen3.5-4B/9B, Gemma 3 4B / 3n, Llama 3.2 3B, Phi-4-mini, a 3B-class Granite, and SmolLM3-3B. Are there any 2025–2026 results for these on **text-editing benchmarks** (CoEdIT, EditEval, BEA-2019, JFLEG)?

### 7. Swift-only runtime
7.1 **FoundationModels on this hardware:** is it supported on M1 Pro under macOS 27 (Apple Intelligence requirements)? What is the on-device context length in macOS 27? What are the published or measured time-to-first-token and tokens/s? Can an app force on-device only (never Private Cloud Compute)? How reliable is `@Generable` guided generation for nested structs with arrays and enums? Is there rate limiting or throttling for long background (overnight) use, and can it run from a headless LaunchAgent process?
7.2 **FoundationModels adapters:** does training a custom adapter require Apple's Python toolkit? Is there any Swift-only route?
7.3 **MLX Swift without Xcode:** does the official `mlx` / `mlx-metal` release package ship a prebuilt `mlx.metallib` that mlx-swift (mlx-swift-lm 3.x) can load at a matching version? Has anyone documented using it with plain `swift build`? Can the separate **Metal Toolchain** be installed without full Xcode on macOS 27? Is Xcode downloadable as a free `.xip` from developer.apple.com for an Apple ID with an App Store billing problem?
7.4 **LoRA in Swift:** what is the current state of LoRA fine-tuning in mlx-swift (the mlx-swift-examples LoRA tool) for a 4B model on 16 GB?

**Output format:** use numbered sections matching the above. End with (a) a table of every answer with its confidence, and (b) any finding that should **change** a design decision, marked ⚠️.
