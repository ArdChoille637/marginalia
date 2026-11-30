# Build plan — v0.1 (2026-11-29)

**Your go-ahead (2026-11-29):** "Start building the app". This ends the design-only phase. Nothing below is built yet; this plan is for your approval first.

## What gets built first, and why

**Build 1 = Marginalia for essays.** It's a real writing app you can use every day, and its Review mode runs the essay pipeline that has already passed testing (Call 6 → tiers → exact words → second check → people cues: 7/10 caught, 11/11 clean).

Line editing for fiction (Calls 1–2, validator V1–V9, habit profile) comes **after your gold set**. Its thresholds can only be set on your own prose, and shipping it before then would mean guessing. Story notes, storyboard and the overnight agent come after that.

## How it's laid out (all Swift, Command Line Tools only, no Python)

| Part | What it is |
|---|---|
| `app/Sources/MarginaliaKit` | The engine room, shared by everything: your Markdown files, the database (`.marginalia/app.sqlite`, through macOS's built-in SQLite, no download), the model engine (Gemma 4 E4B from ExtSSD via MLX), the essay pipeline (moved over from the demo with no changes), the fallacy definitions table, the metrics log |
| `app/Sources/Marginalia` | The app window: binder, editor, margin, settings |
| `app/Sources/marginalia-check` | A command-line version of the same pipeline. I use it for headless tests; later it runs your gold set |
| `app/bundle.sh` | Builds `Marginalia.app` |

The code goes in this repo under `app/`. Build files go on ExtSSD, next to the existing build kit, so the Mac's disk stays light.

## Slices

Each slice ends the same way: I run the app, drive it through a test like the demo test, fix what breaks, and commit and push. You get something to try at every step.

| # | Slice | What you can do at the end |
|---|---|---|
| **1** | **Writing shell** ✅ | Open a folder of Markdown files (works with Obsidian). Binder of files on the left, a calm editor in the middle, autosave. Themes: Linen, Slate, Sepia, High contrast, plus font, size, line height and column width. Focus mode. Apple's Writing Tools switched off inside the editor. **No AI yet** |
| **2** | **Essay Review** ✅ | Drafting / Review toggle and ⌘; just like the demo, on your real files. Margin dots and cards. Loudness: quiet / normal / everything. "What the checks dropped" is saved to `app.sqlite`. Every count goes into the metrics table, never on screen |
| **3** | **Claim inventory** | A panel listing your claims as your exact sentences, with type, stance and support. Coverage notes ("no counterargument found"). Click a claim to jump to it |
| **4** | **Contradiction finder** | Select a claim and see where your own documents conflict with it. **Untested so far**, so it gets a probe test first, the same way Call 6 did, and only ships if it passes |

**Later** (each needs more input from you first):
- line editing and the habit profile (gold set);
- overnight notes and the morning change list;
- fiction story notes and storyboard;
- the argument map;
- "See it done well" passages from the public-domain library.

## Slice 1: done 2026-11-29
Code: [app/](../app) (`MarginaliaKit` + `Marginalia` + `marginalia-selftest`). App: `/Volumes/ExtSSD/Claude/marginalia-build/Marginalia.app`.

**Self-test:** 30/30 pass. It covers:
- files: UTF-8 round trip, refuses non-UTF-8 files, unique names, safe rename, hidden folders skipped;
- focus paragraphs;
- theme contrast: text at least 10.6:1, highlight at least 6.3:1.

**Driven test** (real window, background control):

| Feature | Result |
|---|---|
| Opens the folder; binder grouped by sub-folder; `.obsidian` hidden | pass |
| Switch files; last file restored on relaunch | pass, after a fix (the row tag sat inside the context menu, so nothing could be selected) |
| Typing autosaves to the .md file within 1 s; Undo also saves | pass |
| New Document lands in the current sub-folder | pass |
| A file changed or added in Finder/Obsidian while the app is open shows up live | pass, after a fix (it now watches the folder with FSEvents) |
| Focus mode dims all but the current paragraph and follows the caret | pass, after a fix (it was lost when switching files) |
| Typewriter scrolling keeps the line mid-window | pass, after 2 fixes (no room above line 1; zero size at launch) |
| Themes (Linen → Slate), Bigger Text | pass |
| Writing Tools: inert in the editor, and its menu is removed | pass, after a fix (the menu kept coming back) |
| Rename dialog opens with the name filled in | pass. Typing the new name needs full-screen control, so the rename itself is only covered by the self-test |

**Choices made along the way:**
- Spelling underlines are a setting, **off by default**, because macOS draws them in red (SPEC: no red).
- One window, no tabs.
- The binder highlight follows your macOS accent colour (yours is orange). Say if you'd rather have the app's calmer colour.
- Rename and Show in Finder are in the File menu (⇧⌘R, ⌥⌘R) as well as the right-click menu.

## Slice 2: done 2026-11-29
Code: new `MarginaliaEngine` (Gemma 4 E4B on MLX, offline, from ExtSSD), plus `Essay`, `EssayPipeline`, `EssayPrompts` and `AppDatabase` in `MarginaliaKit`, and `ReviewModel` and `MarginView` in the app. Also `marginalia-check <file.md>`, a headless runner that prints the same flags without opening the window.

**What Review does:**
- It uses the same pipeline the probes tested, `c6 screen judge2 virtue cues3`. The prompts are copied word for word from the demo.
- Each paragraph's result is cached by a hash of the pipeline version, your thesis and the paragraph. Re-reviewing only reads what changed.
- Flags are pinned to your quoted words. Change the words and the flag goes away.
- The thesis comes from `thesis:` in front matter, or you type it in the margin.
- Dismissals apply to one document. "Never flag this kind" applies everywhere, and Settings → Review undoes it.
- Everything is saved in `.marginalia/app.sqlite` inside your writing folder: thesis, cache, rejections, dismissals, mutes and metrics. Settings → Data exports the metrics as CSV or deletes them.

**Self-test:** 66/66 pass. It adds Markdown paragraph splitting, quote anchoring, the phrase-rule screen, the pipeline rules (run against a stand-in model) and the database.

**Headless check** (`marginalia-check` on the Paine sample): the same 5 flags as the demo. One analysis flag was dropped by the second check, with its reason logged.

**Driven test** (real window, opened from Finder, background control):

| Feature | Result |
|---|---|
| Review Now: model loads (~10 s), 4 paragraphs read, 5 cards | pass, 42–46 s in total |
| Re-review with nothing changed | pass: 0 s, "4 unchanged, not re-read" |
| Click a card: editor scrolls to its words and marks them | pass, after a fix (an overlapping flag painted over the selected one; it now gets a stronger wash and an underline) |
| Caret inside flagged words selects the card | pass |
| What the checks dropped | pass (Loaded question, "second check said no", with its reason) |
| Loudness Quiet / Everything | pass (top 3 by tier, "2 more at loudness Everything") |
| Dismiss a card | pass; the next flag moves up |
| Never flag … then Settings → Flag again | pass |
| Edit the flagged words | pass: both ¶1 flags vanished at once; re-review read 1 paragraph, cached 3, 17 s |
| New document with no thesis | pass: margin asks for one; Review Now (or Return) saves it and runs |
| Settings → Data | pass (database path, export, delete). The CSV export itself is covered by the self-test |

**Fixed along the way:**
- **The app was never really signed.** bundle.sh hid the error. Two files were in places macOS won't sign: resource bundles in the app's root folder and `mlx.metallib` beside the binary. Both now live under `Contents/Resources`, and bundle.sh fails loudly if signing fails.
- **Model load hung when opened from Finder.** Fixed by the signing certificate (below). The model now loads normally, not only from the shell.
- **Theme picker in Settings was blank.** A pop-up menu can't draw the swatch rows. It now uses text, with a swatch beside it.

**Known limit:** typing into the app in the background doesn't send Return or arrow keys, so those were checked with Review Now and by editing the file on disk. You'll use the real keyboard, so this only affects my tests.

## Defaults I'll use unless you say otherwise
- **Review runs only when you ask** (⌘; or the toggle). It does not trigger on its own at the end of a paragraph yet. SPEC question 4 stays open for line editing.
- SPEC questions 2, 3 and 5 don't come up until fiction, examples and Phase 2.
- One window, one file open at a time (as in the SPEC).

## Signing: settled 2026-11-29
You approved option (a). **"Marginalia Local Signing"** is a self-made code-signing certificate in your login keychain, valid 10 years. bundle.sh signs every build with it. macOS now identifies the app by that certificate, not by each build, so permissions (such as ExtSSD access) carry over between rebuilds.

You allowed codesign to use the key once ("Always Allow"), and rebuilds have signed silently since. If the certificate ever goes missing, bundle.sh falls back to throwaway signing and prints a warning. When you get an Apple developer team ID, switching to it is a one-line change.

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-11-29 | First plan, after your go-ahead to build |
| 0.2 | 2026-11-29 | Slice 2 (Essay Review) done and driven; signing certificate set up |
