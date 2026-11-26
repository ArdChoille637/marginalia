# Deep-research sweep brief — v1

**Status:** v1, run in Claude Code on 2026-11-26 · **Output:** `research/01-sweep-report.md`
**Purpose:** a broad sweep to inform (a) the architecture decisions and (b) a narrower follow-up prompt for Claude Science.

## Iteration log
| Version | Date | Change |
|---|---|---|
| v1 | 2026-11-26 | Initial brief from brainstorm rounds 1–2 |

## Context for the researcher

We are building a native macOS writing app (SwiftUI, fully local inference via Apple MLX) on an **M1 Pro with 16 GB of unified memory**. The model acts as a beta reader and line editor. It is **forbidden from composing**: it may only return self-contained replacement options for a flagged span, plus a reference to a public-domain example that demonstrates the pattern. The app supports fiction (pixel-sprite scene storyboard, character and author avatars) and essays (argument map using debate-analysis functions). An overnight batch job derives cited story notes and character sheets from the day's writing.

Prefer primary sources (official repos and docs, papers, benchmark tables) and dated information from 2025–2026. Flag anything you could not verify.

## Questions

### A. On-device models and MLX on 16 GB Apple Silicon
1. Which open-weight instruction models (roughly 1–9B, MLX 4-bit/8-bit quants on the mlx-community Hugging Face org) are best at **line-level editing judgment**: tone, concision, clarity, hedging? What licenses do they use?
2. What latency and throughput (tokens/s, time-to-first-token) can realistically be expected on an M1 Pro with 16 GB for 3–4B vs 7–9B models, alongside a running SwiftUI app?
3. What is the current state of **mlx-swift / mlx-swift-examples (MLXLLM, MLXLMCommon)** for embedding in a macOS app? Can it build with Command Line Tools alone, or does it need full Xcode (Metal shader compilation)? Compare with Apple's on-device Foundation Models framework, llama.cpp, and running MLX-Python as a sidecar.
4. Is **constrained / grammar-guided decoding** (JSON schema) available in Swift MLX? Cover options such as Outlines-style FSMs, XGrammar, llguidance, and Apple Foundation Models' `@Generable`. How reliable is it for small models?
5. How well does the KV cache / prompt cache hold up for repeated short per-sentence calls over the same document context?

### B. Enforcing the no-composition rule
6. Look at techniques and prior art for **span-bounded edit suggestions**. Examples: Grammarly/LanguageTool edit-span formats, GEC (grammatical error correction) output formats such as M2/ERRANT, and edit-tagging approaches like GECToR or LaserTagger.
7. How can a validator detect when a suggestion **adds new content**? Candidates: length ratios, new proper nouns or entities, semantic-similarity bounds, token-overlap thresholds. Is there research on "minimal edit" constraints?

### C. Writing-clarity science (the "engrained habits")
8. What evidence-backed catalogs of habits that muddle communication exist? Cover hedging, nominalization, stacked qualifiers, passive voice when it hides the actor, throat-clearing, sentence sprawl, and buried main clauses. Sources might include Williams' *Style*, Pinker's *The Sense of Style*, plain-language research, and readability science. Which can be caught **deterministically** and which need a model?
9. What does the research say about **feedback timing and intrusiveness**: immediate vs. delayed feedback, interruption cost, flow state? Include findings relevant to neurodivergent writers and writers who self-edit constantly.

### D. Public-domain example corpus
10. Which sources can be bundled legally? Project Gutenberg's license and trademark terms (strip headers?), Standard Ebooks (CC0 transcriptions), Wikisource, and the US public-domain cutoff as of 2026 (works published in 1930 and earlier). What about non-US PD differences?
11. How should we index it for **pattern-exemplar retrieval**, i.e. finding a passage where an author handles the same pattern well? Options: local embeddings (MLX embedding models), BM25, tagging passages by stylistic feature. What size and disk budget is reasonable?

### E. Prior art / competitive gaps
12. Compare ProWritingAid, Hemingway Editor, Grammarly, LanguageTool, iA Writer's Style Check, Scrivener, Ulysses, Novelcrafter, Sudowrite, and any local-LLM writing tools on macOS. What do writers complain about (coaching tone, over-flagging, AI ghostwriting, privacy)? Where is the gap for a **strictly non-composing, local** editor?

### F. Fiction: storyboard, sprites, overnight notes
13. Look at narrative information extraction from prose: scene segmentation, character and coreference resolution, setting and action extraction. What do small LLMs do here, and what are the accuracy and failure modes?
14. Pixel-art sprite systems: paper-doll / modular character compositing, CC0 or permissive sprite parts kits (e.g. LPC — check its CC-BY-SA/GPL obligations, Kenney CC0), and rendering in SpriteKit vs. SwiftUI Canvas.
15. Overnight batch processing on macOS: launchd scheduling, power and thermal behavior, wake-from-sleep (`pmset` schedule), resumability. Also cover how to keep derived notes **extractive with citations** (every claim linked to a source span) and how to detect hallucinated attributes.

### G. Essays: argument analysis
16. Look at argument mining on essays: claim/premise/evidence detection, Toulmin structure, fallacy detection (accuracy of small LLMs, known datasets such as the LOGIC benchmark, the argument-annotated essays corpus, IBM Debater), and argument-map visualization. What can be done reliably on-device?

### H. Writing-app engineering
17. Large-document editing in TextKit 2 on macOS: performance, inline annotations / margin marks, custom attributes. What are the gotchas?
18. Storage format: plain Markdown files vs. a package vs. SQLite. Cover versioning/snapshots for the overnight diff ("the day's writing").

## Deliverable shape

A report organized by A–H, with a **recommendation** per section, a **confidence level**, and **open questions** that still need narrower research. Those open questions become the Claude Science prompt.
