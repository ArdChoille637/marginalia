# Product spec — v0.3 (draft, 2026-11-26)

Status: **design only, no code.** Sources: [DECISIONS.md](../DECISIONS.md) and [research/01-sweep-report.md](../research/01-sweep-report.md). Change log at the bottom.

## 1. What it is

A native macOS writing app for a writer who edits constantly in their head. It gives **immediate, quiet feedback** from a local model acting as a beta reader and line editor. It **never writes for you.**

## 2. The hard rule (non-negotiable)

> **2026-12-02 — no AI models in the final app** (Michael; [DECISIONS.md](../DECISIONS.md)). The shipped app has no LLMs and no embedding models; only rules, word lists, CMUdict and Apple's built-in `NLTagger`. The "model" wording below describes the current, transitional build. Each model feature is being rebuilt with rules (probed first) or removed, and the hard rule then holds by construction: nothing in the app can compose.

The model may produce exactly one kind of output: **a flag on a span of your text, plus 2–3 replacement options for that span only.** Each option may link to a real public-domain passage that handles the same pattern well.

It may never:
- write new sentences, ideas, names, facts, plot, arguments, or premises
- summarize, outline, brainstorm, or "continue"
- rewrite beyond the flagged span
- comment on you in the writing view (praise, encouragement, scores, goals, streaks). Metrics are logged privately for the Phase 2 monthly recap (§3.5).

**Essay-mode carve-out (2026-11-26):** fallacy verdicts may include a one-sentence explanation of *why your quoted words* fit the fallacy. That sentence is about your text and never goes into your document. Every verdict still needs your exact words (C1).

The rule is enforced in code, not left to the model's good behavior. See [SUGGESTION-CONTRACT.md](SUGGESTION-CONTRACT.md). Every rejected suggestion is logged, so you can audit the rule at any time.

**Derived analysis is allowed only when it is extractive and cited.** This covers story notes, character sheets, the claim inventory, and argument maps. Every entry is a label or attribute that points to a quote from your own text. Nothing is ever paraphrased into new prose.

## 3. Modes

### 3.1 Shared (both modes)
- **Drafting / Review toggle.** Drafting shows no flags at all (default). Review shows flags at natural breakpoints: end of paragraph, a pause of N seconds (you set N), on save, or on request (⌘;).
- **Loudness setting** (only active in Review): *quiet* (top 3 flags per screen) / *normal* (top N, N you set) / *everything*.
- **Margin marks only.** A muted dot or bar in the margin beside the line. Hovering or pressing ⌘' opens a small card: category, one neutral sentence, 2–3 options, and an optional "See it done well" link to a PD passage.
- **One key per action:** accept option 1/2/3, dismiss, "never flag this kind." Dismissals feed the habit profile.
- **Habit profile** (local, invisible): counts which categories you accept, dismiss, or mute, and ranks future flags accordingly. It is never shown as stats. It is viewable and resettable only in Settings → Habits, as a plain list of what's muted or up-weighted.
- **Two analysis layers:** fast deterministic checks (catalog in [HABITS.md](HABITS.md)), then the local model for tone and judgment calls.

### 3.2 Fiction mode
- **Storyboard panel:** one pixel-art tile per scene, in order. Each tile is composited from sprite parts (characters present, setting backdrop, a mood/action pose) based on cited facts extracted from that scene. Anything the text doesn't state shows as a neutral grey "unspecified" part, so the art never implies facts.
- **Character sprites:** one per character, built from the attributes in their cited character sheet.
- **Author avatar:** your own sprite, which you build yourself. It walks along the storyboard to the scene you're writing. It is a progress marker, not a mascot: it never speaks, celebrates, or nudges.
- **Story notes and character sheets:** rebuilt overnight (§3.4). Every line has the form *attribute → quote → location*. Click a quote to jump to it. You can edit and lock any sheet entry, and locked entries are never overwritten.

### 3.3 Essay mode

Carries over the core of your debate project, the "Cloud-Integrated Debate Intelligence Platform" Lead Analyst (Knowledge vault, EKU folder). It's adapted from live transcripts to your written drafts, and runs on this Mac.

- **Claim inventory:** each claim is your exact sentence, never a paraphrase, labeled with:
  - **type:** factual / normative / causal / definitional
  - **stance:** for / against / neutral / deflection
  - **support:** the evidence attached nearby (study / expert / anecdote / statistic), or *none found*.
  
  Facts that can't be checked offline get the Lead Analyst's own label, **factual claim — unverified**. That's a label, not a fallacy.
- **Fallacy verdicts** (your decision 2026-11-26: full Lead Analyst):
  - **Taxonomy:** your three tiers, each with its own confidence threshold. Tier 1 ≥ 0.8, Tier 2 ≥ 0.6, Tier 3 ≥ 0.85, and nothing below 0.5 is ever shown. Tier 2 includes your added entry `hedged-consensus` ("every honest man agrees"; VOCABULARY §E).
  - **The card shows** the fallacy name and subtype, the confidence, the **exact words** (validator C1 must find them verbatim), a one-sentence explanation of why, and a standard definition.
  - **Definitions come from a fixed table in the app, never from the model.** They're quoted from public-domain logic texts where one exists (Whately, *Elements of Logic*, 1826; Jevons, *Elementary Lessons in Logic*, 1870; Mill, *A System of Logic*, 1843). Modern terms (Gish gallop, motte-and-bailey, sealioning, kafkatrapping, whataboutism) get our own short CC0 definitions.
  - **The Lead Analyst's critical rules carry over word for word:**
    - disagreement isn't a fallacy;
    - never invent a fallacy;
    - strong style isn't a fallacy;
    - no flag without the specific words;
    - equal rigor for every position.
  - Each verdict also gets a second-pass check (§ PROMPTS Call 6) before it's shown.
- **Contradiction finder** (was the Cross-Examination tool): select a claim, and see every place in **your own** documents where you said something that conflicts with it, graded direct / partial / contextual. Pinecone becomes local embeddings (`NLContextualEmbedding`) in the project database, plus an engine `entail`-style "contradicts?" check. Nothing leaves the Mac.
- **Argument map:** a collapsible tree (Kialo-style), with an optional node-link view.
  - Each node points to your sentence and never paraphrases it.
  - Roles follow Toulmin (claim, grounds, warrant, backing, qualifier, rebuttal), from your project's philosophy track.
  - Links the model is unsure of go in an "unlinked" tray rather than being guessed.
  - The map is saved as Argdown.
- **Coverage notes:** "no counterargument found", "counterargument with no response found", "claim with no support found". These are observations, never instructions.
- **Scores** (logic score 0–100 per section, claim strength 1–10, the stance balance that was the "who's winning" heatmap) are **computed and logged but hidden by default** (§3.5). They never appear in the margin.
- **Not carried over:**
  - live streaming / RTMP / WebRTC ingestion;
  - transcription and diarization;
  - paralinguistic analysis (tone, interruptions);
  - visual and biometric analysis (micro-expressions);
  - live fact-check databases (cloud);
  - the scrolling Fallacy Ticker, which becomes margin marks.

### 3.4 Overnight processing
- At a time you choose (default 02:00), plus a catch-up run when you next open the app if the night was missed.
- Scope: only scenes or sections that changed since the last nightly snapshot.
- Outputs: updated story notes, character sheets, and storyboard tiles (fiction), or the claim inventory and map (essay). Plus a short **morning change list**: what was added or changed in the notes, with links. It is a change log, not a report card.
- Each run is checkpointed scene by scene. It pauses if the Mac gets hot or switches to battery, and resumes the next night.


### 3.5 Metrics log (gamification is Phase 2)

Your decision, 2026-11-26: scores are off by default, but the app **logs many metrics** so that a **monthly** session recap with game elements can be built in Phase 2. v1 only records; nothing is shown in the writing view.

- **Writing:** words added/removed per session, sessions per day, time in Drafting vs Review.
- **Line editing:** flags shown / accepted (which option) / dismissed / muted, per habit; `keep` and `note_only` rates; V1–V9 rejections.
- **Essay:** claims by type and stance, support coverage, fallacy verdicts by tier and name, contradictions found and resolved, logic score per section, claim strength.
- **Fiction:** scenes added, characters and cited facts added, storyboard tiles.

All of it stays local in `.marginalia/app.sqlite` (a `metrics` table), can be exported as CSV, and can be wiped in Settings. The Phase 2 recap design is open; see §7.

## 4. Workspace and look

The full detail is in the UI section of [ARCHITECTURE.md](ARCHITECTURE.md#ui-workspace). In brief:
- **Calm defaults:** soft low-contrast palette, generous margins, no badges, no blinking, no red, no sounds.
- **Everything customizable:** theme (light/dark/sepia/custom colors), font, size, line height, column width, margins, typewriter scrolling, focus mode (dim everything except the current sentence or paragraph), and panel layout. Panels: binder, margin, storyboard/map, notes. Each can be docked, collapsed, or hidden. Workspaces can be saved and named ("Drafting", "Review", "Night-before-deadline").
- **Writing Tools opt-out:** Apple's system AI writing tools are disabled inside the editor, so nothing composes text, not even the OS.

## 5. Storage and privacy

- Your writing is **plain Markdown**, one file per chapter or scene, in a folder you choose. It's compatible with Obsidian.
- App data (annotations, habit profile, notes, rejection log) lives in a hidden `.marginalia/` folder beside your files. It's a SQLite database.
- Nightly snapshot history is kept in a private local git repo inside `.marginalia/`.
- **Nothing leaves the Mac.** No accounts, no telemetry, no cloud model. FoundationModels runs only on-device, never Private Cloud Compute.
- **All Swift.** No Python anywhere, in the app or in its tooling.

## 6. Non-goals

- Not a coach or tutor in the writing view. Metrics are recorded quietly (§3.5); the monthly recap is Phase 2.
- Not a ghostwriter, brainstorm partner, or outline generator.
- Not a grammar police that flags everything (the default flag cap is low on purpose).
- Not cross-platform in v1 (macOS only).
- No live streaming, transcription, video, paralinguistic, or biometric features (from the debate project).

## 7. Open questions for Michael

1. ~~Debate project~~: found 2026-11-26 (plan in the Knowledge vault; no code existed). Carried over in §3.3.
2. Author avatar: build it once from a parts picker, or should it change over time? (Proposal: you build it once and change it whenever you want; the app never changes it.)
3. Should the margin card show the PD example inline or behind a click? (Proposal: behind a click, to keep the card small.)
4. Default Review trigger: end of paragraph, or a pause of N seconds? (Proposal: end of paragraph.)
5. **Phase 2 recap:** what does the monthly recap reward, and how does it stay out of the writing view? Research note: the earlier sweep found immediate evaluative feedback disrupts drafting (Conijn 2019), and perfectionism is a risk for constant self-editors. A month-end, opt-in recap keeps it away from the drafting loop.

## Change log
| Version | Date | Change |
|---|---|---|
| 0.4 | 2026-12-02 | No AI models in the final app: rules + CMUdict + Apple NLTagger only; model features rebuilt with rules (probed) or removed |
| 0.3 | 2026-11-26 | Debate project carried into essay mode: claim types/stance, full Lead Analyst fallacy verdicts (tiers, thresholds, exact words, table definitions), local contradiction finder, Toulmin map. Scores hidden but logged; metrics log for Phase 2 monthly gamified recap. |
| 0.2 | 2026-11-26 | Swift-native, no Python |
| 0.1 | 2026-11-26 | First draft from brainstorm + sweep |
