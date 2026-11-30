# Live GUI demo (throwaway, not app code)

A native SwiftUI window that runs the **tested essay pipeline live** on Gemma 4 E4B:
Call 6 (Lead Analyst) → tier threshold → C1 exact words → second-pass judge, plus the "people" cue screen.
It uses the same prompts and rules as the harness config `c6 screen judge2 virtue cues3`, with no dilemma cues (your decision 2026-11-29).

- **Drafting** shows no flags. **Review** (or ⌘;) reads each paragraph and shows margin cards. Each card has the fallacy, tier, confidence (or "found by a phrase rule"), your exact words (highlighted in the text), one sentence on why, and the table definition.
- Cards can be dismissed. Claims per paragraph sit behind a disclosure.
- **"What the checks dropped"** shows every candidate the threshold, C1 or the judge rejected (SPEC §2 audit).
- A verbatim PD sample (Paine, *The American Crisis*) is preloaded. Paste your own text over it.
- First run on the sample: 4 paragraphs in 28 s, 3 flags (ad hominem ¶1, appeal to emotion ¶3, hedged consensus ¶4), the deterrence paragraph left clean.

**Not the app:** no files, no saving, no line editing (Calls 1–5), no fiction mode, essay only. One fixed light paper theme.

## Build and run
The package expects the build kit next to it (see [../prompt-test/REBUILD.md](../prompt-test/REBUILD.md)): it lives at `/Volumes/ExtSSD/Claude/marginalia-build/demo`.
```
cd /Volumes/ExtSSD/Claude/marginalia-build/demo
DEVELOPER_DIR=/Library/Developer/CommandLineTools swift build -c release
./make-app.sh        # → /Volumes/ExtSSD/Claude/marginalia-build/Marginalia Demo.app
```
The app reads Gemma from `/Volumes/ExtSSD/Models/huggingface/hub` (offline). Launch takes a few seconds (MLX loads from ExtSSD), then about 10 s for the model.

## Driven test, 2026-11-29
Driven through the real window (background computer-use, menu bar only, no keystrokes into your apps).

| Check | Result |
|---|---|
| **Review ▸ Review Now** (⌘;) disabled while the model loads | pass |
| Review Now starts a review from the menu | pass |
| **Review ▸ Back to Drafting** (⇧⌘D) | pass |
| "What the checks dropped" starts closed on every new review | pass (was left open before) |
| Same text reviewed twice gives the same result | pass: 5 flags, 32 s, 1 dropped, both runs |
| Four other PD paragraphs (Burke-style hedge, Federalist "any reasonable man", Paine "prudence or cowardice", Mill) | 1 flag (hedged consensus ¶1); "any reasonable man" dropped by the judge; Paine's dilemma not flagged (known, left to Call 6); Mill clean. As expected |

**On the preloaded sample there are now 5 flags, not 3:** dedupe needs the same span **and** same type, so the phrase rules add *hasty generalization* beside ad hominem on "Every Tory is a coward", and *ad hominem* beside appeal to emotion on "…a traitor". All 5 are defensible; the ¶4 hedged consensus ("every thinking man's heart must fail him") is borderline: it is about feeling, not agreement. The sample is a seen test passage, so this is not a fresh-text check.

**Found and fixed: silent hang after a rebuild.** Each rebuild is ad-hoc signed, so macOS treats it as a new app. Opened from Finder, its first read from ExtSSD waited on a file-access permission with no sign in the window ("Loading Gemma…" forever, 0% CPU, stuck in `HubCache.resolveRevision`). Launched from a shell it loaded in 9.5 s. The window now says so after 20 s: click **Allow** if macOS asks whether Marginalia Demo may read files on ExtSSD. The real app will need a stable signature (team ID) so this happens once, not per build.
