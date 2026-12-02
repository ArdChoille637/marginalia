# Handoff brief for Gemini: Marginalia

**Version:** 2 · **Date:** 2026-12-02 · **Status:** RETIRED. Michael, 2026-12-02: "i'm only working with claude for this project from this point forward." Kept for the record only. Do not send it to Gemini or update it.

**How this gets to Gemini:** Michael relays it. Paste this file, or point Gemini at it in the repo. Gemini reports back by writing to the repo (see "Reporting back"), not in chat.

---

## 1. What the project is

Marginalia is a native macOS writing app (SwiftUI + MLX, fully local). It is a beta reader and line editor that **never writes for the author**.

**Hard rule (docs/SPEC.md):** the model never composes prose. It only flags spans of the author's own words, or gives cited, extractive observations. Every flag or claim is the author's exact sentence. Anything else is dropped and logged.

**Standing constraints from Michael:**
- **Swift only, no Python.** Build with Command Line Tools.
- **Ask before any download, probe, or new dependency.**
- Commit and push at milestones. All repos are private.
- Sources must be **unclassified and publicly releasable only.**
- Never approve macOS permission prompts or keychain prompts on his behalf.
- Stop old instances before starting new ones. **Never kill Michael's own running instances.** One instance is running on his Mac now: "Marginalia Demo" (pid 42676). Leave it alone.

---

## 2. Repo and where things are

Repo: `~/Claude/marginalia` (private, `ArdChoille637/marginalia`, branch `master`).

| What | Where |
|---|---|
| Build plan, slice status, change log | [docs/BUILD-PLAN.md](../docs/BUILD-PLAN.md) |
| Product spec and the hard rule | [docs/SPEC.md](../docs/SPEC.md) |
| Architecture | [docs/ARCHITECTURE.md](../docs/ARCHITECTURE.md) |
| Design decisions log (newest first) | [DECISIONS.md](../DECISIONS.md) |
| App code | `app/Sources/` |
| Pure logic, testable headless | `app/Sources/MarginaliaKit/` |
| Model calls (MLX) | `app/Sources/MarginaliaEngine/` |
| SwiftUI app | `app/Sources/Marginalia/` |
| Self-test (94 checks) | `app/Sources/marginalia-selftest/` |
| Headless check tool | `app/Sources/marginalia-check/` |
| Probe harness for the same-topic work | `research/probes/contradiction/` |
| Research writeups | `research/` (18 = contradiction probe, 19 = same-topic probe) |
| Michael's private gold-set prose | `research/gold/` (**git-ignored, never commit**) |

---

## 3. Current state (as of 2026-11-30)

**Slices 1–4 of the app are built and pushed.** HEAD is `37693b4`.

| Slice | Status | What it does |
|---|---|---|
| 1 | Done | Writing shell: folder of Markdown files, binder, editor, themes, focus mode, autosave. No AI. |
| 2 | Done | Essay Review (⌘;): Drafting/Review toggle, flags in the margin, loudness, a per-paragraph cache, "What the checks dropped" logged to `app.sqlite`. |
| 3 | Done | Claim inventory: your claims as your exact sentences, with type, stance and support (phrase rules, not a model call). Coverage notes. |
| 4 | Done | "You also wrote about this": select a claim, see up to 3 of your sentences on the same topic from any file in the folder. **No verdict.** |

**The contradiction finder was dropped.** Its probe failed (research/18: 42 of 42 flagged contradictions were false). Slice 4 replaced it with the same-topic view.

### How slice 4 works
- Model: `mlx-community/Qwen3-Embedding-0.6B-4bit-DWQ`. It is 333 MB and lives on ExtSSD. The app never downloads it.
- Settings match the probe: last-token pooling with the padding mask passed in, one shared instruction prefix on both sides, no shared-noun gate.
- **Cutoff 0.67**, Michael's choice. On Paine it was 77% same-topic and 0% unrelated, with a match for about 30% of claims.
- Candidates: 8–60-word sentences. No headings, questions, or lines with links. The claim's own paragraph is skipped.
- Vectors are cached per sentence in the folder's `.marginalia/app.sqlite`, table `embeddings`. The cache key includes the model ID and the instruction, so changing either invalidates the cache.

### Verified
- Self-test: 94/94 pass.
- The app's embedder matches the probe on a test pair (0.670 vs 0.668).
- Driven test in the real app (test essays Buses and Bridge, in the scratchpad, not the repo): select, match shown, click opens the sentence, cross-file open, Back returns to the claim, edits picked up without a restart. All passed after two fixes (Back lost the claim to an async caret report; results were not refreshed on re-selection).
- First index of 5,329 Paine sentences: 128 s, after a length-sorted batching change (was 220 s).

### Known limits (state these, don't hide them)
- On the Paine numbers, about 1 in 4 matches may be only loosely related. That rests on 15 labelled pairs, so the uncertainty is about ±12 points.
- Labelling was partly blind. The new pairs in the Qwen round were labelled knowing they came from Qwen3.
- **Not tested on Michael's own prose.** The gold set isn't in yet.
- Support and coverage are phrase rules. Support is scored per paragraph, so two claims in one paragraph share it. A reply word like "but" or "still" can count as an answer when it isn't one.

---

## 4. Build and test

```bash
cd ~/Claude/marginalia/app

# Build the app (Command Line Tools only; Xcode beta's xcrun is broken on this Mac)
DEVELOPER_DIR=/Library/Developer/CommandLineTools swift build -c release \
  --scratch-path /Volumes/ExtSSD/Claude/marginalia-build/app-build

# Self-test (expect 94 ok, ALL PASS)
/Volumes/ExtSSD/Claude/marginalia-build/app-build/release/marginalia-selftest | tail -1

# Bundle and sign (needs the "Marginalia Local Signing" cert in the login keychain)
./bundle.sh   # writes /Volumes/ExtSSD/Claude/marginalia-build/Marginalia.app
```

Environment for any model run: `HF_HUB_OFFLINE=1` and `HF_HUB_CACHE=/Volumes/ExtSSD/Models/huggingface/hub`. The app sets both itself.

Headless checks:
- `marginalia-check <file.md> --thesis "…"`: the essay pipeline on one file.
- `marginalia-check --same-topic <folder> "<sentence>"`: same-topic scores, with no database.
- `marginalia-check --pair "<a>" "<b>"`: one cosine score.

**Build gotchas (learned the hard way):**
- The `mlx.metallib` must sit next to the binary. Copy it from `/Volumes/ExtSSD/Claude/marginalia-build/mlx.metallib` if the build can't find it.
- `bundle.sh` must stay the only way the bundle is assembled. The metallib path inside the bundle matters, and so does keeping nothing in the bundle root.
- Swift 6 CLT: no `@State` macro, so use `@Published` on models. Split long SwiftUI view chains.
- `swift build` prints a "Conflicting identity for mlx-swift" warning. It's harmless and known.

**Driving the app:** on this Mac, `app_menu` and `app_click` (by element index) work in the background. Arrow keys and Return don't reach the app. Test folders must live outside the repo.

---

## 5. Open items (not yours to decide, but you should know them)

- **Michael's gold set** (`research/gold/`) is not provided yet. Same-topic precision on his prose is untested.
- **Claude Science report** (`research/02-claude-science-report.md`) has not been relayed yet.
- **SPEC open questions 2–5** are unanswered. See docs/SPEC.md.
- **Same-topic cutoff** is 0.67, chosen from 15 labelled pairs. Michael may revisit it after using it on his own writing.
- **`shared-with-gemini/SHARED_MEMORY.md` is missing** from `~/Claude/shared-with-gemini/`. The folder holds only `meshtastic-web`. The coordination protocol file has gone missing. Michael needs to be told.

---

## 6. Suggested first asks for Gemini (Michael decides which)

All of these are read-only and need no code changes:

1. **Review slice 4 for bugs.** Read `app/Sources/MarginaliaKit/SameTopic.swift`, `app/Sources/MarginaliaEngine/QwenEmbedder.swift`, and the `same-topic` extension at the bottom of `app/Sources/Marginalia/ReviewModel.swift`. Look for threading mistakes, cache-key mistakes, and wrong pooling or masking.
2. **Audit the hard rule.** Find every code path that could put model-generated text into the editor or the margin. Confirm each shows only the author's exact words or a cited, extractive observation.
3. **Check the probe maths.** `research/probes/contradiction/Sources/contraprobe/main.swift` and `research/19-same-topic-probe.md`. Confirm the scores and tables match the label files.

Do not edit app code without Michael's OK.

---

## Reporting back

Write findings to a new file under `research/` (for example `research/20-gemini-review.md`), and commit it only when Michael asks. Each finding should give the file, the line, what's wrong, and how you know. Keep each claim to what you actually checked.

Do not answer for Michael. Anything that needs a decision goes in the report as a question.

---

## Iteration log

- **v1, 2026-11-30:** first handoff. Covers slices 1–4 at HEAD `37693b4`, the build and test steps, open items, and suggested read-only asks.
- **v2, 2026-12-02:** retired. The project is Claude-only from now on.
