# Deep-Research Sweep v1: A Local, Non-Composing Beta-Reader/Line-Editor for macOS (M1 Pro, 16 GB)

**Bottom line:** The design works on an M1 Pro with 16 GB. The safe default is a 4B-class Apache-2.0 model (Qwen3.5-4B or Gemma 4 E4B) running in-process through mlx-swift-lm, which now ships grammar-constrained decoding and KV-cache forking. Measured on M1 Pro 16 GB hardware, it decodes at about 45–54 tokens/s. The no-composition rule cannot be left to the prompt: it has to be enforced by a deterministic edit-distance and entity validator after generation, because peer-reviewed work in 2025–2026 keeps finding that LLMs over-correct and even insert words when told to copy text verbatim.

## TL;DR
- **Stack:** Use mlx-swift-lm (MLXLLM, MLXLMCommon and the new MLXGuidedGeneration) inside the SwiftUI app.
  - Default to a 4-bit Qwen3.5-4B or Gemma 4 E4B, both Apache 2.0. Keep a 9B as an opt-in "deep pass" at roughly 22–31 tok/s.
  - You need full Xcode, because command-line SwiftPM cannot compile MLX's Metal shaders.
  - Apple's Foundation Models framework is a useful second backend for typed `@Generable` output, but its on-device context is 4,096 tokens per session, according to an Apple engineer on the Apple Developer Forums.
- **No composition:** Send the model a span, get back a constrained JSON list of replacement options, then reject any option that fails these checks:
  - an ERRANT-style edit-ratio or length budget;
  - a "no new named entities, numbers or content lemmas" check;
  - a semantic-similarity floor.
  - Prefer deterministic rules (nominalizations, stacked hedges, agentless passives, sentence length) over the model wherever possible, and show feedback at a pause or on request rather than live.
- **Legal and assets:** Strip Project Gutenberg headers and footers, or prefer Standard Ebooks (CC0). In the US, works published in 1930 or earlier are public domain as of 2026.
  - Use Kenney's CC0 modular characters as the sprite base.
  - Avoid CC-BY-SA- and GPL-only LPC parts in a Mac App Store build: LPC's own README warns that DRM platforms conflict with CC-BY-SA, and only the OGA-BY license allows DRM.

---

## A. On-device models and MLX on 16 GB Apple Silicon

### A1. Best open-weight instruction models for line-level editing judgment, and their licenses

**Candidates for 2026 (all Apache 2.0):**

| Model | Released | License | Size class | Why consider |
|---|---|---|---|---|
| Qwen3.5-4B | 2 Mar 2026 | Apache 2.0 | 4B dense, 262K context | Strong multilingual and general knowledge; widely benchmarked on M1 Pro |
| Qwen3.5-9B | 2 Mar 2026 | Apache 2.0 | 9B dense | Best quality that still fits 16 GB at 4-bit; slower |
| Gemma 4 E4B (-it) | 2 Apr 2026 | Apache 2.0 | ~4.5B effective, 128K context | Native system role; good fit for terse instruction-following |
| Gemma 4 E2B | 2 Apr 2026 | Apache 2.0 | ~2.3B effective | Fast tier for the overnight batch or for classification |
| Qwen3.5-2B / 0.8B | 2 Mar 2026 | Apache 2.0 | tiny | Routing and classification only, not editing judgment |

**Licenses:**
- The Qwen3.5 small models (0.8B, 2B, 4B, 9B) were released under Apache 2.0, with weights on Hugging Face and ModelScope.
- The Gemma 4 model cards say "License: Apache 2.0", a change from the custom Gemma Terms of Use that covered Gemma 3 and earlier.
- One related Qwen model is different: the Qwen3.8 Flash-Next preview is reported to use the Qwen Community License, so check each card.

**Main gap: no benchmark measures line-editing judgment.** I found no public benchmark that scores small models on tone, concision, hedging or clarity judgment in particular. The closest evidence comes from grammatical error correction (GEC) research:
- A 2026 paper on edit-level majority voting reports Qwen3-8B beating GECToR (bert-base-cased) on CWEB-G, at F0.5 42.9 vs 40.8.
- That means an 8B-class model is competitive with dedicated tagging models only when its over-correction is controlled.

**Other model notes:**
- One single-run MetriLLM result for qwen3.5:4b on an M1 Pro rates "Structured Output: Weak". That supports making constrained decoding mandatory rather than optional.
- Qwen3.5 has a thinking mode, which costs latency. In the same MetriLLM run, about 727 of 1,429 generated tokens were estimated thinking tokens. Disable thinking for per-span calls.

**Recommendation:** Ship Qwen3.5-4B (4-bit MLX) as the default and Gemma 4 E4B as the A/B alternative. Offer Qwen3.5-9B 4-bit as an opt-in "deep pass". Before committing, build a 200–500-item in-house evaluation set: flagged span ? acceptable minimal replacements, plus "should not change" controls.

**Confidence:** Medium. Licenses and sizes come from primary model cards, but quality rankings for editing judgment specifically are unmeasured.

**Open questions:**
- How do Qwen3.5-4B, Gemma 4 E4B and Qwen3.5-9B compare on a hedging/concision/tone span-rewrite benchmark that also measures over-edit rate?
- Does mlx-community's 4-bit vs 8-bit quantization measurably change editing judgment at 4B?

### A2. Realistic latency and throughput on an M1 Pro with 16 GB

**Figures measured on M1 Pro 16 GB hardware** (not extrapolated):

| Model (4-bit, MLX unless noted) | Decode tok/s | Prefill tok/s | Peak memory | Source and date |
|---|---|---|---|---|
| Qwen3.5-4B | 54.2 at 1K context; 51.0 at 4K | ~294–295 | 4.0–4.2 GB | oMLX benchmark, M1 Pro 16c GPU, 9 Mar 2026 |
| Qwen3.5-4B | 46.4 (mlx-lm); 85.5 (Kapitsa engine) | 289–308 (mlx-lm) | ~4.4 GB | Kapitsa PR #75, M1 Pro 16 GB |
| Qwen3.5-4B | 42.2; TTFT 4.4 s (thinking on) | — | 3.8 GB | MetriLLM, M1 Pro 16 GB, 25 Aug 2026 |
| Qwen3-VL-8B-Instruct | 31.6 at 1K; 22.6 at 8K | 145–158 | 6.2–7.2 GB | oMLX, M1 Pro 16c, 9 Mar 2026 |
| Qwen3.5-9B | ~30 (MLX); ~15 (llama.cpp) | — | — | siliconscore.com aggregator (secondary; original source not verified) |
| Qwen3-8B Q4_K_M (llama.cpp) | 25.4 | 253.4 | — | Macfax; **M1 Pro 32 GB** (memory capacity differs, bandwidth is the same) |

**What the figures mean for a per-sentence editing call:**
- **Prefill dominates without a cache.** A 4K-token document context at about 295 tok/s takes about 14 s, which matches oMLX's measured 13,875 ms time-to-first-token at 4K.
- **With a reused prefix it is fast.** Prefilling about 100 new tokens (instructions plus span) takes about 0.3 s. Decoding about 60 output tokens takes about 1.2 s at 4B and about 2.4 s at 8–9B. Kapitsa reports cached follow-up TTFT of 0.11–0.15 s at 4B.

**Memory budget alongside a SwiftUI app.** At 4-bit:
- A 4B model's footprint is about 4–4.5 GB.
- An 8–9B model peaks at about 6–7 GB at 8K context.
- On 16 GB with Xcode, Safari and the app running, 9B is feasible but leaves little headroom. Keep context at 8K or below and quantize the KV cache if needed (mlx-swift-lm has a `QuantizedKVCache`).
- I did not verify the macOS default limit on GPU-wired memory in this sweep. Measure `MLX.GPU` memory and set a cache limit.

**Recommendation:** Budget for under 2 s to the first suggestion at 4B with a warm prefix cache, and about 3–4 s at 9B. Never re-prefill the document per sentence.

**Confidence:** Medium-high for 4B (several independent M1 Pro 16 GB measurements). Medium for 9B (one aggregator figure plus 8B measurements).

**Open questions:**
- What are p50/p95 time-to-first-token and tok/s for Qwen3.5-4B and 9B in mlx-swift-lm (not mlx-lm Python) on an M1 Pro 16 GB, with a TextKit 2 editor actively scrolling and the machine thermally soaked after 30 minutes?

### A3. State of mlx-swift / mlx-swift-lm, build requirements, and alternatives

**The libraries have moved.** MLXLMCommon, MLXLLM, MLXVLM and MLXEmbedders left mlx-swift-examples for a new library-only repo, **ml-explore/mlx-swift-lm**. Old URLs and tags still resolve, but "going forward all updates to these libraries will be done in the other repository."
- The project is active in 2026. Release 3.33.0 includes ChatSession KV-cache reuse, `fork(history:)`, cache memory reporting, and prefill over a quantized KV cache through the fused SDPA kernel.
- It now includes **MLXGuidedGeneration** (JSON Schema or EBNF) and **MLXFoundationModels**. The latter lets an MLX model sit behind Apple's `LanguageModelSession` API on macOS 27 and later.

**Command Line Tools alone are not enough.** The mlx-swift README says "SwiftPM (command line) cannot build the Metal shaders so the ultimate build has to be done via Xcode." It adds that `xcodebuild` can do command-line builds.
- `xcodebuild` and the Metal compiler ship with full Xcode, not with the standalone Command Line Tools.
- Community docs point to checking `xcodebuild -showComponent MetalToolchain`, which suggests the Metal toolchain is a separate Xcode component in current Xcode versions. That detail is inferred, not confirmed from Apple docs.

**Comparison of runtimes:**

| Option | Fit | Pros | Cons |
|---|---|---|---|
| **mlx-swift-lm, in-process** | Best | Native Swift; grammar-constrained decoding; prompt-cache save/fork; any mlx-community model | Needs full Xcode; the API changes quickly (3.x releases); model loads count against app memory |
| **Apple Foundation Models** | Good secondary | No model download; `@Generable` guided generation backed by post-training on Apple's format; adapters supported | ~3B fixed model; on-device context of 4,096 tokens per session, covering input and response (Apple engineer, Apple Developer Forums thread 806542, citing TN3193; `SystemLanguageModel.contextSize` reports it since macOS 26.4); needs Apple Intelligence enabled; adapters must be retrained for each OS model version; Apple steers it away from world-knowledge tasks |
| **llama.cpp (GGUF)** | Viable | Mature GBNF grammars; wide model support | C++ bridging; slower decode than MLX on the same M1 Pro (~15 vs ~30 tok/s for Qwen3.5-9B in one aggregator, unverified) |
| **MLX-Python sidecar** (mlx-lm server) | Prototyping | Fastest access to new models and tools | Ships a Python runtime; IPC; harder sandboxing and notarization; second process memory |

**Recommendation:** Use mlx-swift-lm in-process behind a small `EditorModel` protocol. Add a Foundation Models backend for machines with Apple Intelligence enabled and for the quick "tone check" path. Prototype prompts in mlx-lm Python, but don't ship it.

**Confidence:** High on the build requirement and repo state (primary READMEs and release notes). Medium on the exact Metal toolchain packaging.

**Open questions:**
- Can a notarized, sandboxed app embed mlx-swift-lm with a precompiled `mlx.metallib`, so contributors can build with Command Line Tools plus a prebuilt binary target?
- What is the current macOS 26/27 Foundation Models on-device context limit, per Apple's own documentation?

### A4. Constrained / grammar-guided decoding in Swift MLX

**Now first-party.** The mlx-swift-lm README documents MLXGuidedGeneration as:

> Guided (constrained) generation for MLX. It forces a language model's output to conform to a JSON Schema, an EBNF grammar, or an XGrammar structural tag by masking the token logits at every decoding step, so the result is always structurally valid.

- It runs on macOS 14 and later.
- Compiled grammars are cached.
- Through MLXFoundationModels, passing a `@Generable` type constrains an MLX model's output to that type's schema (macOS 27 and later).

**Options at a glance:**
- **mlx-swift-structured (petrukha-ivan):** a third-party option. It supports JSON Schema, `Grammar.generable(...)`, EBNF and a grammar builder. A fork claims "effectively zero-overhead" plus jump-forwarding over fixed JSON syntax.
- **LogitProcessor:** the hook in `GenerateParameters` for custom finite-state machines.
- **Outlines and llguidance:** I found no maintained Swift-native port of either in this sweep, so they're unverified.
- **Apple's `@Generable`:** works with the on-device model, which was post-trained on Apple's guided-generation format.

**Reliability for small models:**
- Without constraints, small models fail often. The mlx-swift-structured README reports that Gemma3 270M at 4-bit produces output that "almost always contains invalid JSON". A SwiftBruja issue found 4 of 9 unconstrained outputs unusable.
- JSONSchemaBench (arXiv 2501.10868) finds constrained decoding can speed up generation by 50% compared with unconstrained decoding. Its authors (Geng et al., EPFL/Microsoft) tested 10K real-world schemas against 6 frameworks. The best framework supported "twice as many schemas as the worst" (in theoretical coverage, llguidance 7,100 vs XGrammar 5,401), and constrained decoding "consistently improves the performance of downstream tasks up to 4%".
- Constrained decoding guarantees the **form**, not the **content**. A valid `{"options":[...]}` can still contain a rewrite that composes new material, so validation is still needed (see B7).

**Recommendation:** Use MLXGuidedGeneration with a tight schema:
- `options: [ {replacement: string, rationale_code: enum, pattern_id: enum} ]`, with a maxItems of 3 and maxLength roughly equal to 1.3 ? the span length.
- `rationale_code` is an enum of habit IDs (hedge, nominalization and so on), so no free-text "advice" can leak composition.
- `pattern_id` keys into the public-domain exemplar index (D11).

**Confidence:** High that the tooling exists. Medium on schema-feature coverage and its quality impact at 4B.

**Open questions:**
- Does `maxLength`/enum enforcement in MLXGuidedGeneration hurt rewrite quality for Qwen3.5-4B compared with unconstrained output plus a post-hoc parse?
- Which JSON Schema keywords does it support?

### A5. KV cache / prompt cache for repeated short per-sentence calls

**What mlx-swift-lm provides:**
- `savePromptCache` and loading (safetensors with metadata).
- `ChatSession.fork(history:)`, which "copies the cache into a new session" (#641).
- Reporting of the reused cache prefix before prefill (#644), and prompt-cache reuse figures in `GenerateCompletionInfo` (#559).
- Typed cache options: `KVCacheSimple`, `RotatingKVCache`, `QuantizedKVCache`, `ChunkedKVCache`, `MambaCache`.

**Gotcha 1: sliding-window and recurrent layers can't be trimmed back to a shared prefix.** Community forks hit the same wall:
- One fork notes "a wrapped sliding-window cache can't be trimmed, so it rebuilt."
- Another falls back to a fresh cache on "partial match on an untrimmable cache (recurrent or rotating layers)."
- Gemma-family sliding-window attention and Qwen3.5's hybrid architecture both fall into this category. "Trim back to the document prefix after each sentence" is therefore unreliable.
- Fix: prefill the document prefix once, then **copy/fork** it for each call. `fork` exists for exactly this.

**Gotcha 2: attention masks.** Before 3.33.0, all-ones attention masks on text-only prompts caused full rebuilds on some VLMs. Text-only prompts now carry no mask (#700). Pin to 3.33.0 or later.

**Recommendation:** Structure each call as follows:
1. A static prefix: system rules plus the habit catalog plus the document context window (the chapter, or a ±2K-token window).
2. Prefill it once per document revision and persist it with `savePromptCache`, keyed by a content hash.
3. Fork it per span.
4. Invalidate it when the context window's text changes. Hash at paragraph granularity, so edits far from the window don't invalidate it.

**Confidence:** Medium. The APIs are primary, but behavior with Qwen3.5's hybrid layers under fork-per-call is not benchmarked.

**Open questions:**
- With Qwen3.5-4B in mlx-swift-lm 3.33+, what are the fork cost (ms, MB) and the warm time-to-first-token for 4K-prefix plus 100-token-suffix calls?
- Does `QuantizedKVCache` fork correctly?

---

## B. Enforcing the no-composition rule

### B6. Prior art for span-bounded edit suggestions

**Edit formats.** Three established representations all treat a suggestion as an **(offset, length, replacement[], category)** tuple. Note that these format descriptions come from my own background knowledge; I didn't check them against primary docs in this sweep.
- **M2 / ERRANT:** source-sentence token spans, an edit type and the corrected tokens. ERRANT extracts and classifies edits automatically from a source/hypothesis pair.
- **GECToR:** tags each token with operations such as KEEP, DELETE, APPEND_x, REPLACE_x and transformation tags.
- **LaserTagger:** tags KEEP/DELETE with a phrase from a small, fixed added-phrase vocabulary. That bounds what can be inserted.

**Commercial checkers** (also from background knowledge; I didn't verify their APIs here): LanguageTool's public HTTP API returns matches with `offset`, `length`, `replacements[]` and a rule ID. That is exactly the shape needed here.

**Research supporting span-bounded output:**
- 2025–2026 GEC work consistently finds that LLMs **over-correct**. Even with plain instructions they rewrite well-formed spans "with synonym swaps, stylistic polishing, or clause rephrasings that add no actual value" (Findings of EMNLP 2026).
- Proposed fixes include:
  - edit-level majority voting over several samples, which is training-free (arXiv 2605.13624);
  - taxonomy-bounded minimal-edit instructions;
  - error-rate-adapted fine-tuning (BEA 2025);
  - LLM overcorrection followed by a small-model post-correction (PoCO, EMNLP 2025).
- An argument-mining study (arXiv 2603.03095) is a cautionary tale. Fine-tuned 7–8B models told to reproduce input verbatim still "introduce new words, modify existing tokens, or generate short additional sub-sequences." Lowering temperature and tightening prompts "did not fully eliminate the issue." The authors call for "constrained decoding strategies or hybrid extractive-generative approaches."

**Recommendation:**
- Adopt the LanguageTool-style match schema internally: `{range, ruleID, replacements[≤3], exemplarRef}`.
- Never let the model return a whole sentence. It receives the span plus its context and returns only replacements for that span.
- Use edit-level majority voting across 3 samples as a cheap precision boost on the 9B "deep pass".

**Confidence:** High. The research findings are well replicated across 2024–2026.

**Open questions:**
- Does edit-level majority voting with N=3 on a 4B model reduce stylistic over-editing as much as it reduces grammatical over-correction?

### B7. Detecting when a suggestion adds new content

**Validator pipeline.** All of these checks are deterministic and run in under 5 ms per option. They are my own design proposal, combining standard techniques.
1. **Scope check:** the replacement may only touch the flagged span. Re-insert it and diff the full sentence. Any change outside the span means rejection.
2. **Edit budget:** compute word-level Levenshtein or an ERRANT-style alignment.
   - Reject if inserted content tokens exceed max(2, 25% of span tokens).
   - Also reject if the length ratio is outside 0.4–1.3 (concision edits shrink; clarity edits rarely grow).
3. **No new facts:**
   - Run NER, number and date extraction (Apple's NaturalLanguage `NLTagger`) on the span and the replacement. Any proper noun, number, date or quoted string in the replacement but not in the span or nearby context means rejection.
   - Also compare content-word lemma sets. A new noun, verb or adjective lemma that isn't a morphological variant of a span word (nominalization ? verb, for example) or on a small synonym/function allowlist means rejection.
4. **Meaning floor:** embedding cosine similarity between span and replacement of 0.80 or more, computed with the same local embedder used in D11. Calibrate this on the in-house evaluation set. Add an upper bound of about 0.995 so no-op suggestions are rejected.
5. **Optional entailment check:** a small NLI or bidirectional-entailment judgment, where the replacement must entail the original and the original must entail the replacement. Run it only on the 9B pass; I haven't verified its on-device cost.

**Research on minimal-edit constraints:** The minimal-edit GEC literature uses ERRANT F0.5, which penalizes unnecessary edits, as its operational definition of "minimal". The 2026 Findings paper found that larger prompt batches "heavily discourage over-correction" but leave more errors uncorrected. That is a precision/recall knob the app could expose as an "editing strictness" setting.

**Recommendation:** Ship the validator as the true enforcement layer. Log every rejection with its reason code for evaluation, and show the user only options that pass.

**Confidence:** Medium. Each component is standard, but the thresholds are uncalibrated for stylistic (rather than grammatical) edits.

**Open questions:**
- What thresholds for length ratio, new-lemma count and cosine similarity separate legitimate concision or clarity rewrites from composition, on a labeled set of about 500 stylistic edits?

---

## C. Writing-clarity science (the "engrained habits")

### C8. Evidence-backed catalogs of habits, and what can be caught deterministically

**Sources.** I did not re-verify these canonical texts against primary copies in this sweep, so the summaries below are from background knowledge.
- **Joseph Williams' *Style: Lessons in Clarity and Grace*** frames clarity as characters as subjects and actions as verbs. It treats nominalizations, long openings before the subject and buried main clauses as the core faults, and adds lessons on concision (redundant pairs, hedges and intensifiers, metadiscourse/throat-clearing).
- **Steven Pinker's *The Sense of Style*** covers the "curse of knowledge", zombie nouns, compulsive hedging, metadiscourse, and agentless passives when they hide responsibility. He also defends the passive when it keeps the topic in subject position.
- Plain-language guidance (for example US federal plain-language guidelines) and readability research cover sentence length, active voice and everyday words.

**Detection matrix:**

| Habit | Deterministic? | Method |
|---|---|---|
| Nominalization ("make a decision") | Mostly | Suffix list (-tion, -ment, -ance, -ity) plus a light-verb pattern ("make/give/conduct + NOM"); NLTagger lemma and POS tags |
| Stacked hedges / qualifiers | Yes | Lexicon (perhaps, somewhat, arguably, it seems, may possibly); flag 2+ within one clause |
| Throat-clearing / metadiscourse | Mostly | Sentence-initial patterns ("It is important to note that", "In this essay I will") |
| Passive voice | Detect yes; judge no | "be" + past participle; agentless if there's no "by" phrase |
| Passive **that hides the actor** | Needs a model | Whether the hidden actor matters is a judgment call |
| Sentence sprawl | Yes, as a signal | Word count of 35+ and clause count via punctuation and conjunctions |
| Buried main clause / long subject | Partly | Token distance before the main verb (needs a dependency parse); a model confirms |
| Tone mismatch, unnecessary hedging *in context* | Needs a model | Depends on genre and intent |

**Recommendation:**
- Implement deterministic detectors as the flagger, with fast, explainable rules.
- Use the LLM only to (a) adjudicate ambiguous flags, such as whether a passive hides a responsible actor, and (b) propose span replacements.
- Readability formulas should be shown as metrics, not as flags.

**Confidence:** Medium. The catalog is well established; I didn't verify primary text in this sweep.

**Open questions:**
- What precision do lexicon/POS detectors for nominalization and agentless passives reach on literary fiction compared with essays?
- What does experimental evidence (not style manuals) say about which habits most harm reader comprehension?

### C9. Feedback timing and intrusiveness

**Evidence found:**
- **Conijn, van Zaanen & van Waes (2019, EC-TEL; Springer).** In the CyWrite tool they compared no feedback, immediate feedback during drafting and revision, and feedback during revision only.
  - They found "little differences in the amount, size, and duration of revisions" across conditions.
  - But students "felt more disrupted" with immediate feedback (F(1,38) = 25.25, p < .001, ?? = .40). The paper (EC-TEL 2019, LNCS vol. 11722, pp. 577–581) says immediate feedback "was considered significantly more disruptive compared to feedback during the revision stage only."
- **Criterion study** (Lavolette et al. 2015, *Language Learning & Technology*). The study had 32 students: 16 received immediate feedback and 16 delayed. "1159 of the error codes (75%) were correct," and students "responded to the correct error codes 73% of the time." Immediate vs delayed delivery "did not affect their response rates nor their accuracy." Note that "immediate" meant feedback up to 40 minutes after the error.
- **2026 ScienceDirect study** on AI feedback timing in L2 writing. Immediate and combined feedback gave significantly greater short-term gains than delayed feedback.
- **Research Square preprint** (not peer-reviewed) on Gemini feedback.
  - Timing "did not significantly moderate the magnitude of improvement".
  - Immediate feedback was linked to "cognitive overload and uncritical uptake", and delayed feedback to "deeper noticing".

**Reading:** The evidence is mostly from L2 student writers, not fiction or essay authors. Live feedback buys little measurable benefit and costs perceived disruption. For a beta-reader that must not take over the writer's voice, uncritical uptake is a specific risk.

**Neurodivergent writers and compulsive self-editors.** I found **no primary studies** in this sweep, so this is unverified. Treat it as a design hypothesis: a "drafting mode" that hides all marks and a "revision mode" that shows them likely helps writers who self-edit constantly.

**Recommendation:**
- Default to **no live marks while typing**. Run analysis on idle (5 s or more), on paragraph completion, or on explicit request.
- Show marks as quiet margin glyphs that expand on hover.
- Offer a "drafting" toggle that suppresses everything, and a per-habit mute.

**Confidence:** Medium-low. The direction is consistent across studies, but the populations differ from the target users.

**Open questions:**
- What do primary studies (CHI, CSCW, Written Communication) say about interruption cost and flow for experienced writers, and specifically for ADHD and autistic writers, in AI-assisted editing?

---

## D. Public-domain example corpus

### D10. What can be bundled legally

**Project Gutenberg.** PG's permissions page: "you can freely redistribute any eBook, anywhere, any time, with or without the 'Project Gutenberg' trademark included."
- The license page says: "You may still distribute the ebooks if you strip the Project Gutenberg license and all references to Project Gutenberg."
- "Project Gutenberg is a registered trademark, and may not be used if you charge for the eBooks, unless you receive specific permission."
- If you charge for the app, **strip the header, footer and every "Project Gutenberg" reference** from bundled excerpts. Then nothing of PG's trademark license applies.
- PG also says non-US users "must confirm yourself whether an item is free to redistribute where you are."

**Standard Ebooks:**
- Its texts are US public domain.
- Its own contributions (markup, typography, metadata, colophon) are dedicated "to the worldwide public domain via the terms in the CC0 1.0 Universal Public Domain Dedication."
- Its texts are proofread, consistently marked up and modernized-spelling editions, which makes them the cleanest source for excerpting.

**Wikisource** (not verified in this sweep): the source texts are public domain, but wiki-added material (annotations, translations by contributors) is typically CC BY-SA. Use only the original text.

**US cutoff.** Jennifer Jenkins and James Boyle of Duke's Center for the Study of the Public Domain write: "On January 1, 2026, thousands of copyrighted works from 1930 enter the US public domain, along with sound recordings from 1925." Their examples include Faulkner's *As I Lay Dying* and Christie's *The Murder at the Vicarage*; Yale Library confirms the date. Works published in 1931 follow on 1 Jan 2027.
- Pre-1978 unpublished works are life+70 (authors who died in 1955 enter in 2026).

**Outside the US:**
- The EU is generally life+70. In 2026, authors who died in 1955 enter the public domain.
- A 1930 US-PD work by an author who died after 1955 (Faulkner, for example) is still protected in the EU.
- **Translations** carry their own copyright: a 1920s translation of a pre-1900 work is PD only if the translation itself is.

**Recommendation:**
- Bundle a curated corpus restricted to authors who died before 1956, so it is PD in both the US and life+70 jurisdictions. Prefer Standard Ebooks as the source, with PG boilerplate stripped.
- Record per-passage provenance (source, edition, author death year).

**Confidence:** High for the US, Standard Ebooks and PG terms (primary sources). Medium for non-US (jurisdictions vary; life+70 is the safe common denominator).

**Open questions:**
- Do PD texts in the Mac App Store storefronts of the UK, EU, Canada and Australia need any per-territory exclusions if the corpus is restricted to authors who died before 1956?
- Are translations handled correctly?

### D11. Indexing for pattern-exemplar retrieval

**Proposed architecture** (design inference; not benchmarked in this sweep):
- **Tag-first.** Run the same deterministic habit detectors from C8 over the corpus offline. Store passages where a pattern is *handled well*: for example a short, verb-driven sentence where the topic is a nominalization elsewhere, a hedge used once and purposefully, or a passive that preserves the topic. Mark these with a small model offline and spot-check by hand.
- **Hybrid retrieval.** BM25 (SQLite FTS5) for lexical/genre match, plus local embeddings for semantic and stylistic similarity, filtered by `pattern_id`.
  - mlx-swift-lm includes **MLXEmbedders**, so the embedder runs in the same runtime.
- **Size budget** (rough estimate):
  - About 300–1,000 works.
  - Segmented into about 200K–500K passages of 1–3 sentences.
  - At 384–768-dim float16 embeddings that is about 150–750 MB. With int8 or binary quantization, or by indexing only pattern-tagged passages (about 20–50K), it drops to under 100 MB.
  - Text plus FTS5 adds roughly 0.5–1.5? the raw text size.
- **Disk:** aim for under 300 MB shipped, with a larger optional download.

**Recommendation:** Pre-compute all tags and embeddings at build time. Ship a read-only SQLite file with FTS5 and a vector table (sqlite-vec, or a flat int8 matrix with brute-force cosine, which is fine at 50K vectors). At runtime, embed only the user's span.

**Confidence:** Medium-low. This is a sound design but unbenchmarked. I didn't verify which MLX embedding models currently perform best.

**Open questions:**
- Which MLX-available embedding model best retrieves *stylistically* analogous passages (not just topical ones)?

---

## E. Prior art and competitive gaps

### E12. How the tools compare, what writers complain about, and where the gap is

| Tool | AI / data posture (2025–2026) | Local? |
|---|---|---|
| **Grammarly** (now Superhuman) | Generative features; training on user content is **on by default for individual accounts** (Grammarly support article). Business customers are contractually excluded (Customer Business Agreement §5.4, Apr 2025). The "Expert Review" feature, which imitated real authors without consent, prompted a class action on 11 Mar 2026 and was disabled the same day | No |
| **ProWritingAid** | "We never use your data or your writing to train our AI models"; Rephrase and Sparks rewrites; some features use third-party LLMs | No |
| **Hemingway Editor Plus** | AI rewrites ($100/yr, 5,000 sentences/mo); vendor says no training and no storage. Desktop Hemingway 3 ($19.99) is offline and has no AI. An older editor review cited a broad perpetual license, so the terms may have changed | Desktop only, no AI |
| **LanguageTool** | Self-hostable server (`brew install languagetool`), but "without AI-based rules. The AI-based rules are only available in the cloud"; the Mac App Store app can't use a local server | Partly (rules only) |
| **iA Writer** | Style Check is rule-based (not verified here); Authorship marks Human/AI/Reference text; "Don't use it as a ghost writer" | Yes, no LLM |
| **Scrivener** | "Scrivener itself contains no artificial intelligence… nor does it participate in any data scraping" (29 Jan 2025); Apple Writing Tools appear because macOS supplies them | Yes, no LLM |
| **Ulysses** | No own AI; hosts Apple Intelligence; v41 (14 Sep 2026) added Siri AI features | Cloud grammar check (unverified) |
| **Sudowrite** | Generative drafting; Muse model "trained on a curated dataset with 100% informed consent," which critics call unverifiable; no evidence of local or bring-your-own-key support | No |
| **Novelcrafter** | Bring-your-own-key, including **Ollama and LM Studio** local models, but the manuscript lives in the browser app | AI only |
| **Local macOS tools** | WritingTools (open source; Ollama/MLX), apfel (Foundation Models CLI/server), Locally AI, Novelmaker | Yes, but generic rewriters |

**Writer complaints, by theme:**
- **Over-flagging (ProWritingAid):**
  - "it flags words like 'just' and past tense words… so I tied myself in knots trying to fix things unnecessarily" (AbsoluteWrite).
  - "PWA flags up the word 'great' EVERY SINGLE TIME" (PWA community).
- **Voice flattening / coaching tone:**
  - "sucking the You out of your own words" (Tildes).
  - Reedsy says Hemingway's rewrites "smooth out a writer's unique voice."
- **Unwanted AI ghostwriting:**
  - "I'm trying to write creatively, not produce ai slop" (Grammarly review).
  - Grammarly-assisted rephrasing gets flagged by AI detectors.
- **Privacy and consent:** default-on training, the Expert Review lawsuit, and Scrivener users praising it as "one of the last places where you can write without AI trying to elbow its way into your creative process."

**Where the gap is:**
- No tool combines (1) LLM-grade judgment, (2) fully on-device processing of both manuscript and inference, (3) a hard, verifiable guarantee of no generation, and (4) teaching by public-domain exemplar rather than rewriting.
- iA Writer and Scrivener have the privacy and anti-ghostwriting stance but no LLM judgment.
- Grammarly, ProWritingAid and Hemingway Plus have judgment, but in the cloud and with rewrite-first design.
- Novelcrafter and WritingTools can run locally but are generative by design.
- iA's Authorship feature shows that writers value *provenance*. A "every character in this file was typed by you" guarantee, enforced by the B7 validator and the suggestion-acceptance log, is marketable.

**Recommendation:** Position the product as "a beta reader that cannot write for you." Make the guarantees inspectable:
- an exportable acceptance log;
- per-suggestion edit-distance badges;
- an offline-only network entitlement.

**Confidence:** Medium-high. Vendor policies come from primary help pages via the subagent. Complaint evidence is anecdotal, from named forums, not systematic.

**Open questions:**
- How do writers on r/writing and in App Store reviews describe the trade-off between suggestion volume and usefulness, and what flag density (per 1,000 words) do they tolerate?
- Does Grammarly's 2026 Superhuman policy exempt EU/UK users from training? Sources conflict.

---

## F. Fiction: storyboard, sprites, overnight notes

### F13. Narrative information extraction with small LLMs

**Coreference and characters:**
- **BOOKCOREF** (arXiv 2507.12075) shows coreference systems score far better on small windows (82.2 in windowed settings) than at book scale.
- Its pipeline uses an LLM yes/no filter to check whether a mention links to a character, which raised character precision by an average of +5.2 points.

**Quotation attribution:**
- Llama-3-8B scored 90.6 on PDNC 1 vs BookNLP+ at 78.5 (NAACL 2025).
- But that used the gold character list. On an unseen novel the two were close (97.9 vs 98.5).
- Small LLMs do well *when given a character roster*.

**Failure modes:**
- minor characters;
- aliases and nicknames;
- first-person "I";
- long-range coreference across chapters;
- **attribute hallucination** (inventing eye colour or age).
- The argument-mining study's finding that models insert words even when told to copy applies directly.

**Scene segmentation and setting extraction:** I found no small-LLM benchmark in this sweep, so this is unverified.

**Recommendation:**
- Run windowed extraction (about 2K tokens) with constrained JSON output. Every extracted item must carry `{chapter, start, end}` offsets.
- Keep a user-confirmable character roster that later passes condition on.
- Merge entities across windows deterministically: alias table plus string and embedding match.

**Confidence:** Medium for coreference and quotes. Low for scene and setting.

**Open questions:**
- How accurate are 4–9B models at scene-boundary detection and setting extraction on contemporary fiction, compared with literary benchmarks (for example LitBank-derived scene annotations)?

### F14. Pixel-art sprite systems

**Kenney (recommended base):**
- "Modular Characters": 425 assets, "Creative Commons CC0"; credit is "not mandatory."
- CC0 has no attribution, share-alike or DRM issues.

**LPC (Universal LPC Spritesheet Character Generator):**
- Its art is mixed CC0, CC-BY, CC-BY-SA 3.0/4.0, OGA-BY 3.0 and GPL 3.0 (the generator code is GPL-3.0). Per-asset licenses are listed in `CREDITS.csv`.
- The README requires attribution for all non-CC0 assets. Ship either the full `CREDITS.csv` or a composed list for the parts you use.
- It calls CC-BY-SA "the most restrictive license" in the generator.
- Its footnote warns that CC-BY and CC-BY-SA forbid DRM and recommends **CC0 or OGA-BY for Steam/iOS-style DRM platforms**. OGA-BY "removes the DRM clause for precisely this reason."

**Stacking analysis** (my reading; not legal advice):
- Composite sprites built from CC-BY-SA parts are derivatives and must be CC-BY-SA.
- GPL-only art inside an App Store binary risks GPL/App Store conflict. That conflict is widely reported but I didn't verify it in this sweep.
- Mac App Store FairPlay counts as a DRM platform under the README's own guidance.
- Many LPC base assets are multi-licensed (OGA-BY, CC-BY-SA, GPL). Selecting the **OGA-BY** grant avoids the DRM and GPL problems while keeping attribution.

**Rendering choice** (not benchmarked in this sweep): for a storyboard of dozens of static or lightly animated layered sprites, SwiftUI `Canvas` with `.interpolation(.none)` is enough. SpriteKit only pays off for many animated nodes, physics or particles. Either way, composite paper-doll layers into a cached `CGImage` per character state.

**Recommendation:**
- Use Kenney CC0 parts as the base.
- If LPC is needed, import only parts with an OGA-BY or CC0 grant. Generate an in-app credits screen from `CREDITS.csv`.
- Render with SwiftUI `Canvas`.

**Confidence:** High on license texts (primary README and Kenney pages). Medium on the App Store/GPL interaction.

**Open questions:**
- What fraction of LPC body, hair and clothing layers carry an OGA-BY or CC0 grant? Is that enough for a coherent avatar set?

### F15. Overnight batch processing on macOS, and extractive notes

**Scheduling** (background knowledge; not verified against primary docs in this sweep):
- Use a user **LaunchAgent** with `StartCalendarInterval`. launchd runs a missed calendar job once on wake if the Mac was asleep at the scheduled time; it doesn't wake the Mac itself.
- To wake the Mac, `pmset repeat wake MTWRFSU 03:00:00` (needs admin) schedules a wake.
- On Apple Silicon laptops, scheduled wake behavior with the lid closed or on battery is inconsistent. Treat wake as best-effort and fall back to "run on next wake or idle."
- An alternative inside the app is `NSBackgroundActivityScheduler` with a tolerance window.
- Hold a power assertion (`IOPMAssertionCreateWithName`, or `caffeinate -i`) during the job.

**Power and thermal behavior:**
- Check `ProcessInfo.thermalState` and pause at `.serious`.
- Require AC power (via IOKit power-source APIs) for the 9B pass.

**Resumability:**
- Keep a job table in SQLite: (doc_id, chunk_id, stage, status, model_hash, input_hash).
- Process idempotent chunks, so a crash resumes at the next unfinished chunk.

**Extractive notes with citations:**
1. Generate under a schema in which every claim object needs `evidence: [{doc, start, end}]` plus a `quote` field.
2. Verify deterministically that `quote` is an **exact substring** at that offset, or fuzzy-match it at 95% or more and snap the offsets.
3. Run an attribute-grounding check: for each attribute ("Mara: green eyes"), require the attribute's key tokens to appear in the cited span. Optionally add an NLI check that the span entails the claim.
4. Drop or flag any claim that fails.
5. Prefer "quote-first" prompting: extract the quotes, then label them. Never let free-form summarization carry facts.

**Recommendation:** LaunchAgent plus a best-effort pmset wake, a chunked and resumable SQLite job queue, and a quote-must-match validator before any note is saved.

**Confidence:** Medium. The scheduling semantics come from background knowledge, and the validator design is standard.

**Open questions:**
- On Apple Silicon MacBook Pros running macOS 26/27, does `pmset repeat wake` reliably wake a lid-closed machine on AC?
- Does launchd still coalesce missed `StartCalendarInterval` runs?

---

## G. Essays: argument analysis

### G16. Argument mining on essays, and what is reliable on-device

**Datasets:**
- The **Argument-annotated Essays Corpus** (Stab & Gurevych 2017) has 402 persuasive essays with major claim, claim and premise components and support/attack relations, arranged as a tree.
- **LOGIC** (Jin et al., Findings of EMNLP 2022) has 2,449 fallacy examples across 13 types, plus LOGICCLIMATE (1,079–1,109 claims, as reported by different sources).
- IBM Debater datasets were not reviewed in this sweep.

**Component detection is good after fine-tuning:**
- Fine-tuned Llama-3-8B, doing generative joint segmentation and classification on Persuasive Essays, reached macro-F1 **0.8778** against a human upper bound of 0.886 (arXiv 2603.03095, 2026).
- On a merged cross-genre set the best model fell to 0.78.
- Favero et al. (2025) found fine-tuned small LLMs (Qwen2.5-7B, Llama-3.1-8B, Gemma-2-9B) "consistently outperform few-shot prompting."
- **Caveat:** the same paper reports the models hallucinate or alter input words.

**Fallacy detection is weak:**
- On LOGIC, 12 pretrained models scored 8.62–53.31% micro-F1.
- Later work (logical structure trees, NL-to-first-order-logic) improves on this, but fallacy *classification* on real prose stays unreliable, and annotation is subjective (MAFALDA uses multi-label disjunctive annotation).

**What works reliably on-device:**
1. Claim/premise tagging, with a LoRA fine-tune on the essays corpus for a 4B model. This is feasible with mlx-lm LoRA, though not verified here.
2. Support/attack links between adjacent units.
3. Structural *heuristics* surfaced as questions rather than verdicts: "this claim has no premise", "premise far from its claim", "counterargument never rebutted".

**What doesn't:**
- Assertive fallacy labels.
- Toulmin warrants and backing, which are usually implicit.

**Visualization** (not researched in depth): the essays corpus structure is a tree rooted at the major claim, so a tidy-tree layout drawn in SwiftUI `Canvas` works for most essays.

**Recommendation:**
- Ship claim/premise segmentation as extractive tags with offsets, verified by the same substring validator.
- Build the argument map from those tags.
- Present fallacies only as optional "possible weakness — consider" prompts with low-confidence styling, never as labels.

**Confidence:** Medium for component detection (primary paper, but fine-tuned at 8B). High that fallacy detection is unreliable.

**Open questions:**
- How well does a LoRA-tuned Qwen3.5-4B or Gemma 4 E4B do on essays-corpus component detection?
- Does constrained "tag-insertion" decoding, which forbids changes to the input tokens, remove the hallucination failure mode?

---

## H. Writing-app engineering

### H17. Large-document editing in TextKit 2

**Facts:**
- **Viewport-based layout** (WWDC21 "Meet TextKit 2"): TextKit 2 lays out only visible text plus an overscroll region.
- **Opt-in on macOS:** `NSTextView` doesn't auto-upgrade. You opt in by building an `NSTextLayoutManager` and passing its container to `NSTextView(frame:textContainer:)`.
- **Silent downgrade:** "accessing NSTextView.layoutManager … triggers automatic fallback to TextKit 1 compatibility mode", permanently for that view. This also happens through third-party code, so audit dependencies.
- **Scrolling and height estimation:** Marcin Krzy?anowski (Aug 2025, after 4 years with TextKit 2) reports "unstable scrolling, unreliable height estimates, and viewport issues so bad that even Apple's TextEdit suffers from them," because `usageBoundsForTextContainer` shifts as estimates change.
- **Expensive full layout:** `ensureLayout(for:)` over a whole document "can take seconds for large documents" (Apple Developer Forums).
- **Lines and fragments:** a forum report says scrolling "degrades significantly above ~3000 lines." Another project measured that `NSTextLayoutManager` caches at most 2,000 layout fragments.

**Margin marks and inline annotations:**
- Store suggestions as custom attributes on the text storage, or better in a side table keyed by `NSTextRange` and anchored with tracking.
- Draw underlines via a custom `NSTextLayoutFragment` subclass, supplied through the `textLayoutManager(_:textLayoutFragmentFor:in:)` delegate.
- Draw margin glyphs in a separate overlay view, positioned from `enumerateTextLayoutFragments` for the viewport only.
- Avoid `NSTextAttachment` for marks.

**Recommendation:**
- Use one `NSTextView` (TextKit 2) per **chapter or scene**, not per manuscript. That keeps each view well under the 3,000-line and 2,000-fragment pain points.
- Keep annotations out of the attributed string and in a range-tracked side model.
- Wrap it in `NSViewRepresentable`; SwiftUI `TextEditor` is not suitable.

**Confidence:** Medium-high. Apple sessions and forums plus an experienced practitioner report agree.

**Open questions:**
- Do macOS 26/27 fix TextKit 2 height-estimate oscillation? What is the measured scroll performance for 10K-word chapters with 200+ custom-drawn underline ranges on an M1 Pro?

### H18. Storage format and versioning

**Recommendation (design reasoning; not externally benchmarked):** use a **package directory** (`.manuscript` bundle via `FileWrapper`/`ReferenceFileDocument`) containing:
- `chapters/*.md`: plain Markdown, one file per chapter or scene. This is the source of truth: diffable, readable by other tools, and survives the app.
- `project.sqlite`: derived data such as suggestions, the acceptance log, the notes and citations index, the job queue, embeddings and cache keys. All of it can be rebuilt from the Markdown.
- `snapshots/YYYY-MM-DD/`: a daily snapshot. The overnight job writes it, then computes "the day's writing" as a paragraph-level diff against the previous snapshot.
  - Hash paragraphs for stable IDs, so citations survive edits.
  - Store citations as (paragraph_hash, offset) plus a fallback fuzzy anchor.
- Optional: an internal git repository (libgit2) instead of snapshot copies. Snapshots are simpler and cheap for text: a 100K-word novel is about 600 KB per day.

**Why not pure SQLite:** opaque to the user and to sync tools, and riskier for long-term ownership.

**Confidence:** Medium. The pattern is well established (Ulysses, Scrivener-style packages), but I didn't verify primary sources in this sweep.

**Open questions:**
- What is the most robust anchor strategy for keeping note citations valid across heavy revision: paragraph hashes, W3C Web Annotation-style text-quote selectors, or CRDT positions?

---

## Caveats
- **Benchmark provenance.** All A2 throughput figures are from M1 Pro 16 GB machines except the llama.cpp Qwen3-8B row (M1 Pro 32 GB; same bandwidth) and the Qwen3.5-9B row (aggregator, original source unverified). None were measured in mlx-swift specifically or with a UI app under load.
- **Not verified against primary sources in this sweep:** Williams/Pinker specifics; ERRANT, GECToR and LaserTagger formats; launchd/pmset semantics; SpriteKit vs Canvas; Wikisource licensing; the App Store/GPL conflict; iA Style Check internals; Ulysses' grammar backend; neurodivergent-writer research (none found).
- **Apple-confirmed context limit:** the 4,096-token Foundation Models on-device context per session comes from an Apple engineer on the Apple Developer Forums (thread 806542, citing TN3193). Since macOS 26.4, `SystemLanguageModel.contextSize` reports it at runtime.
- **Fast-moving pieces.** mlx-swift-lm went from 3.32 to 3.33 in 2026. Pin versions and re-test cache behavior on every upgrade.

## Consolidated open questions (for the Claude Science prompt)
1. Span-level stylistic rewrite benchmark for Qwen3.5-4B, Gemma 4 E4B and Qwen3.5-9B, scoring quality and over-edit rate.
2. mlx-swift-lm 3.33+ on M1 Pro 16 GB: warm-fork TTFT, fork memory with Qwen3.5's hybrid cache, thermal-soaked throughput beside a live TextKit 2 editor.
3. Validator thresholds calibrated on about 500 labeled stylistic edits.
4. MLXGuidedGeneration: supported JSON Schema keywords, and whether maxLength/enum constraints hurt 4B quality.
5. Interruption cost and flow for experienced and neurodivergent writers under AI-assisted editing.
6. Best MLX embedding model for stylistic exemplar retrieval.
7. Small-LLM scene segmentation and setting extraction on contemporary fiction.
8. Whether LPC's OGA-BY/CC0 subset is enough for an avatar kit and is Mac App Store-safe.
9. pmset wake reliability on lid-closed Apple Silicon laptops (macOS 26/27).
10. LoRA-tuned 4B essay component detection with tag-insertion-constrained decoding.
11. Citation anchors that survive heavy revision.
12. Foundation Models' on-device context window and adapter cadence, per Apple documentation.