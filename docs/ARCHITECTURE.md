# Architecture — v0.2 (draft, 2026-11-26)

Design only. Basis: [research/01-sweep-report.md](../research/01-sweep-report.md) and [DECISIONS.md](../DECISIONS.md).

## Rule: Swift-native, no Python

Everything is Swift. That covers the app, the analysis engine, the overnight job, and the build tools (corpus builder, sprite compositor, test harness). No Python runtime is shipped, and none is needed to develop it.

**What this Mac can build today, with Command Line Tools only:**
- SwiftUI / AppKit (app shell + editor)
- **FoundationModels**: Apple's on-device ~3B model with guided structured output (`@Generable`). The SDK is present, Apple Intelligence is opted in, and there's no Metal compile step.
- **NaturalLanguage**: tokenizing, sentences, part-of-speech tags, lemmas, names (NER), and sentence embeddings (`NLContextualEmbedding`)
- **Core ML**: runs pre-converted models
- SQLite (GRDB), and git via libgit2 or a small content-addressed store

**UPDATE 2026-11-26: MLX Swift is PROVEN to work with CLT only. See research/06-mlx-no-xcode-probe.md (one-line exclude patch + prebuilt mlx.metallib). It is now the main engine.** Original note: **What needs one extra step:** **MLX Swift** (to run Qwen3.5-4B or another open model in-process). Its GPU shaders must be compiled once. Two routes:
- (a) Download Xcode free as a `.xip` from developer.apple.com (no App Store purchase), and build with `xcodebuild`.
- (b) Untested: use the prebuilt `mlx.metallib` shader file from the official MLX release package. It's just a binary file; nothing in Python runs.

## The engine: two interchangeable back ends

The app talks to one Swift protocol, `Engine`, with six calls: **edit, attributes, entail, classify, embed, analyze** (analyze = essay Lead Analyst; edit includes the V9 same-sense judge). **The engine picks a model per call** (research/13): `analyze` uses Gemma 4 E4B, loaded on demand from ExtSSD; every other call uses Qwen3.5-4B. The validator sits above it, so the no-composition rule holds no matter which back end runs.

| Back end | What it is | Needs | Role |
|---|---|---|---|
| **A. FoundationModels** | Apple's on-device model, `@Generable` schema-guaranteed output | nothing extra (if supported on M1 Pro: check first) | **v0 default** |
| **B. MLX Swift** (mlx-swift-lm) | Qwen3.5-4B 4-bit, `MLXGuidedGeneration` (JSON Schema), prefix cache | metallib (Xcode `.xip` or prebuilt file) | upgrade: better model choice, longer context, LoRA adapters trained in Swift |

**Probe results (research/03-foundationmodels-probe.md):** A works on this Mac (≈1.3 s warm). Its `@Generable` macros need Xcode, so A uses runtime `DynamicGenerationSchema`. Its structured mode's safety filter blocks dark fiction, so for fiction A runs in **plain-text permissive mode with a lenient JSON parser**. Its edit quality is weak, so **B is the intended main editor** and A is the fallback.

Back end A's other known limit: about a **4,096-token context per session** (secondary sources). That's fine for 1–5 sentences plus a short context summary. It is tight for whole-scene attribute extraction, which overnight therefore does in small windows.

## Replacing the Python pieces

| Was (Python) | Now (Swift-native) | Trade-off |
|---|---|---|
| spaCy dependency parse (H1, H2, H11, H12) | **NaturalLanguage POS + lemma** heuristics: find the main verb after the sentence-initial noun phrase; passive = form of *be* + past participle (with an agent check for "by …"); nominalization = lemma suffix list **plus** a known-verb check (cuts false hits like "station"). The **LLM confirms** borderline cases. | Less precise than a full parse. H1/H2 become "likely" flags, and their default thresholds get set from the gold set. Upgrade path: a Core ML dependency parser, if a pre-converted one exists (research Q). |
| ERRANT edit re-diff (V6) | **Swift token aligner**: Levenshtein over NL tokens with lemma matching, which yields insert/delete/replace spans | Simple and fully under our control. Edit typing comes from our own HABITS categories, not ERRANT's grammar types. |
| BookNLP (characters, coreference) | **NaturalLanguage NER** (`personalName`) + alias grouping (surname/first-name/title rules, the author's own merges) + **conservative attribution**: a trait is cited only from a quote that **names** the character, or from a scene where only one character is present. Pronoun-only quotes are left out. | Fewer traits extracted, but no wrong-character traits. That matches the "never invent" rule better than BookNLP's 79% coreference. Coreference stays off until a Swift-runnable model is validated. |
| MiniCheck (quote ⇒ claim) | **Engine `entail`** call: a guided yes/no/unclear judgment by the on-device model, plus the exact-quote check C1. Upgrade: a small NLI model in Core ML or MLX Swift. | LLM-as-judge is less proven than MiniCheck. Mitigated by the closed vocabulary (C3) and the author lock (C4). Unclear results are dropped. |
| PD corpus build scripts | **Swift CLI** (`marginalia-corpus`): fetch Standard Ebooks files, strip markup, apply the date filter, compute style features, build FTS5 + vectors | none |
| Embeddings | **NLContextualEmbedding** (built into the OS) or MLX Swift embedders later | only used as a tie-break anyway |
| LoRA training (essay labels) | **mlx-swift LoRA** (Swift example exists in mlx-swift-examples), back end B only | essay Tier-B labels wait for back end B |

## Components

```mermaid
flowchart LR
  subgraph App["Marginalia.app — all Swift"]
    ED["Editor<br/>NSTextView · TextKit 2"]
    NL["NaturalLanguage<br/>tokens · POS · lemmas · names"]
    LINT["Rule + POS checks<br/>instant"]
    ENG{{"Engine protocol"}}
    FM["A: FoundationModels<br/>@Generable"]
    MLX["B: MLX Swift<br/>Qwen3.5-4B (later)"]
    VAL["Validator V1–V8 / C1–C4"]
    CARD["Margin marks + cards"]
    SB["Storyboard / Argument map"]
    DB[("GRDB SQLite<br/>.marginalia/app.sqlite")]
    PD[("PD corpus<br/>corpus.sqlite")]
  end
  FILES[("Your Markdown files")]
  GIT[(".marginalia/snapshots")]
  NIGHT["Overnight agent<br/>(same Swift code, headless)"]

  FILES <--> ED
  ED --> NL --> LINT --> CARD
  ED -- "sentences at breakpoint" --> ENG
  ENG --- FM
  ENG -. "later" .- MLX
  ENG --> VAL --> CARD
  VAL -- "rejections" --> DB
  CARD -- "exemplar lookup" --> PD
  NIGHT --> GIT
  NIGHT --> NL
  NIGHT --> ENG
  DB --> SB
```

### App
- **Editor:** AppKit `NSTextView` on TextKit 2 inside SwiftUI, one chapter or scene file at a time. Flags are a custom attribute, margin marks are an overlay view, and highlights use a custom layout fragment. TextKit 1 is the fallback for a very large single file.
- **Validator:** pure Swift, and it treats every engine output as untrusted.
- **Data:** GRDB SQLite, with annotations anchored by quote + context so they survive Obsidian edits.
- **Writing Tools opt-out** on the editor view.

### Overnight agent
A small headless Swift executable inside the app bundle (`Contents/Helpers/`), registered as a LaunchAgent (`SMAppService`). It shares the app's engine, validator, and database code as a Swift package library, so nothing is duplicated.

## Data flow: a Review pass
1. You finish a paragraph (or press ⌘;).
2. Rule + POS checks run instantly, and their marks appear.
3. Sentences are batched 3–5 per call and sent to `Engine.edit`, along with a short frozen context.
4. Back end A returns a `@Generable` struct. Its shape is guaranteed, but its content isn't trusted.
5. V1–V8 run. Survivors are ranked by the habit profile and the loudness cap, then shown as margin marks. Rejections go to the log.

## Data flow: overnight
1. The LaunchAgent fires (or a catch-up runs at app launch). It keeps the Mac awake while it works.
2. Snapshot the folder and diff it to find the changed scenes.
3. For each changed scene, with a checkpoint after each:
   - NaturalLanguage finds names, and alias grouping assigns them to characters.
   - `Engine.attributes` runs on small windows and returns cite-first Shape 2 output.
   - C1 (exact quote) → `Engine.entail` (C2) → C3 (closed vocabulary) → C4 (author lock).
   - The results are written to the database.
4. Recomposite the sprite tiles and write the morning change list.
5. Pause on battery or high heat, and resume next time.

## Data flow: essay analysis (from the debate project, 2026-11-26)

Runs on request (⌘⇧;) and overnight for changed sections. It never runs while you draft.

1. **Segment:** NaturalLanguage splits paragraphs into sentences. The deterministic checks mark candidate claims (sentences with a finite verb that aren't questions or quotations).
2. **`Engine.analyze`** (PROMPTS Call 6, your Lead Analyst adapted to written text) runs on 1 paragraph plus a short context. It returns claims (type, stance, strength), fallacies (enum + subtype + confidence + **exact words** + one-sentence why), and a hidden logic score.
3. **Validate:**
   - C1: exact words verbatim, with non-breaking spaces folded.
   - C3: every name is in the taxonomy enum.
   - Tier threshold.
   - A second-pass `entail`-style check: "Do these exact words, read in context, commit this fallacy?" If it doesn't come back yes, the verdict is dropped.
   - Dropped verdicts are logged with their reason.
4. **Definitions:** the app attaches the definition from its fixed table (PD-quoted or our own CC0 text).
5. **Contradiction finder:**
   - Every accepted claim is embedded with `NLContextualEmbedding` and stored in `app.sqlite`. A plain vector table with brute-force cosine search is enough at personal scale; no Pinecone.
   - When you select a claim, the app takes the top-k nearest claims from your own documents and runs a guided "contradicts? direct / partial / contextual / no" check on each.
6. **Metrics:** every count from steps 2–5 is written to the `metrics` table (SPEC §3.5), including the hidden scores.

## Storage layout (unchanged from v0.1)

```
MyNovel/                      ← you choose; Obsidian-compatible
  01-arrival.md …
  .marginalia/
    app.sqlite                ← annotations, habits, notes, rejection log, claim vectors, metrics (Phase 2 recap)
    snapshots/                ← private snapshot history
    sprites/                  ← composited tiles (cache)
~/Library/Application Support/Marginalia/
  corpus.sqlite               ← public-domain library
  models/                     ← MLX weights later (or symlink to ExtSSD)
  themes/, workspaces/
```

## UI workspace

See the live mockup (link in [README](../README.md)) and v0.1 notes: theme tokens `paper / ink / ink-muted / mark / mark-soft / panel / rule`, with no red token; presets Linen, Slate, Sepia, High contrast; every panel collapsible; saved workspaces; no motion by default.

## Build path (Command Line Tools only)
- `swift build -c release` builds the app, the overnight agent, and the corpus CLI.
- `scripts/bundle.sh` assembles `Marginalia.app`, embeds the agent, and signs it ad-hoc.
- Back end B adds the metallib (Xcode `.xip` route, or the prebuilt file).

## Change log
| Version | Date | Change |
|---|---|---|
| 0.3 | 2026-11-26 | Essay analysis flow from the debate project (analyze call, verdict validation, local contradiction finder, metrics table). MLX is the main engine (research/06–12). |
| 0.2 | 2026-11-26 | **Swift-native, no Python.** FoundationModels is the v0 engine and MLX Swift the upgrade. Python pieces replaced with NaturalLanguage / Swift equivalents, and trade-offs listed. |
| 0.1 | 2026-11-26 | First architecture (Python helper) |
