# Product spec — v0.1 (draft, 2026-11-26)

Status: **design only, no code.** Sources: [DECISIONS.md](../DECISIONS.md) and [research/01-sweep-report.md](../research/01-sweep-report.md). Change log at the bottom.

## 1. What it is

A native macOS writing app for a writer who edits constantly in their head. It gives **immediate, quiet feedback** from a local model acting as a beta reader and line editor. It **never writes for you.**

## 2. The hard rule (non-negotiable)

The model may produce exactly one kind of output: **a flag on a span of your text, plus 2–3 replacement options for that span only.** Each option may link to a real public-domain passage that handles the same pattern well.

It may never:
- write new sentences, ideas, names, facts, plot, arguments, or premises
- summarize, outline, brainstorm, or "continue"
- rewrite beyond the flagged span
- comment on you (praise, encouragement, scores, goals, streaks)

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
- **Argument inventory:** your thesis, your claims, and the evidence attached to each claim (marked as study / expert / anecdote / statistic). Flags for claims with no evidence nearby.
- **Coverage checks:** "no counterargument found" and "counterargument with no response found." These are phrased as observations, never instructions.
- **Argument map:** a collapsible tree (Kialo-style), with an optional node-link view. Each node points to your sentence and never paraphrases it. Links the model is unsure of go in an "unlinked" tray rather than being guessed. The map is saved as Argdown.
- **Reasoning hints:** off by default. If you turn them on, they're phrased as questions ("Is the link between A and B stated?") and never name a fallacy as a verdict.
- ⚠️ **Debate-analysis project functions:** pending. Michael to locate the source. Live streaming and video debate features are excluded.

### 3.4 Overnight processing
- At a time you choose (default 02:00), plus a catch-up run when you next open the app if the night was missed.
- Scope: only scenes or sections that changed since the last nightly snapshot.
- Outputs: updated story notes, character sheets, and storyboard tiles (fiction), or the claim inventory and map (essay). Plus a short **morning change list**: what was added or changed in the notes, with links. It is a change log, not a report card.
- Each run is checkpointed scene by scene. It pauses if the Mac gets hot or switches to battery, and resumes the next night.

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

- Not a coach, tutor, or productivity tracker.
- Not a ghostwriter, brainstorm partner, or outline generator.
- Not a grammar police that flags everything (the default flag cap is low on purpose).
- Not cross-platform in v1 (macOS only).
- No live streaming or video features (from the debate project).

## 7. Open questions for Michael

1. Debate-analysis project: where is it, and which functions should carry over?
2. Author avatar: build it once from a parts picker, or should it change over time? (Proposal: you build it once and change it whenever you want; the app never changes it.)
3. Should the margin card show the PD example inline or behind a click? (Proposal: behind a click, to keep the card small.)
4. Default Review trigger: end of paragraph, or a pause of N seconds? (Proposal: end of paragraph.)

## Change log
| Version | Date | Change |
|---|---|---|
| 0.2 | 2026-11-26 | Swift-native, no Python |
| 0.1 | 2026-11-26 | First draft from brainstorm + sweep |
