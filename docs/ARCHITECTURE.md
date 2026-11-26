# Architecture — v0.1 (draft, 2026-11-26)

Design only. Basis: [research/01-sweep-report.md](../research/01-sweep-report.md) and [DECISIONS.md](../DECISIONS.md).

## Key point about Xcode

**Xcode is not needed for v0, and possibly never.** Only one thing needs it: running MLX *inside* the Swift app, because the Metal shaders must be compiled. Everything else builds with the Command Line Tools already on this Mac. The app is built with `swift build`, and a small script assembles it into a `.app` bundle and signs it. The model runs in a separate local **Python helper**; its pip package ships pre-compiled shaders. If Xcode arrives later, the helper can be replaced by in-process MLX behind the same interface. The writing app itself doesn't change.

## Components

```mermaid
flowchart LR
  subgraph App["Marginalia.app (Swift, SwiftUI + AppKit)"]
    ED["Editor<br/>NSTextView · TextKit 2"]
    LINT["Rule checks (R)<br/>instant, in-app"]
    VAL["Validator V1–V8 / C1–C4"]
    CARD["Margin marks + cards"]
    SB["Storyboard / Argument map"]
    DB[("GRDB SQLite<br/>.marginalia/app.sqlite")]
    PD[("PD corpus<br/>corpus.sqlite")]
  end
  subgraph Helper["Local helper (Python, localhost only)"]
    LLM["MLX model<br/>Qwen3.5-4B 4-bit<br/>schema-constrained"]
    PARSE["spaCy parser (P checks)"]
    BNLP["BookNLP (characters)"]
    NLI["MiniCheck (quote ⇒ claim)"]
  end
  FILES[("Your Markdown files<br/>1 per chapter/scene")]
  GIT[(".marginalia/snapshots<br/>git")]
  NIGHT["LaunchAgent<br/>overnight job"]

  FILES <--> ED
  ED --> LINT --> CARD
  ED -- "sentences at breakpoint" --> LLM --> VAL --> CARD
  ED --> PARSE --> CARD
  VAL -- "rejections" --> DB
  CARD -- "exemplar lookup" --> PD
  NIGHT --> GIT
  NIGHT --> BNLP --> LLM
  LLM -- "cited attributes" --> NLI --> VAL --> DB --> SB
```

### App (Swift)
- **Shell:** SwiftUI windows, sidebar, settings, and panels.
- **Editor:** AppKit `NSTextView` on TextKit 2, wrapped for SwiftUI. Edits only one chapter or scene file at a time. Flags are stored as a custom text attribute, so they move with edits. Margin marks are a sibling overlay view positioned from the line frames. Highlights are drawn with a custom layout fragment. A switch to the older TextKit 1 is planned for any single file that gets very large.
- **Rule checks:** phrase lists, regex, and sentence statistics run in-process on every pause (fast, no helper needed).
- **Validator:** pure Swift. It is the gatekeeper for everything the helper returns. Because the helper is treated as untrusted, the no-composition rule holds no matter what the model does.
- **Data:** GRDB SQLite holds annotations, the habit profile, cited notes, the rejection log, and the job queue. Annotations are anchored by *quote + surrounding context*, not raw offsets, so they survive edits made in Obsidian.
- **PD corpus:** a read-only SQLite file containing passages, metadata, style features, a keyword index (FTS5), and small vectors.

### Helper (Python, bundled later; v0 runs from a venv)
- A tiny local server reachable only from this Mac (Unix socket, or 127.0.0.1 with a random token).
- Endpoints: `edit` (sentences → Shape 1 JSON), `parse` (sentences → dependency info), `characters` (scene text → BookNLP output), `attributes` (scene → Shape 2 JSON), `entail` (quote, claim → yes/no/score).
- Structured output comes from a constrained-decoding library (llguidance / Outlines / XGrammar). We don't rely on the stock `mlx_lm.server`, because it reportedly ignores JSON-schema requests.
- Prefix cache: system prompt + document context are computed once per document, then reused for each sentence batch.
- It runs only while the app is open, or during the overnight job.

### Swappable "engine" interface
The app talks to one abstract engine: *edit / parse / characters / attributes / entail*. There are three possible implementations:
1. **Python helper.** This is v0.
2. **In-process MLX Swift.** Possible once Xcode is available.
3. **Apple Foundation Models.** A zero-download fallback, if it runs on M1 (unconfirmed).

The validator sits above all three.

## Data flow: a Review pass
1. You finish a paragraph (or press ⌘;).
2. Rule checks run instantly and their marks appear.
3. The paragraph's sentences, in batches of 3–5, go to the helper with the cached document prefix.
4. JSON comes back, goes through V1–V8, and the survivors are ranked by the habit profile and the loudness cap. They then appear as margin marks.
5. Rejections are written to the log. Nothing else happens with them.

## Data flow: overnight
1. The LaunchAgent fires (or the app runs a catch-up at launch) and keeps the Mac awake.
2. A git snapshot is taken of the writing folder, then diffed against last night to get the changed scenes.
3. For each changed scene, checkpointed one at a time:
   - BookNLP extracts characters, coreference, and quotes.
   - The model fills in cited attributes (Shape 2).
   - C1–C4 run: quote exists, NLI supports it, vocabulary is closed, locked entries stay untouched.
   - Results are written to the database.
4. Storyboard tiles are recomposited from the attributes, and the morning change list is written.
5. The job pauses on battery or high thermal state, and resumes on the next run.

## Storage layout

```
MyNovel/                      ← you choose; Obsidian-compatible
  01-arrival.md
  02-the-mill.md
  …
  .marginalia/
    app.sqlite                ← annotations, habits, notes, rejection log
    snapshots/                ← private git repo of the .md files
    sprites/                  ← composited tiles (cache, rebuildable)
~/Library/Application Support/Marginalia/
  corpus.sqlite               ← public-domain library (shared by all projects)
  models/                     ← model weights (or a symlink to ExtSSD)
  themes/, workspaces/
```

## UI workspace

```
┌──────────┬────────────────────────────────────────┬───┬──────────────┐
│ Binder   │                                        │ M │ Storyboard   │
│          │   Your text, single column,            │ a │  ▢ ▢ ▣ ▢ ▢   │
│ 01 ▸     │   generous margins, soft palette.      │ r │  (author     │
│ 02 ▸ ●   │                                        │ g │   sprite on  │
│ 03 ▸     │   The decision that the committee  ·   │ i │   current)   │
│          │   made after months of review was…     │ n │──────────────│
│          │                                        │   │ Notes /      │
│          │                                        │   │ Characters   │
├──────────┴────────────────────────────────────────┴───┴──────────────┤
│ Drafting ◯ Review ●    quiet ▾                          1,204 words  │
└──────────────────────────────────────────────────────────────────────┘
```

- Every panel can collapse to nothing. ⌘0 hides all panels for a bare page.
- **Theme tokens** (all user-editable): `paper`, `ink`, `ink-muted`, `mark` (margin mark), `mark-hover`, `accent`, `panel`, `rule`. There is deliberately no `error` / red token.
- Presets: *Linen* (warm light), *Slate* (soft dark), *Sepia*, *High-contrast* (accessibility), and *Custom*.
- Typography: any installed font. Separate settings for editor and UI font, size, line height, column width (in characters), and paragraph spacing.
- Motion: none by default. The author sprite moves only when you change scenes. Every animation respects "Reduce motion."
- **Workspaces:** saved layouts (panel visibility, theme, mode, loudness), switchable with a keystroke.

## Build path without Xcode (for later, when coding starts)
- `swift build -c release` builds the app binary.
- `scripts/bundle.sh` assembles `Marginalia.app` (Info.plist, resources) and signs it ad-hoc with `codesign`.
- The Python helper is a uv venv for v0, and is bundled later.
- Open question: whether notarization tools ship with Command Line Tools only (sweep Q40). Not needed for running on your own Mac.

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-11-26 | First architecture + UI from the sweep |
