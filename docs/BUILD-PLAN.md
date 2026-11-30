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
| **1** | **Writing shell** | Open a folder of Markdown files (works with Obsidian). Binder of files on the left, a calm editor in the middle, autosave. Themes: Linen, Slate, Sepia, High contrast, plus font, size, line height and column width. Focus mode. Apple's Writing Tools switched off inside the editor. **No AI yet** |
| **2** | **Essay Review** | Drafting / Review toggle and ⌘; just like the demo, on your real files. Margin dots and cards. Loudness: quiet / normal / everything. "What the checks dropped" is saved to `app.sqlite`. Every count goes into the metrics table, never on screen |
| **3** | **Claim inventory** | A panel listing your claims as your exact sentences, with type, stance and support. Coverage notes ("no counterargument found"). Click a claim to jump to it |
| **4** | **Contradiction finder** | Select a claim and see where your own documents conflict with it. **Untested so far**, so it gets a probe test first, the same way Call 6 did, and only ships if it passes |

**Later** (each needs more input from you first):
- line editing and the habit profile (gold set);
- overnight notes and the morning change list;
- fiction story notes and storyboard;
- the argument map;
- "See it done well" passages from the public-domain library.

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
