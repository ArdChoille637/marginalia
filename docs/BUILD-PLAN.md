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
| **2** | **Essay Review** | Drafting / Review toggle and ⌘; just like the demo, on your real files. Margin dots and cards. Loudness: quiet / normal / everything. "What the checks dropped" is saved to `app.sqlite`. Every count goes into the metrics table, never on screen |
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

## Defaults I'll use unless you say otherwise
- **Review runs only when you ask** (⌘; or the toggle). It does not trigger on its own at the end of a paragraph yet. SPEC question 4 stays open for line editing.
- SPEC questions 2, 3 and 5 don't come up until fiction, examples and Phase 2.
- One window, one file open at a time (as in the SPEC).

## One thing that needs your OK when we reach slice 2

**The ExtSSD permission prompt.** The demo test found it: every rebuild counts as a new app to macOS, so it asks again for permission to read ExtSSD, and the app waits silently until someone answers. Two fixes:
- **(a) Recommended:** a one-time self-made signing certificate in your keychain. Rebuilds keep the same identity, so macOS asks once. It changes your keychain, so I'll ask before doing it.
- **(b)** Your Apple developer team ID, once you have it.

Until then, I launch test builds from the shell, which works.

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-11-29 | First plan, after your go-ahead to build |
