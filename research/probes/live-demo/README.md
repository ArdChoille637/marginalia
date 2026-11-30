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
