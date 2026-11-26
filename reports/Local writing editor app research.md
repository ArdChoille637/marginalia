# Code-enforced edits make a local editor trustworthy

**Sweep report for brief `prompts/01-sweep-brief.md` (v1, sections A–H, 18 questions). Research date 2026-11-26. Synthesized from eight researcher note files (`research_notes/Local writing editor app research/a_…h_`).**

The app can be built on an M1 Pro with 16 GB, but three findings change the plan. First, the model will over-edit, so the no-composition rule has to be enforced by code. A prompt cannot carry it. General-purpose 8–9B models over-correct even with careful prompts, and only edit-level filtering brings them near dedicated grammar-correction (GEC) systems ([arXiv 2605.13624](https://arxiv.org/html/2605.13624)). Second, the planned pure-Swift MLX build cannot be finished with Command Line Tools alone. The mlx-swift README says SwiftPM "cannot build the Metal shaders" and the final build "has to be done via Xcode" ([mlx-swift](https://github.com/ml-explore/mlx-swift)). This Mac was checked: it has no `metal` compiler and no `xcodebuild`. Third, the most impressive analysis features are the least reliable at this model size. Naming a fallacy is roughly a coin toss even for humans. Prompted small models resolve literary coreference poorly and almost never answer "none of the above". Those features need specialised non-LLM tools (BookNLP) or must be shown as questions, not verdicts. The good news is that the gap in the market is real. No 2026 product combines a native, fully local manuscript editor, LLM-quality flags limited to a span, writer-chosen replacements that never compose, and cited, extractive story notes. Each piece exists somewhere, but in a different product. A Qwen3.5-4B-class model at about 46 tok/s, with roughly 3–7 GB peak memory, fits the hardware comfortably ([kapitsa PR #86](https://github.com/nace-ai/kapitsa/pull/86)).

> **Scope note.** The debate-analysis project source the brief refers to for essay mode **was not found**. Section G therefore assumes the default argument-analysis functions: claim/premise/evidence labelling, coverage checks, evidence typing, fallacy hints and argument maps. Revisit G once that source is located (see open question 31).

---

## Executive summary

### Proposed architecture (one paragraph)

The app is a **SwiftUI shell wrapping an AppKit `NSTextView` on TextKit 2**. Each chapter or scene is its own file, so no single view holds a whole manuscript. Annotations are stored as a custom attribute on the text and drawn as margin marks in a separate overlay view. Writing lives as **plain Markdown files in a vault folder**, which stays Obsidian-compatible. Annotations, the habit profile, derived notes and the job queue live in a **GRDB SQLite sidecar**. **Nightly snapshots** go into a private git repo (libgit2) or a small content-addressed store. Analysis runs as a pipeline:

1. A **deterministic linter layer** runs first and catches the high-precision habits: phrase lists, repeated words, sentence length, and passive voice and subject-to-verb distance from a dependency parse.
2. A **local LLM layer** (default Qwen3.5-4B 4-bit, thinking off) handles flags that need judgement. It returns quote-anchored, schema-constrained span edits.
3. A **code validator** filters those edits. It checks the anchor, size, new entities, numbers or sentences, novel content words, and (optionally) cross-sample voting before the writer sees anything.

Each surviving flag can link to a **public-domain exemplar** retrieved from a bundled SQLite corpus. The corpus is ranked first by precomputed stylistic features, then by BM25, with embeddings used only to break ties.

**Inference runtime for v0:** a localhost **MLX-Python sidecar** that supports JSON-schema decoding and prefix caching, or Apple Foundation Models as a zero-download tier 0. **Later:** mlx-swift-lm in-process, with MLXGuidedGeneration, once Xcode is installed one time for the build.

**Overnight job:** a LaunchAgent run that is checkpointed scene by scene. Its steps:

1. Diff the day's snapshot against the previous one.
2. Run **BookNLP** for characters, coreference and quotes.
3. Use the LLM for narrow per-scene attributes that cite a verbatim quote.
4. Check each claim with an NLI-style entailment checker (natural-language inference; MiniCheck class).
5. Map attributes that pass verification, through a closed vocabulary, onto **CC0/OGA-BY paper-doll sprites**.

**Essay mode** ships inventory and coverage functions. It shows everything else as questions and exports maps to Argdown.

### Decisions the research forces

| # | Decision | Why it is forced |
|---|---|---|
| 1 | **Pick one way around the MLX Metal-shader/Xcode blocker.** Options: (a) a Python mlx sidecar now; the pip wheel ships a prebuilt `mlx.metallib`. (b) Install Xcode once and build with `xcodebuild`; there is still no need to use the IDE. (c) An unverified shortcut: copy a version-matched metallib next to a `swift build` binary. (d) Apple Foundation Models, which needs no Metal build. **Recommendation:** (a) for v0, and keep (b) as the target for a single binary. | SwiftPM cannot compile MLX shaders, and Command Line Tools have no `metal` or `xcodebuild` ([mlx-swift](https://github.com/ml-explore/mlx-swift)). |
| 2 | **"Never compose" is a validator in code, not a prompt.** | Over-correction "persists even with carefully designed prompts and few-shot examples" ([arXiv 2605.13624](https://arxiv.org/html/2605.13624v1)). |
| 3 | **Don't trust stock `mlx_lm.server` for structured output.** Use mlx-openai-server, vllm-mlx, LM Studio, or a logits processor (Outlines/llguidance). | Reports say it ignores `response_format` ([agency-lang PR #1112](https://github.com/egonSchiele/agency-lang/pull/1112)). |
| 4 | **Fallacy naming does not ship as a verdict.** At most it is an off-by-default hint, phrased as a question. | 7B zero-shot type-level F1 is ≈0.07–0.10, and humans score 0.186 ([MAFALDA](https://arxiv.org/html/2311.09761v2)). Detectors flag 58.9% of valid arguments that share a fallacy's scheme ([arXiv 2609.18644](https://arxiv.org/abs/2609.18644)). |
| 5 | **Use BookNLP for characters and coreference, not the LLM.** | Llama-3.1-8B scores 53.3% on literary mention resolution and 0.8% on "none of the above" ([IdentifyMe](https://arxiv.org/html/2411.07466v2)). |
| 6 | **Retrieve PD exemplars by style features first.** Embeddings only break ties. | Generic embeddings capture topic, not form, and no evaluation of style-retrieval embeddings was found (D notes). |
| 7 | **Worldwide corpus filter: published ≤1930 AND author died ≤1955.** Use Standard Ebooks (CC0) as the primary source and strip every Project Gutenberg reference. | US cutoff ([Duke CSPD](https://web.law.duke.edu/cspd/publicdomainday/2026/)), life+70 abroad, PG's reference-removal terms ([PG License](https://www.gutenberg.org/policy/license)). |
| 8 | **No flags while drafting by default.** Feedback is shown at breakpoints or on request, in the margin, never in red. | Mid-task interruptions cost the most, and visible context speeds resumption ([Iqbal & Horvitz 2007](https://www.erichorvitz.com/CHI_2007_Iqbal_Horvitz.pdf)). |
| 9 | **Sprite assets are CC0 (Kenney) plus OGA-BY LPC only.** No CC-BY-SA and no GPL layers. | The ULPC README itself recommends CC0/OGA-BY for DRM'd stores ([ULPC](https://github.com/LiberatedPixelCup/Universal-LPC-Spritesheet-Character-Generator)). |
| 10 | **One file per chapter or scene. Plan for a TextKit 1 fallback. Don't use STTextView code** unless you buy its license. | TextKit 2 stutters at ≈1M characters ([Forums 729491](https://developer.apple.com/forums/thread/729491)). STTextView is GPL-3.0 ([STTextView](https://github.com/krzyzanowskim/STTextView)). |
| 11 | **Don't use `NSFileVersion` for snapshots.** | "Many file actions result in loss of all previous versions" ([NSFileVersion](https://developer.apple.com/documentation/foundation/nsfileversion.md)). |
| 12 | **Opt the editor out of Apple's system Writing Tools, or label what they insert.** | macOS pushes generative prompts even into apps with no AI, such as Scrivener ([L&L](https://www.literatureandlatte.com/blog/scrivener-and-ai-why-do-i-see-ai-prompts-in-my-scrivener-projects-on-mac)). |

### Confidence at a glance

| Section | Recommendation in one line | Confidence |
|---|---|---|
| A. Models & MLX | Qwen3.5-4B 4-bit, non-thinking, via a sidecar now and mlx-swift-lm later. Foundation Models as tier 0. Warm prefix cache. | **Medium** |
| B. No-composition | Quote-anchored JSON edits, then a schema, then a deterministic validator, then optional voting. | **High** (principle) / **Low** (thresholds) |
| C. Clarity & timing | Lead with parse-based metrics. Flag hedges only when stacked. Defer feedback with a draft/review split. | **Medium** |
| D. PD corpus | Standard Ebooks plus stripped PG. Dual date filter. SQLite FTS5 + features + int8 vectors, about 200–400 MB. | **Medium-high** (legal US) / **Medium** (retrieval) |
| E. Prior art | The gap is real. Position as "corrects, never composes; never leaves the Mac." | **High** |
| F. Fiction | BookNLP backbone, LLM for narrow cited attributes, MiniCheck verification, LaunchAgent with catch-up. | **Medium** |
| G. Essays | Inventory and coverage functions. Labels need a fine-tuned adapter. Fallacies only as questions. | **Medium** (Tier A) / **Low** (Tier B–C) |
| H. Engineering | NSTextView/TextKit 2, files per chapter, Markdown + GRDB + git/CAS snapshots, SwiftPM-assembled `.app`. | **Medium-high** |

---

## A. A 4B model at 46 tok/s fits; the Swift build path does not yet

### Recommendation
- **Default model: Qwen3.5-4B, 4-bit MLX, with thinking turned off.** Thinking is disabled through `enable_thinking: false`. The old `/no_think` switch no longer works.
- **Quality tier: Qwen3-8B or Qwen3.5-9B 4-bit.** Treat it as an opt-in setting or overnight-only.
- **Zero-download tier 0: Apple Foundation Models**, with `@Generable` structs.
- **v0 runtime: a localhost MLX-Python sidecar**, chosen for JSON-schema support and prefix caching (see decisions 1 and 3). The user already runs headless LM Studio for another project, which is a precedent ([LM Studio structured output](https://lmstudio.ai/docs/advanced/structured-output)).
- **Target runtime: mlx-swift-lm 3.x in-process**, using MLXLLM, MLXGuidedGeneration and MLXEmbedders, built once with Xcode.
- **Cache structure:** a fixed prefix of system prompt, style rules and local paragraph context, prefilled once. Restore it for each sentence. Don't use a single growing chat.

### Confidence: medium
Throughput and licensing are well sourced. Editing quality for 3–4B models has not been benchmarked by anyone. The Swift build workaround is unverified.

### Key evidence

**Editing quality.** No 2025–2026 study tests 3–4B models on standard minimal-edit benchmarks. The closest evidence is for 8–9B models:

- With greedy decoding, BEA-2019 F0.5 was gemma-2-9b-it 59.5, Llama-3.1-8B 54.0 and Qwen3-8B 56.3.
- With **edit-level majority voting**, Qwen3-8B rose to **68.7**, within about 2 points of GECToR's 70.0 ([arXiv 2605.13624](https://arxiv.org/html/2605.13624)).
- Very small older models (Gemma 2B, TinyLlama) average **≈5 F0.5 on JFLEG** ([arXiv 2601.03874](https://arxiv.org/pdf/2601.03874)). Model generation matters more than parameter count alone.

**Qwen3.5-4B model card** ([Qwen3.5-4B](https://huggingface.co/Qwen/Qwen3.5-4B)):
- Apache-2.0, released February 2026.
- Hybrid architecture: Gated DeltaNet layers plus 1-in-4 full-attention layers.
- 262K context.
- IFEval 89.8.

Apple describes its ~3B on-device model as "competitive with Qwen-3-4B and Gemma-3-4B in English" but publishes no editing numbers ([Apple ML Research](https://machinelearning.apple.com/research/apple-foundation-models-2025-updates)).

**Speed on an M1 Pro 16 GB** (same protocol across engines):

| Model (4-bit) | Engine | Decode | Prefill | Peak memory | Source |
|---|---|---|---|---|---|
| Qwen3.5-4B | stock mlx-lm | **46.4 tok/s** | — | — | [kapitsa PR #75](https://github.com/nace-ai/kapitsa/pull/75) |
| Qwen3.5-4B | various | — | ≈284–302 tok/s | 4.4–7.2 GB | [kapitsa PR #86](https://github.com/nace-ai/kapitsa/pull/86) |
| Qwen3.5-9B | mlx-lm | **≈30 tok/s** | ≈165–170 tok/s | **9.6 GB** | [kapitsa PR #86](https://github.com/nace-ai/kapitsa/pull/86) |

- With the prefix cache warm, follow-up latency falls to **0.11–0.8 s**.
- These are single-author benchmarks and report no time-to-first-token (TTFT).
- One independent run recorded **TTFT 4.4 s** at an unknown prompt size ([MetriLLM](https://metrillm.dev/result/018305c7-9409-4033-8e5a-80a086f5ad50)).
- **Per-sentence budget:** a 2–3-option JSON reply is about 80–200 tokens. That works out to about **2–4 s (4B) or 3–7 s (9B)** per sentence. It suits on-demand or breakpoint review, not keystroke-level feedback.
- **Memory:** 9B at about 9.6 GB peak leaves very little room next to macOS and the app on 16 GB.

**Build path.**
- The mlx-swift README's statement that SwiftPM can't build the shaders is quoted in decision 1 ([mlx-swift](https://github.com/ml-explore/mlx-swift)).
- The Package.swift looks for a fixed `default.metallib` ([Package.swift](https://fr.github.com/ml-explore/mlx-swift/blob/main/Package.swift)).
- Since Xcode 26 the Metal toolchain is a separate download, and `xcodebuild` can fail to find it ([Forums 787221](https://developer.apple.com/forums/thread/787221?answerId=848139022)).
- **mlx-swift-lm 3.x is otherwise mature** ([mlx-swift-lm](https://github.com/ml-explore/mlx-swift-lm)). It ships:
  - MLXGuidedGeneration, "grammar-constrained generation (JSON Schema or EBNF) for any MLX model";
  - MLXEmbedders;
  - LoRA fine-tuning;
  - an MLXFoundationModels bridge, which needs the 27.0 SDK.

**Apple Foundation Models.**
- `@Generable` "fundamentally guarantees structural correctness" through constrained decoding ([WWDC25 286](https://developer.apple.com/videos/play/wwdc2025/286/?time=175)).
- The context window is reportedly **4,096 tokens per session** ([dev.to](https://dev.to/arshtechpro/apples-foundation-models-framework-run-ai-on-device-with-just-a-few-lines-of-swift-lbp)). That limits it to a sentence plus a small surrounding window.
- WWDC26 announced an open-source framework and a third-party `LanguageModel` protocol ([WWDC26 241](https://developer.apple.com/videos/play/wwdc2026/241/)).

**Structured output by runtime.**

| Runtime | JSON-schema / grammar support | Source |
|---|---|---|
| Stock `mlx_lm.server` | Reportedly **ignores** `response_format` | [agency-lang PR #1112](https://github.com/egonSchiele/agency-lang/pull/1112) |
| mlx-openai-server | Honors JSON schema; has `--prompt-cache-size` | [PyPI](https://pypi.org/project/mlx-openai-server/) |
| vllm-mlx | Honors JSON schema; prefix caching | [GitHub](https://github.com/waybarrios/vllm-mlx) |
| Outlines llguidance backend | Lists MLX-LM support | [Outlines llguidance](https://dottxt-ai.github.io/outlines/main/api_reference/backends/llguidance) |

No source gives schema-validity rates or quality loss for 3–4B models under constrained decoding.

### Open questions
- Does the metallib-copy shortcut work, with a pinned wheel/submodule pair?
- Can the macOS 27 CLT get the Metal toolchain without Xcode?
- What are Foundation Models' availability, context size and throughput on an M1 Pro running macOS 27.3?
- Which sidecar honors JSON schema **and** snapshot/restore of Qwen3.5's hybrid recurrent state?
- How do the candidate 3–4B models compare on an in-house tone/concision/hedging eval?
- See consolidated questions 1–8.

---

## B. Over-correction is a stable trait, so the validator is the product

### Recommendation
The model emits only this:

```json
{"edits":[{"original":"<exact substring>","replacement":"…","category":"tone|concision|clarity|hedging","occurrence":1}]}
```

The schema constrains `category` to an enum, caps `options` at 2–3 items, and puts a `maxLength` on each replacement. **The model never emits offsets.** Code resolves the quote to UTF-16 offsets. Every edit then passes a validator, cheapest checks first:

1. **Anchor check.** The quote must occur verbatim, inside one sentence, and must not overlap another edit.
2. **Size caps.** For example, the replacement may be at most about 2× the original plus a small constant, and insertions at most about 3 tokens.
3. **Hard-fail checks.** Reject any new proper noun or named entity, new number, URL, quotation, or new sentence (an increase in terminal punctuation).
4. **Novel-content-word check.** Every content word must share a lemma with the original sentence. Allow function words and spelling or confusion-set fixes.
5. **Re-diff check.** Apply the edit and re-diff with ERRANT. Reject the edit if the actual change is larger or of a different kind than the model declared.

On top of that, run **k-sample edit-level voting** (k≈4–8, keep edits that appear in at least τ samples). Use it in the background or for ambiguous flags. The prompt lists the allowed edit taxonomy, and at least a third of the few-shot examples should have **empty** edit lists.

**Validator thresholds** are design choices to calibrate locally. No published values exist.

### Confidence
- **High** for the architecture. Several independent lines of work agree.
- **Low** for the specific thresholds. No published false-positive or false-negative rates exist for novel-content or length-ratio validators.

### Key evidence

**Prior art agrees on anchored spans plus replacements, never rewritten passages.**
- LanguageTool returns `offset`/`length`/`replacements`, in UTF-16 units according to wrapper code ([language_tool_python](https://language-tool-python.readthedocs.io/en/latest/_modules/language_tool_python/match.html)).
- M2/ERRANT encodes typed `A start end|||TYPE|||correction` edits and can extract and type the edits from any pair of original and corrected text ([ERRANT](https://github.com/chrisjbryant/errant)).
- GECToR's principle is "tag, not rewrite" ([ACL 2020.bea-1.16](https://aclanthology.org/2020.bea-1.16)).
- Text-editing models are "less prone to hallucinations" when source and target overlap heavily ([arXiv 2206.07043](https://ar5iv.labs.arxiv.org/html/2206.07043)).
- Kaneko & Okazaki showed that LLMs predicting edit spans perform comparably to full-target output on GEC, paraphrasing, formality and simplification, while generating far less text ([arXiv 2305.11862](https://arxiv.org/abs/2305.11862)).

**Over-correction is documented repeatedly.**
- ChatGPT "leans toward over-correction" ([arXiv 2304.01746](https://arxiv.org/pdf/2304.01746)).
- In Goto et al. (BEA 2026), voting raised Llama-3.1-8B's precision on CWEB-G from **19.8 to 37.9**, at a cost in recall (61.5 to 33.1). Stray chatter disappeared because it doesn't recur across samples ([arXiv 2605.13624](https://arxiv.org/html/2605.13624v1)).
- Karpo & Chernodub (EMNLP Findings 2026) found that a taxonomy of allowed edits in the prompt bounds scope. **Batching several sentences per prompt systematically lowered the edit rate.** Their optimized prompt reached BEA-2019 F0.5 78.32 ([arXiv 2609.10810](https://arxiv.org/abs/2609.10810)).
- For fine-tuning, adding already-correct sentences with identity targets raised F0.5 from 60.3 to about 66.9 ([arXiv 2506.13148](https://arxiv.org/html/2506.13148v1)).

**Validator signals.**
- Entity precision-source, the share of generated entities that appear in the source, is a validated hallucination signal ([Nan et al. 2021](https://arxiv.org/abs/2102.09130)).
- The same paper shows that ROUGE-style overlap can't measure factual consistency. So **semantic similarity is a weak guard against additions**: an added clause can keep cosine similarity high.

### Open questions
- On a small labelled set of the user's own prose, what false-reject and false-accept rates do the thresholds produce?
- Does ERRANT classify style edits usefully, or do they mostly land in `R:OTHER`?
- ERRANT is Python/spaCy, so how does it run inside a Swift app?
- Does batching sentences lower the edit rate for a 4B model as it does for larger ones?
- See consolidated questions 9–12.

---

## C. Only three muddling habits have strong lab evidence

### Recommendation
**Rank the deterministic metrics by the strength of their evidence:**
- Distance from subject to main verb, and buried main clauses (dependency parse).
- Maximum dependency distance.
- Sentence-length outliers, around 20–25 words. Flag the outliers, not the average.
- High-precision phrase lists: throat-clearing openers, "there is/are", redundant pairs, repeated words.
- Stacked intensifiers.

**Keep these soft or off by default:**
- Nominalization and agentless-passive flags.
- Hedges: flag **density or stacking only**, never a single hedge.

**Send these to the LLM:**
- Tone drift.
- Abstract subjects and actions hidden in nouns.
- Undefined terms.
- "Is this passive or this jargon appropriate here?"

**Feedback policy:**
- A **drafting mode with no flags** and a **review mode**.
- Flags appear at breakpoints (end of paragraph, a pause, save) or when the writer asks.
- Marks are muted and sit in the margin. They never cover text.
- The writer sets a **top-N cap** on how many flags show.
- Each flag gets one line of neutral, task-level explanation.
- Every rule can be dismissed permanently.
- No scores, streaks, praise or red.

### Confidence: medium
The psycholinguistic findings are robust. The timing policy is extrapolated from interruption research, because no controlled study compares live underlining with deferred review for adult writers in their first language. That is the largest gap in this section.

### Key evidence

**What has strong lab evidence.**
- **Long-distance dependencies:** Gibson's Dependency Locality Theory (DLT) ties sentence difficulty to the distance between dependent words. Locality effects show up in reading times ([Grodner & Gibson 2005](https://www2.bcs.rochester.edu/sites/fjaeger/teaching/LabSyntax2006/readings/Grodner_Gibson_Cog_Sci_2005.pdf); [Levy et al. 2013](https://www.mit.edu/~rplevy/papers/levy-fedorenko-gibson-2013-jml-clean.pdf)). Surprisal theory disputes the mechanism ([Futrell et al. 2020](https://tedlab.mit.edu/tedlab_website/researchpapers/futrell%20gibson%20&%20levy%202020.pdf)).
- **Needless long words:** these lowered readers' judgments of the author's intelligence, through lost processing fluency ([Oppenheimer, ScienceDaily](https://www.sciencedaily.com/releases/2005/10/051031075447.htm)).
- **Hedges:** their effect depends on the type. "Likely" and "I think" increased persuasion ([Wharton](https://knowledge.wharton.upenn.edu/article/can-hedging-make-you-a-better-communicator/)). Under high message relevance, "powerless" markers hurt attitudes ([Holtgraves](https://aquila.usm.edu/fac_pubs/437)).

**What is mixed or consensus only.**
- **Nominalizations** slow reading but often leave comprehension unchanged ([Venagli et al. 2025](https://tmalsburg.github.io/ComprehensionWorkshop/abstracts/VenagliEtAl2025)).
- **Plain-language advice** produced "No Effect … on Reading Comprehension" in one eye-tracking study ([Balling](https://research-api.cbs.dk/ws/files/57294517/laura_winther_balling_no_effect_acceptedmanuscript.pdf)).
- **Active voice** is government consensus guidance, not experimental evidence ([plainlanguage.gov](https://plainlanguage.gov/about/history/memo-guidelines/)).

**Detector precision.**
- No popular prose linter publishes precision figures.
- proselint's own scoring penalizes false positives quadratically: 100 true hits plus 10 false ones scores 81 ([proselint score.py](https://sources.debian.org/data/main/p/python3-proselint/0.8.0-1/proselint/score.py)).
- Regex passive detection misfires on noun homographs and across clauses ([Yoast](https://yoast.com/help/false-positives-english-passive-analysis/)).
- Williams' *Style* and Pinker's *The Sense of Style* were reached only through secondary teaching sources ([Purdue OWL](https://owl.purdue.edu/owl/multilingual/multilingual_students/nominalizations_and_subject_position.html)).

**Timing and interruption.**
- Iqbal & Horvitz's field study logged 974 sessions. After an immediately answered alert, users took on average **16.5 min** to return to the suspended task. **27% of suspensions lasted over 2 h.** Windows that stayed more than 75% visible were resumed faster ([CHI 2007](https://www.erichorvitz.com/CHI_2007_Iqbal_Horvitz.pdf)).
- Interruptions during the *evaluation* phase of a task cost the most ([Cutrell et al. 2001](https://www.microsoft.com/en-us/research/wp-content/uploads/2016/02/Interact2001Messaging.pdf)).
- About 44% of interruptions are self-interruptions ([Gallup/Mark](https://news.gallup.com/businessjournal/23146/too-many%20-interruptions-work.aspx)). That matters for a compulsive self-editor, because every visible flag invites one.
- Automated writing feedback helps on average (g = 0.55) ([Frontiers 2021](https://www.frontiersin.org/journals/education/articles/10.3389/feduc.2021.645758/epub)). However, **more than a third of feedback interventions lower performance**, especially when the feedback draws attention to the self rather than the task ([Kluger & DeNisi](https://cris.huji.ac.il/en/publications/the-effects-of-feedback-interventions-on-performance-a-historical/)).
- One small study (N=32) found no effect of immediate vs. delayed automated feedback ([core.ac.uk](https://core.ac.uk/download/84321411.pdf)).

**Neurodivergent writers.** Evidence is adjacent, not direct:
- In a study of neurodivergent graduate students, "anxiety driven by intensive feedback cycles" was a recurring theme ([Frontiers 2023](https://www.frontiersin.org/articles/10.3389/feduc.2023.1295268)).
- Autistic and ADHD participants asked for alerts and filters they control ([UCL ITAKOM](https://discovery.ucl.ac.uk/id/eprint/10166786/1/ITAKOM%20FINAL_Ruttenberg%208%20FEB%202023.pdf)).
- Writing-center practice is to separate drafting from editing ([UNC](https://writingcenter.unc.edu/tips-and-tools/adhd-and-graduate-writing)).

### Open questions
- Does Apple's NaturalLanguage framework offer dependency parsing on macOS 27? If not, which parser is used on-device?
- Has anyone run a controlled study of live vs. deferred style feedback in adult first-language writing, or with autistic or ADHD adults?
- See consolidated questions 13–16.

---

## D. Standard Ebooks plus a dual date filter yields a clean corpus

### Recommendation

**Sources**
- **Primary: Standard Ebooks (CC0).**
- **Supplementary: Project Gutenberg (PG)** texts from an rsync mirror, with **every PG reference stripped**. Don't name PG anywhere in the app or its marketing.

**Inclusion filter for a worldwide build**
- Published **≤1930**, and
- Author (and translator) died **≤1955**.
- A region-gated US pack is possible but adds complexity.

**Curation**
- Weight toward 1880–1930 prose and plain-style essayists. Down-rank passages with a high archaism score.
- Exclude passages flagged by a slur lexicon plus a classifier. Don't mask them: masked text is useless as an exemplar.
- Have a human review the most-served passages.
- Show author, work, year and chapter with every example.

**Retrieval**
- A single read-only SQLite file holds about **200k–500k passages** of 1–5 sentences.
- Retrieval layers:
  1. **Precomputed stylistic-feature columns and pattern tags.** This is the primary ranking.
  2. **FTS5 BM25** for keyword queries.
  3. **384-dim int8 embeddings** (bge-small class) for tie-breaks.
- Fuse the results with reciprocal rank fusion.
- Brute-force vector search is enough at this size.

### Confidence
- **Medium-high** for US legality. The PG license page could not be fetched live during research.
- **Medium** for non-US terms.
- **Medium** for the retrieval design. Nobody has evaluated style-based exemplar retrieval.

### Key evidence

**Legal**
- Works published in 1930 entered the US public domain on 1 January 2026 ([Duke CSPD](https://web.law.duke.edu/cspd/publicdomainday/2026/)). Works published before 1931 are PD in the US, and foreign works from after 1928 may carry restored US copyright ([Cornell chart](https://guides.library.cornell.edu/copyright/publicdomain)).
- PG's distribution conditions apply "unless you have removed all references to Project Gutenberg" ([PG License](https://www.gutenberg.org/policy/license); quoted from a search extract because the site returned 503). Commercial use of the trademark requires royalties ([PG Permissions](https://gutenberg.org/policy/permission.html)).
- Standard Ebooks content "is dedicated to the public domain via the CC0 1.0" ([Standard Ebooks](https://standardebooks.org/about)). Its bulk zips are a Patrons Circle benefit; single books are free ([bulk downloads](https://standardebooks.org/bulk-downloads)).
- PG forbids automated scraping of the website and directs bulk users to mirroring ([PG robot policy](https://gutenberg.org/policy/robot_access.html)).
- Canada moved to life+70 from 30 December 2022, without retroactive effect ([U Waterloo](https://uwaterloo.ca/copyright-at-waterloo/news/copyright-term-changes-life-plus-70-years)).
- HathiTrust treats non-US works as PD worldwide only after 125 years, a useful conservative benchmark ([UC HathiTrust](https://help.hathitrust.universityofcalifornia.edu/support/solutions/articles/9000207726)).
- **Example of the trap:** Faulkner's 1930 novel is PD in the US but not in life+70 jurisdictions.

**Sizing**
- PG19 averages about 400 KB per book (11.7 GB across 28.7k books). It masks offensive words with placeholder tokens, which makes it unusable for display ([HF pg19](https://huggingface.co/datasets/deepmind/pg19)).
- Estimates for 300k passages:

| Component | Size |
|---|---|
| Text | ≈60–100 MB |
| int8 384-dim vectors | ≈115 MB |
| binary vectors (alternative) | ≈14 MB |
| FTS5 index | ≈30–60% of the text |

**Retrieval tooling**
- FTS5 offers weighted `bm25()`, a porter stemmer and contentless tables ([SQLite FTS5](https://www.sqlite.org/fts5.html)).
- sqlite-vec is MIT/Apache, still alpha, and brute-force only ([sqlite-vec](https://alexgarcia.xyz/sqlite-vec/)). Swift wrappers exist ([SQLiteVecKit](https://swiftpackageindex.com/carlosypunto/SQLiteVecKit)).
- MLXEmbedders now lives in mlx-swift-lm ([mlx-swift-examples releases](https://github.com/ml-explore/mlx-swift-examples/releases)).
- **Pooling pitfall:** a known bug silently mean-pooled some bge models instead of using the CLS token ([taylorai/mlx_embedding_models](https://github.com/taylorai/mlx_embedding_models)). Check that vectors computed at build time and at runtime match (cosine ≈1.0).

### Open questions
- What does the live PG license currently say?
- What is Wikisource's licensing policy?
- How does the EU "rule of the shorter term" apply, and what are the UK and Australian terms?
- Which embedding approach captures style rather than topic?
- How fast is a 300k-row scan on an M1 Pro?
- Is Standard Ebooks' catalog big enough on its own?
- See consolidated questions 17–21.

---

## E. No incumbent corrects without composing, fully on-device

### Recommendation
**Position:** "corrects, never composes; never leaves your Mac."

The concrete design commitments behind that:
- Few flags, each shown with an honest severity.
- Each rule can be turned off.
- No readability score.
- The writer picks among span-limited options. Nothing is applied automatically.
- An authorship marker on accepted suggestions, iA-style, so writers can prove provenance to platforms and agents.
- Opt out of, or mark, Apple's system Writing Tools.
- Avoid what has burned competitors:
  - attributing feedback to real, named writers;
  - training on user text;
  - an ever-rising subscription.

### Confidence: high
The landscape is well documented from official vendor pages. Complaint evidence comes from reviews and forums, not Reddit or Hacker News directly.

### Key evidence
**The market splits into three groups, and none offers the whole product.**

| Group | Examples | Gap |
|---|---|---|
| Flag-and-coach checkers | Hemingway, ProWritingAid, Grammarly, LanguageTool | Now ship cloud rewriters. Hemingway Plus rewrites "leverage cloud-based AI" ([Hemingway](https://hemingwayapp.com/help/docs/rewriting-text-with-ai-tools)). |
| Calm, AI-free manuscript editors | Scrivener, Ulysses, iA Writer | Scrivener "contains no artificial intelligence" ([L&L KB](https://scrivener.tenderapp.com/help/kb/general/does-scrivener-use-ai)), but they flag little or nothing. |
| Generative fiction suites | Sudowrite, Novelcrafter | Compose text. Novelcrafter can run local models through LM Studio or Ollama but is built to compose ([Novelcrafter](https://www.novelcrafter.com/help/docs/ai-connections/lm-studio)). |

- **The nearest neighbour is iA Writer.** Style Check is local, its text "stays private and on your device", and "no deletions occur unless you choose". But it uses fixed lists and regex and offers **no replacement options** ([iA Style Check](https://ia.net/writer/support/editor/style-check?tab=mac)). Its Authorship feature dims AI-inserted text ([iA Authorship](https://ia.net/writer/support/editor/authorship)).
- **The 2025–26 local Mac utilities rewrite whole selections.** Tidy, Write Lint and Brisktype are system-wide "fix my text" tools, not manuscript editors ([Write Lint](https://www.producthunt.com/products/write-lint/makers); [Brisktype](https://www.producthunt.com/products/brisktype)).

**Complaints the design answers directly.**
- **Over-flagging:**
  - Reedsy rates Hemingway 2/5 for fiction ([Reedsy](https://reedsy.com/blog/hemingway-app-review)).
  - Hemingway stopped flagging all adverbs in August 2026 ([Hemingway blog](https://4.hemingwayapp.com/blog/posts/20260818-improving-how-hemingway-detects-weakeners)).
- **The correct-vs-compose line, as communities enforce it:**
  - Royal Road warns that Grammarly AI edits can read as AI-generated ([Royal Road](https://www.royalroad.com/blog/57)).
  - An itch.io jam says Grammarly "should only be correcting your writing and not writing it for you" ([itch.io](https://itch.io/jam/nerdyteachers-game-design-jam-1/topic/4732031/is-grammarly-allow)).
  - Hemingway's AI fixes can raise a text's AI-detection score ([Originality.ai](https://originality.ai/blog/hemingway-editor-plus-readability-review)).
- **Homogenization:**
  - Co-writing with InstructGPT reduced lexical and content diversity ([arXiv 2309.05196](https://arxiv.org/pdf/2309.05196)).
  - AI suggestions pushed Indian writers toward Western styles ([arXiv 2409.11360](https://arxiv.org/pdf/2409.11360)).
- **Trust:**
  - Grammarly's "Expert Review" attributed feedback to real writers without consent. It was disabled in March 2026 and a class action is pending ([Engadget](https://engadget.com/ai/grammarly-has-disabled-its-tool-offering-generative-ai-feedback-credited-to-real-writers-201614257.html)).
  - **This is directly relevant to the "author avatar" and PD-exemplar features.** Never present exemplars as the author's opinion of the user's text.
- **Apple's Writing Tools intrude even into AI-free apps** ([L&L](https://www.literatureandlatte.com/blog/scrivener-and-ai-why-do-i-see-ai-prompts-in-my-scrivener-projects-on-mac)).
- **Story notes:** auto-extraction exists only inside cloud composing suites. Sudowrite's "smart import" creates character cards from text ([Sudowrite docs](https://docs.sudowrite.com/using-sudowrite/1ow1qkGqof9rtcyGnrWUBS/characters/a7tdE1ZB8KvAwMD3Mopwpd)).
- **Argument maps:** no local tool extracts an argument map from an essay draft. Argdown is manual ([Argdown](https://github.com/argdown/argdown)).

### Open questions
- What does Apple Intelligence's "Proofread" mode actually do?
- What is the API for opting a text view out of Writing Tools?
- Is there direct evidence from writer communities that span-limited choices reduce homogenization?
- See consolidated questions 22–23.

---

## F. BookNLP carries the story notes; the LLM only fills cited blanks

### Recommendation

**Extraction**
- **BookNLP (MIT)** is the backbone for characters, alias clustering, coreference, quote attribution, and each character's agent and patient actions, possessions and modifiers. It runs on the CPU, in a sidecar.
- Run the LLM per scene, on windows of about 1–3K tokens, for narrow tasks only: setting, salient actions, emotion and appearance. Every answer must:
  - give an explicit "unknown" option;
  - cite a verbatim quote before stating the claim;
  - be checked for coreference against BookNLP's IDs.

**Verification chain**
1. Exact match of the quote after normalization (NFC, curly quotes, dash variants).
2. Fuzzy match at or above ≈0.9, within the same scene only.
3. An entailment check (MiniCheck-class, ≈770M parameters) of the quote against the claim.

Unverified items go to a separate "suggestions" lane and never appear on the canonical character sheet.

**Scene boundaries.** Use the user's own section breaks first. After that, use cues: location or time shifts, and changes in which characters are present.

**Sprites**
- Use only Kenney CC0 parts and the OGA-BY subset of LPC, filtered through `CREDITS.csv`. Add a Credits screen.
- Pre-composite each character's 64×64 layers into a cached sheet.
- Render in SwiftUI `Canvas` with `.interpolation(.none)` at integer scales. Switch to SpriteKit `.nearest` only if you need many animated actors or a moving camera.
- Map **cited** attributes through a closed vocabulary. Show anything without a citation as a visibly "unspecified" slot.
- The author avatar is just a user-built composite.

**Overnight job**
- Trigger it from a LaunchAgent with `StartCalendarInterval` (registered through `SMAppService`).
- Optionally run a one-time admin step: `pmset repeat wakeorpoweron`.
- Hold a power assertion for the duration of the job, and gate it on AC power.
- Keep a SQLite job table of (snapshot, scene, stage), commit after each scene, and make every stage idempotent.
- Pause when `thermalState` reaches serious.
- Catch up on the next launch or wake, because a missed night is normal.

### Confidence
- **Medium-high** for BookNLP and the extraction-plus-verification design.
- **Medium** for overnight reliability. The relevant behaviour is anecdotal and Apple won't guarantee it.
- **Low** for small-LLM accuracy on fiction attributes. Nobody has measured it.

### Key evidence

**BookNLP accuracy** (big model) ([BookNLP](https://www.github.com/booknlp/booknlp)):

| Task | Score |
|---|---|
| Entity F1 | 90.0 |
| Coreference avg F1 | 79.0 |
| Speaker attribution B3 | 89.9 |

- Speed: 3.6–15.4 min per 99K-token novel on a 2019 Intel MacBook Pro CPU.
- Its `.book` JSON maps almost directly onto a character sheet, with token offsets.
- **Out of domain it is much weaker:** quotation attribution was **0.42** on PDNC novels ([arXiv 2307.03734](https://arxiv.org/html/2307.03734v1)).

**Prompted small LLMs are worse at coreference.**
- On IdentifyMe, Llama-3.1-8B scored 53.3% and Mistral-7B 51.5%, against GPT-4o's 81.9%.
- On "none of the above" items they scored **0.8% and 1.7%** ([IdentifyMe](https://arxiv.org/html/2411.07466v2)). They almost never abstain.
- Supervised systems still beat LLM coreference at book scale ([BookCoref](https://web3.arxiv.org/pdf/2507.12075)).
- A fine-tuned T5-3B beat the prior state of the art in literary coreference ([arXiv 2401.17922](https://arxiv.org/abs/2401.17922)). **Fine-tuned small models are viable; prompted ones are not.**

**Scene segmentation.** Llama-based models were more robust across text types but slightly worse than BERT-based state of the art ([NAACL 2025](https://aclanthology.org/2025.naacl-long.500)).

**Verification.**
- MiniCheck-FT5 (770M) matches GPT-4 on LLM-AggreFact at about 400× lower cost ([MiniCheck](https://aclanthology.org/2024.emnlp-main.499)).
- String matching alone is "not reliable" for attribution ([arXiv 2505.12621](https://arxiv.org/html/2505.12621v1)).

**Sprite licences** ([ULPC](https://github.com/LiberatedPixelCup/Universal-LPC-Spritesheet-Character-Generator)):
- ULPC mixes CC0, CC-BY, CC-BY-SA, OGA-BY and GPL assets, and recommends CC0 or OGA-BY only for DRM'd stores.
- Kenney assets are CC0 and attribution is optional ([Kenney](https://kenney.nl/support)).

**Pixel rendering.**
- `SKTexture.filteringMode` defaults to `.linear`, which blurs scaled sprites ([Apple](https://developer.apple.com/documentation/spritekit/sktexture/filteringmode)).
- SwiftUI provides `Image.Interpolation.none` ([Apple](https://developer.apple.com/documentation/swiftui/image/interpolation)).

**Overnight behaviour.**
- A `StartCalendarInterval` job whose time passes during sleep runs on wake ([Apple archive](https://developer.apple.com/library/archive/documentation/MacOSX/Conceptual/BPSystemStartup/Chapters/ScheduledJobs.html)).
- Apple DTS says launchd "doesn't guarantee anything about the power state". Lid open: the job starts in DarkWake and may be suspended mid-run. Lid closed: it waits until the lid opens ([Forums 815034](https://developer.apple.com/forums/thread/815034)).
- One user reports `wakeorpoweron` failing from deep idle on Sequoia ([Apple Discussions JP](https://discussionsjapan.apple.com/thread/256125968)).
- `NSBackgroundActivityScheduler` is the in-app deferrable API ([Apple](https://developer.apple.com/documentation/foundation/nsbackgroundactivityscheduler)).
- Overnight, speed matters little. Spend the time on correctness instead (verifier passes and NLI checks).

### Open questions
- How fast does BookNLP run on an M1 Pro, and how should it be packaged?
- What scene-segmentation F1 do small models reach?
- How does MiniCheck handle irony, unreliable narrators and false beliefs, and how fast is it on the M1?
- Does Kenney offer a layered character pack compatible with LPC?
- What exactly do `pmset` and `caffeinate` do on macOS 27?
- See consolidated questions 24–30.

---

## G. Essay mode should inventory arguments, not judge them

### Recommendation
Functions are shipped in tiers. **Every output is a label, a highlight, a count or a question.** The model never writes a rebuttal, counterclaim, warrant or piece of evidence for the author. Enforce that with an enum-and-offset schema and a post-filter that caps the length of any free-text field.

| Tier | What ships | How it is shown |
|---|---|---|
| **A** | **Deterministic or high-precision:** a thesis locator; a claim inventory; evidence markers (numbers, citations, "according to", first-person anecdote); hedge, qualifier and absolute-language lexicons; counts of claims with no evidence marker nearby | Shipped as-is |
| **B** | **Fine-tuned adapter, soft:** PERSUADE-scheme component labels, run through a QLoRA/LoRA adapter, not few-shot; coverage nudges ("no counterclaim detected", "counterclaim but no rebuttal"); evidence-type tags (study / expert / anecdotal) | Soft suggestions |
| **C** | **Opt-in:** missing-warrant prompts ("How does this evidence show the claim?"); paragraph-vs-conclusion consistency checks; a few surface-detectable fallacy patterns ("either/or", universal quantifiers next to an anecdote, personal-attack lexicon) | Opt-in, phrased as questions, never as named fallacies |

**The map.** Nodes are anchors into the essay text, never paraphrases.
- The default view is an indented outline tree (`OutlineGroup`), which tolerates uncertain relations.
- An optional layered node-link view uses Argdown colours: green for support, red for attack, purple for undercut. Shape cues back up the colours.
- Low-confidence edges are dashed, and an "unlinked" bucket catches nodes with no confident parent.
- Export to Argdown, plus AIF-JSON.

### Confidence
- **Medium** for Tier A and the map design.
- **Low** for Tier B, which needs a fine-tune that has not been tested at 16 GB, and a dataset licence to check.
- **High** that fallacy verdicts must not ship.

### Key evidence

**Component labelling** ([arXiv 2502.14389](https://arxiv.org/html/2502.14389v2)). Favero et al. ran Qwen 2.5 7B, Llama 3.1 8B and Gemma 2 9B, using **local inference on an M1 Pro (32 GB) through Ollama**:

| Configuration | Result |
|---|---|
| Fine-tuned segmentation | **87.5 macro-F1** |
| Type classification with gold segments | 79.7 |
| End-to-end (segments inferred) | **51.5** |
| Counterclaim / Rebuttal | **50.7 / 47.5** |
| Quality rating, "Effective" precision | **15.9** |

Fine-tuning often made the quality rating *worse*.

**Datasets.**
- PERSUADE 2.0: more than 25,000 grade 6–12 essays, labelled with Toulmin-derived elements ([Zenodo](https://zenodo.org/records/8221504)). One secondary source says the licence is non-commercial ([arXiv 2608.17356](https://arxiv.org/pdf/2608.17356)).
- The Stab & Gurevych essay corpus: 402 essays labelled MajorClaim / Claim / Premise ([COLING 2025](https://aclanthology.org/2025.coling-main.442.pdf)).
- IBM Debater's evidence taxonomy: Study / Expert / Anecdotal ([IBM](https://www.research.ibm.com/haifa/dept/vst/debating_data.shtml)).

**Linking arguments to claims is hard even for frontier models.** "Linking arguments to the specific claim they address" is a failure mode shared by GPT-5.2, Llama 4 and DeepSeek ([arXiv 2603.19253](https://arxiv.org/abs/2603.19253)).

**Fallacies.**
- MAFALDA's numbers are in decision 4 ([MAFALDA](https://arxiv.org/html/2311.09761v2)).
- Llama3-8B over-predicts False Dilemma, Ad Hominem and Appeal to False Authority ([arXiv 2410.15050](https://arxiv.org/html/2410.15050v1)).
- A detector with 16.6% false positives on a "valid" class flagged **58.9%** of valid arguments that share a fallacy's scheme ([arXiv 2609.18644](https://arxiv.org/abs/2609.18644)).
- **Conclusion:** telling a student that a legitimate expert citation is "appeal to authority" would be wrong most of the time.

**Warrants.**
- Enthymeme (missing-premise) *detection* is a defined task, separate from *reconstruction* ([arXiv 2310.18098](https://arxiv.org/pdf/2310.18098.pdf)).
- Reconstructing the missing warrant would supply the author's reasoning for them, which breaks the no-composition rule.

**Map format.** Argdown v2.0 (December 2025) has an open parser and a colour grammar of green, red and purple ([Argdown map elements](https://argdown.org/guide/elements-of-an-argument-map.html)).

### Open questions
- What is the PERSUADE licence?
- Can a 4B model be QLoRA fine-tuned on a 16 GB machine with mlx-lm, and what F1 does it reach?
- What is the false-positive rate of the Tier C hints on scheme-matched valid essays?
- Which debate-analysis functions did the missing source project intend?
- See consolidated questions 31–35.

---

## H. TextKit 2 works if no view holds the whole book

### Recommendation

**Editor**
- An `NSTextView` on TextKit 2, wrapped in `NSViewRepresentable`.
- **One file per chapter or scene.**
- If one file must be huge, force TextKit 1 deliberately when the view is created. Never let it fall back by accident.

**Annotations**
- Annotations are model objects with stable IDs and anchors: offsets plus a quote-and-context fingerprint.
- They are mirrored into the text as a custom `NSAttributedString.Key`, so ranges follow edits.
- Inline marks are drawn in an `NSTextLayoutFragment` subclass.
- **Margin marks are real views in a sibling overlay**, positioned from fragment frames.

**Writing comfort**
- A text measure of 60–75 characters.
- Typewriter mode through overscroll insets.
- Focus mode through display-only rendering attributes, so dimming never touches undo.

**What not to use**
- The SwiftUI `AttributedString` `TextEditor`: fine for small fields, not for the main editor.
- STTextView code, unless you buy its commercial licence (it is GPL-3.0).

**Storage**
- Markdown files in a vault folder are the source of truth.
- A GRDB 7 SQLite sidecar holds annotations, the habit profile, derived notes, the job queue and the FTS index.
- Export to `.marginalia/` JSON or Markdown so data is never trapped.

**Snapshots**
- A nightly commit to a separate repo using `--git-dir`/`--work-tree` with a libgit2 wrapper, **or** a dependency-free content-addressed store (SHA-256 blobs plus a daily manifest).
- **Not `NSFileVersion`.**

**Build**
- `swift build` → assemble `Contents/` by script → `codesign`.
- Use a plain `.icns` icon; asset catalogs need `actool`, which only Xcode provides.
- A sandboxed build cannot shell out to `/usr/bin/git`. Use libgit2 or the content-addressed store instead.

### Confidence: medium-high
The architecture is well supported. TextKit 2's performance at manuscript scale rests on forum anecdotes. Nothing has been measured on macOS 27.

### Key evidence

**TextKit 2 at scale.**
- TextKit 2 lays out only the viewport ([WWDC21 10061](https://developer.apple.com/videos/play/wwdc2021/10061/?time=2068)).
- Developers report stutter at about **1M characters**, scrolling that "degrades significantly" above about 3,000 lines, and TextKit 1 scrolling smoothly at the same sizes ([Forums 729491](https://developer.apple.com/forums/thread/729491)).
- Forcing layout to the end of a document takes "seconds" ([Forums 761364](https://developer.apple.com/forums/thread/761364)).
- STTextView's author describes the scroller as jumping because `usageBoundsForTextContainer` is "unstable". Apple calls this "as-designed" ([krzyzanowski](https://blog.krzyzanowskim.com/2025/08/14/textkit-2-the-promised-land/)).

**The TextKit 1 fallback.**
- Reading `layoutManager` switches the view **permanently** to TextKit 1 ([Forums 729702](https://developer.apple.com/forums/thread/729702)).
- Tables trigger the same fallback ([Forums 833107](https://developer.apple.com/forums/thread/833107)).

**Fragment drawing.** Custom fragment drawing sits above the selection highlight, and the coordinate spaces are inconsistent ([Forums 709127](https://developer.apple.com/forums/thread/709127)).

**SwiftUI rich text.** The macOS 26 rich `TextEditor` exists ([Apple](https://developer.apple.com/documentation/swiftui/texteditor/init(text:selection:).md)), but attachments, links and lists are still unresolved ([Forums 787898](https://developer.apple.com/forums/thread/787898)).

**Open-source editors.**
- STTextView offers anchored-annotation plugins but is GPL-3.0 ([STTextView](https://github.com/krzyzanowskim/STTextView)).
- CodeEditTextView is MIT but is not a general `NSTextView` replacement ([CodeEditTextView](https://github.com/CodeEditApp/CodeEditTextView)).

**Storage libraries.**
- GRDB 7 is built for Swift 6 concurrency ([Swift Forums](https://forums.swift.org/t/grdb-7-is-out/77465)), and FTS5 is on by default.
- swift-libgit2 1.0.1 was released in January 2026 ([SPI](https://swiftpackageindex.com/Formkunft/swift-libgit2/information-for-package-maintainers)).
- `NSFileVersion` loses history on many file operations ([Apple](https://developer.apple.com/documentation/foundation/nsfileversion.md)).

**Bundle assembly with SwiftPM** is a community recipe ([samasaur1](https://samasaur1.github.io/blog/graphical-macos-apps-with-spm)).

### Open questions
- How does TextKit 2 perform at 150k words on macOS 27?
- Did WWDC26 change anything in TextKit?
- How does Obsidian treat a hidden `.marginalia/` folder?
- Do the libgit2 wrappers build under Swift 6 strict concurrency?
- Is `notarytool` available with only Command Line Tools installed?
- See consolidated questions 36–40.

---

## Conclusion

The research changes where the risk sits. It isn't model quality: a 4B model with span-only output, voting and a strict validator is close to what the GEC literature says works. The risk is in three places a sweep can't settle: the Swift/Metal build path, how style-based exemplar retrieval behaves, and the honesty of derived claims about fiction. Each is a small, measurable experiment, not a research programme. That suggests a sequence:

1. **Week one:** a throwaway harness that runs the sidecar, a validator and a 50-sentence labelled set drawn from the user's own prose.
2. **Then:** the TextKit 2 shell.

A less obvious point: the strongest product claim, "never composes", is also the cheapest to prove. The validator can log every rejected suggestion. That gives the writer, and any agent or platform that asks, an audit trail no cloud competitor can match. Exemplars carry a related obligation. Grammarly's Expert Review episode shows that a named author must only ever *illustrate a pattern*. The app must never let the author appear to *judge the user's text*.

---

## Open questions for narrower follow-up (Claude Science prompt seed)

Grouped by area and prioritized. **P0** blocks an architecture decision. **P1** sets a parameter or vendor choice. **P2** refines the design. Each question is meant to be answerable with primary sources or a bounded local experiment.

### Runtime and build (A, H)
1. **[P0]** With mlx-swift-lm 3.32.x, which MLX core commit does the pinned mlx-swift submodule use, and which `mlx-metal` pip wheel version ships the matching `mlx.metallib`? Does placing that file as `default.metallib` beside a `swift build` binary (or in `Contents/Resources`) load, and run a Qwen3.5-4B generation, without missing-kernel errors?
2. **[P0]** On macOS 27.3 with Command Line Tools only, can the separate Metal toolchain be installed (for example with `xcodebuild -downloadComponent MetalToolchain` or an equivalent) without full Xcode? Does the mlx-swift CMake/Ninja route then compile its `.metal` kernels?
3. **[P0]** Is the FoundationModels framework available on an M1 Pro running macOS 27.3? What is its on-device context length in macOS 27, and what are its measured TTFT and decode speed for a 300–600-token prompt? Does `import FoundationModels` link under `swift build` with CLT only?
4. **[P0]** Which local MLX server supports **both** JSON-schema-constrained output **and** prefix-cache snapshot/restore for Qwen3.5's hybrid Gated-DeltaNet architecture: mlx-openai-server, vllm-mlx, LM Studio headless or mlx-optiq? In mlx-swift-lm, can a prefilled `ChatSession` cache be cloned or restored per request while MLXGuidedGeneration is active?
5. **[P1]** On an M1 Pro 16 GB, with a warm ~500-token prefix and a ~40-token suffix, what are the TTFT and total latency for a 150-token constrained JSON reply? Measure Qwen3.5-4B (4-bit and 8-bit) and Qwen3.5-9B (4-bit) in the chosen runtime.
6. **[P1]** What is Metal's `recommendedMaxWorkingSetSize` on a 16 GB M1 Pro under macOS 27? Does Qwen3.5-9B 4-bit trigger memory pressure or swap alongside a running SwiftUI app plus a browser?
7. **[P1]** Verify from the Hugging Face model cards the licence and mlx-community 4-bit/8-bit repo names for Qwen3.5-4B/9B, Gemma 3 4B/3n, Llama 3.2 3B, Phi-4-mini, Granite (3B-class) and SmolLM3-3B.
8. **[P1]** On a 200-sentence in-house set covering tone, concision, clarity and hedging (plus CoEdIT or EditEval subsets if obtainable), compare candidate 3–9B models under the span-JSON format. Measure precision of accepted edits, the edit rate on already-clean sentences, and the effect of k=4/8 voting.

### No-composition validator (B)
9. **[P0]** On a labelled set of about 300 model suggestions on the user's own prose (marked acceptable / composing / meaning-changing), what false-reject and false-accept rates do these produce: (a) a replacement-length cap of 2×+c, (b) a novel-content-lemma check, (c) hard-fail on new entities, numbers or sentences, (d) ERRANT re-diff type whitelisting? Which combination maximizes precision while keeping at least 50% recall?
10. **[P1]** How does ERRANT classify style-level edits (concision and hedging removal)? Are most of them `R:OTHER`? Is there a Swift-native or sidecar-friendly alternative for aligning edits and classifying their type?
11. **[P1]** Does batching 3–5 sentences per prompt lower the over-edit rate for a 4B model, as Karpo & Chernodub (EMNLP Findings 2026) report for larger models? What batch size did they use?
12. **[P2]** Has anyone evaluated copy-bias or logit-bias toward source tokens as a minimality lever, as opposed to a speed technique, in LLM-based grammar correction?

### Clarity science and feedback (C)
13. **[P0]** Does Apple's NaturalLanguage framework on macOS 27 provide dependency parsing? If not, which on-device parser is most accurate on long, messy sentences for subject-to-verb distance and passive detection (`nsubjpass`): spaCy in a sidecar, Stanza, or a Core ML-converted parser? At what cost per 1,000 sentences on an M1 Pro?
14. **[P1]** Is there any controlled study (keystroke-logging or eye-tracking) comparing live style or grammar underlining with deferred review, for adult writers in their first language? Measure composition fluency, revision count and text quality.
15. **[P1]** Is there empirical work on autistic or ADHD *adult* writers' tolerance of live feedback, perfectionism in revision, or compulsive self-editing as a measured construct? Search PsycINFO for revision × ADHD/autism × perfectionism.
16. **[P2]** Using primary sources (Williams & Bizup's *Style*, Pinker's *The Sense of Style*), list each principle with its stated rationale and any empirical citations the authors give. Which principles have experimental support beyond DLT and processing fluency?

### Public-domain corpus (D)
17. **[P0]** Read in full the current text of the Project Gutenberg License and Permissions pages. Does a paid App Store app bundling PG-derived texts with all references stripped owe anything? Does an acknowledgment line count as trademark use?
18. **[P1]** For EU, UK, Australia and Canada: how do the rule of the shorter term and authors' death years affect a worldwide bundle of works published ≤1930? Confirm that "author and translator died ≤1955" is enough for each jurisdiction.
19. **[P1]** Which embedding models or methods capture *stylistic* rather than topical similarity (style-embedding research, authorship-attribution encoders)? Is there a benchmark for retrieving passages that show the same rhetorical pattern?
20. **[P1]** How many CC0 titles does Standard Ebooks currently have, split into fiction and essays/oratory? What is its spelling-modernization policy? Can the corpus be assembled from free single-book downloads, without the Patrons Circle bulk zips?
21. **[P2]** Benchmark sqlite-vec brute-force search (int8 and binary) over 300k × 384 vectors against USearch on an M1 Pro. What are p50 and p95 query latency and memory?

### Prior art (E)
22. **[P1]** What does Apple Intelligence Writing Tools "Proofread" do on macOS 27: is it on-device, does it return span-level or whole-text output, can apps opt out? What API lets an `NSTextView` disable or restrict Writing Tools?
23. **[P2]** Is there research or user data showing that writer-chosen, span-limited suggestions homogenize style less than whole-sentence rewrites?

### Fiction pipeline (F)
24. **[P0]** Does BookNLP install and run on Apple Silicon (arm64, Python 3.12, PyTorch MPS or CPU)? What are the small/big model runtimes on a 100k-word manuscript on an M1 Pro? Are its pretrained weights under the same MIT licence as the code?
25. **[P1]** What scene-boundary F1 do the NAACL 2025 (Zehe, Fischer & Hotho) models reach, and how does LitSeg (2026) do on English fiction? Has any 3–9B prompted model been measured on English scene segmentation?
26. **[P1]** How accurate is MiniCheck (or an equivalent small NLI model) on literary text: figurative language, irony, unreliable narrators, characters' false beliefs? How fast does it run on an M1 Pro (MLX, Core ML or PyTorch-MPS)?
27. **[P1]** What hallucination or misattribution rate do 4–9B models show when extracting appearance and setting attributes from fiction with cite-then-claim JSON? Is there any dataset to evaluate it (e.g., CROSS character profiles)?
28. **[P1]** Confirm the licences on original LPC entries (CC-BY-SA 3.0 + GPL 3.0 dual?). How large is the CC0 + OGA-BY subset of ULPC by slot (body, hair, torso, legs, headwear)? Which Kenney packs provide layered character parts compatible with 64×64?
29. **[P1]** From `man pmset` and `man caffeinate` on macOS 27: what are the exact semantics of `repeat wakeorpoweron` versus `schedule`? Is `caffeinate -s` AC-only? Do scheduled wakes from deep idle or standby work on Apple Silicon laptops under macOS 26/27?
30. **[P2]** Can an `SMAppService.agent`-registered LaunchAgent run a helper from inside a sandboxed app bundle? What entitlements does that helper need to read a user-chosen vault folder (security-scoped bookmarks)?

### Essay mode (G)
31. **[P0]** Find the user's debate-analysis project source, which was not found in this sweep. Which functions does it define (e.g., claim inventory, clash or rebuttal mapping, burden analysis, weighing)? Map each to the Tier A/B/C scheme in section G.
32. **[P0]** What licence covers PERSUADE 2.0 and the Feedback Prize data? Is it non-commercial? Are commercially usable argument-component datasets available instead, e.g. the Stab & Gurevych essay corpus licence?
33. **[P1]** Can a QLoRA/LoRA adapter for PERSUADE-scheme component labelling be trained with mlx-lm on a 16 GB M1 Pro for a 4B model? What end-to-end macro-F1 does it reach compared with the 51.5 reported for Llama 3.1 8B?
34. **[P1]** What false-positive rate do the Tier C surface hints (either/or, universal quantifiers next to anecdote, personal-attack lexicon) produce on valid student essays that share a fallacy's scheme (Touché 2026 hard negatives, Scheme Foils)?
35. **[P2]** Is there user research on which argument-map style (indented tree, node-link graph, sunburst) best helps writers revise? Does a "missing counterargument" nudge improve essays without making them formulaic?

### Editor engineering (H)
36. **[P1]** Benchmark a stock TextKit 2 `NSTextView` on macOS 27.3 with a 150k-word wrapped manuscript and 2,000 custom-attribute annotations, against a TextKit 1 view with the same content. Measure scroll frame time, memory and time to jump to the end. Did WWDC26 change TextKit 2?
37. **[P1]** Draw margin annotation views in a sibling overlay positioned from `NSTextLayoutFragment` frames. Do they stay in sync during live resize, typewriter overscroll and focus-mode rendering attributes? Does `setRenderingAttributes` work on macOS 27?
38. **[P2]** How do Obsidian (and Syncthing or iCloud) treat a dot-prefixed `.marginalia/` folder inside a vault: ignored, indexed, synced?
39. **[P2]** Do SwiftGitX and swift-libgit2 build cleanly under Swift 6.4 strict concurrency with SwiftPM and CLT only? Is a content-addressed snapshot store simpler for the sandboxed case?
40. **[P2]** Are `notarytool` and `stapler` present with only Command Line Tools installed on macOS 27.3? What is the minimal script for Developer ID signing with hardened runtime and notarization of a SwiftPM-assembled `.app` that bundles a Python sidecar?
