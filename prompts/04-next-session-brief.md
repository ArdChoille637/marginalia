# Brief for the next build session (Opus, ultracode): fiction, poetry, symbolic checks

**Version:** 5 · **Date:** 2026-12-03 · **Status:** living doc. Update the version and the iteration log at the bottom whenever the plan or the state changes.

**How to use:** Michael starts a new Claude Code session in `~/Claude/marginalia` with ultracode on and says something like "carry on from prompts/04-next-session-brief.md". That session reads this file first, then the three docs it links.

---

> **2026-12-02, v4: NO AI MODELS IN THE FINAL APP** (Michael). The shipped app uses only rules, word lists, CMUdict and Apple's built-in `NLTagger`: no LLMs, no embedding models, no MLX. The three model features (essay fallacy checks, claim type/stance, "You also wrote about this") get rule versions, each probed first; one that fails is removed. They stay in the app until then. Full record: [DECISIONS.md](../DECISIONS.md), top entry. **Phase B is done: research/21 PASS** (rhyme 60/60, syllables 200/200, fallback 50/50 within ±1; frozen at `2321ecc`).

> **2026-12-03, v5: PHASE C FAILED (research/22).** The scanner, frozen at `d66041c`, missed three of four bars on 100 hand-scanned lines. Beat agreement was 77/100 (bar 90). Four single lines got the wrong family (bar 0). 93/100 windows were right (bar 100). Coverage passed, 83/100. Two verifiers reproduced every number. The note's "What the next attempt has to fix" lists the defects, led by: a one-syllable word can never open a line with an inversion. **The beat view (half of D) is blocked until a second scansion probe passes on new test lines.** The 100 lines in research/22 are spent. The rhyme panel (the other half of D) only needed research/21, which passed. Next step is Michael's call: see the end of the v5 iteration-log entry.

## 0. Read first (in this order)
1. [docs/SPEC.md](../docs/SPEC.md) §2: **the hard rule.** The model never composes. It only flags your exact words, or gives cited, extractive observations.
2. [docs/FICTION-POETRY-PREP.md](../docs/FICTION-POETRY-PREP.md): what the three new features are, the probes P1–P4, and the decisions for Michael.
3. [research/20-fiction-poetry-symbolic-sweep.md](../research/20-fiction-poetry-symbolic-sweep.md): which data, rules and libraries to use, with licences and two API tests run on this Mac.
4. [docs/BUILD-PLAN.md](../docs/BUILD-PLAN.md): how slices 1–4 were built and tested. Follow the same pattern.

## 1. Standing rules (Michael's, non-negotiable)
- **Swift only, no Python**, in the app or the tooling. Build with Command Line Tools.
- **Ask before any download, probe run, or new dependency.** These count: CMUdict, Moby, Gutenberg texts, and any Swift package.
- **Probe before build.** Each model-facing or rule-based feature gets a probe with a pass/fail bar written down before the run, as research/18 and research/19 did. It ships only if it passes, or if Michael explicitly accepts a near miss.
- **No GPL code ported.** Methods come from papers. Prosodic and ZeuScansion are GPL, so read them for ideas only.
- Commit and push at milestones (private repo `ArdChoille637/marginalia`).
- Gold-set prose is private and git-ignored (`research/gold/`).
- Sources must be public and unclassified.
- Never approve macOS or keychain prompts for Michael. Stop your own old instances before starting new ones. **Never kill Michael's instances.**
- **Claude-only project** (2026-12-02). No Gemini or other AI handoffs.
- **Michael is autistic. Keep navigation and admin questions to a minimum:** do the work end to end, open files for him, and ask decisions in one batch with a recommendation each.

## 2. Where things stand (2026-12-02, HEAD after this brief's commit)
- **App:** slices 1–4 are done (writing shell, essay Review, claim inventory, "You also wrote about this"). Self-test: 94/94.
- **Prep doc:** v0.1 for the fiction beta reader, rhyme dictionary and meter/beat visualizer, with six decisions.
- **Research sweep:** research/20 is done. Key findings:
  - **CMUdict** is the primary data source. Its licence is BSD-style with "completely unrestricted" use; keep the notice.
  - **macOS built-in hyphenation works here.** It's only a fallback syllable estimate: "marginalia" comes out as 4 pieces but has 5 syllables.
  - **`NSSpeechSynthesizer.phonemes` is dead on macOS 27.3:** all 186 voices give error −50. Don't plan on it.
  - Scansion means our own Swift version of the Kiparsky & Hanson constraints, plus monosyllable demotion via `NLTagger`.
  - Speaker attribution means our own Swift version of Muzny et al. 2017's sieves, run in high-precision mode.
  - Rule lists can be ported from proselint (BSD-3) and write-good (MIT), with their notices kept.
  - Symbolic essay checks: circular support (graph cycles), unsupported "therefore", and exact-negation pairs. **No SAT solver is needed.**
- **Provenance and revision history** (added v2): an opt-in, encrypted, editor-only keystroke log with a hash chain, plus git-like version history. Design in research/20 §F and prep doc §7.
- **Michael has not answered any of the decisions yet.** His last reply to them was a request for this research.

## 3. Decisions to get from Michael first (one batch, with recommendations)

> **ANSWERED 2026-12-02 (Phase A done).** All 15 as recommended **except 4: no scenes of his own (public-domain fiction and planted scenes only).** Provenance/history (H) moves to right after the poetry tools (D). Bars are stricter: see the table in [DECISIONS.md](../DECISIONS.md) (2026-12-02 entry), which replaces "Proposed bars" in §4. Phase order: **B → C → D → H → E → F → G.**

From the prep doc (§5):
1. **Rhyme panel and the hard rule.** Is a lookup panel he opens himself, with no insertion and nothing in the margin, within the rule? *Recommend: yes.*
2. **CMUdict download** (with its licence notice kept). *Recommend: yes.*
3. **Beta-reader reactions:** which of confusion, stakes, pacing, want and repetition? *Recommend: all five, with stakes and want behind the model probe.*
4. **His fiction scenes** for `research/gold/`. *Recommend: 2–3 scenes.*
5. **Meters:** English metres first (iambic, trochaic, anapestic, dactylic, common metre). *Recommend: yes, with free verse shown as a plain beat display and no template.*
6. **Order:** poetry first, then fiction. *Recommend: yes.*

From research/20 (§E):

7. **Download Moby Pronunciator II too?** *Recommend: yes, as a cross-check.*
8. **Download public-domain verse from Gutenberg** for the scansion probe? *Recommend: yes.*
9. **Unknown words:** show "unknown", or port the NRL rules? *Recommend: show "unknown" first.*
10. **Add the three symbolic essay checks,** each probed first? *Recommend: yes, after poetry.*

From research/20 (§F4, provenance and history):

11. **Scope:** Marginalia's editor only, never system-wide (no Input Monitoring or Accessibility permission)? *Recommend: yes.*
12. **Granularity:** per-second batches with exact text, rather than every keystroke? *Recommend: yes.*
13. **Signing:** optional Secure Enclave signature for sessions, off by default? *Recommend: yes.* Any keychain prompt is Michael's to click.
14. **History engine:** our own SQLite snapshots plus "Export as git repo" (via `/usr/bin/git`)? *Recommend: yes.* libgit2 only if he asks (GPLv2 with linking exception).
15. **Report:** exported only when he asks, never automatic? *Recommend: yes.*

## 4. Suggested work plan (phases; one workflow per phase, with Michael in the loop between them)

| Phase | What | Done when |
|---|---|---|
| **A. Decisions** | Ask the 15 questions above in one batch. Record the answers in DECISIONS.md and the prep doc. | Answers recorded and committed |
| **B. P1: pronunciation library** | `MarginaliaKit/Pronounce.swift`: load CMUdict into a compact on-disk index, with lookup returning phones, stress and syllable count. Rhyme classes: perfect, near, slant, identical. Hyphenation fallback labelled as an estimate. Headless self-tests. | Rhyme bar met (below). Self-test green |
| **C. P2: scansion probe** | `MarginaliaKit/Scansion.swift`: Kiparsky & Hanson constraints, monosyllable demotion, template fit, allowed variations. Probe on hand-scanned public-domain verse from the local Gutenberg ZIM (research/22; research/21 is the pronunciation probe). Also fix the 8 Phase D findings in research/21 §Verification before the panel ships. | Meter bar met (below). **v5: FAILED (research/22).** Needs a fix pass and a second probe on new lines (research/23) |
| **D. B1: build the poetry tools** | Rhyme panel (lookup only, never inserts). Meter/beat view over the selected line or stanza, unknown words marked. Driven test in the app, as slice 4 had. | Driven test passes. BUILD-PLAN gets a slice section |
| **E. P3/P4: fiction probes** | Rules first: speaker sieve, filter-verb-plus-clause, repetition, pacing proxies. Stakes/want reactions: rules only (no model), probed; dropped if they fail. Planted scenes, then public-domain fiction, then Michael's scenes if he gives them. Dark-fiction and long-scene tests (research/22+). | Fiction bars met |
| **F. B2: build the beta reader** | Fiction Review mode, with reactions as margin cards. Dialogue skipped by default. | Driven test passes |
| **G. Essay mode, rules only** | The three symbolic checks (circular support, unsupported "therefore", exact-negation pairs), **plus rule rebuilds of the model features:** fallacy cues with no judge (card text from the definitions table), claim type and stance from marker words + `NLTagger`, and same-topic retrieval from shared content words (research/19 TF-IDF scored 23/57 against 70/10, so expect a fail → remove). Each probed on Paine and the test essays. | Each bar met, or the feature removed and written up |
| **M. Remove the models** | Delete `MarginaliaEngine`, MLX, mlx-swift-lm, swift-huggingface, swift-transformers from Package.swift; remove model loading, the metallib and model paths from bundle.sh and the app. Self-test and driven test with no model files present. | App builds and runs with no model on disk; `otool -L` and the bundle show no MLX |
| **H. Provenance and history** | `MarginaliaKit/Provenance.swift`: edit records from the NSTextView delegate (never an event tap), per-second batches, AES-GCM at rest, SHA-256 hash chain, optional SE P-256 signature. `MarginaliaKit/History.swift`: content-addressed snapshots in `app.sqlite`, word-level diff, restore (saves current first), "Export as git repo". Toggle off by default with a steady indicator. Self-tests: chain tamper detection, decrypt round trip, restore. Could run before or after D–G; Michael picks. | Tamper test catches every altered, dropped or reordered record. Restore is lossless. Report includes the "typed, not originated" limit |

**Proposed bars** (write them into each probe note *before* running; Michael may change them):
- **Rhyme:** at least 95% agreement with a hand list of 60 pairs: 20 perfect, 20 near or slant, 20 non-rhymes. Every miss explained.
- **Syllables:** at least 98% exact on 200 dictionary words. Fallback estimate within ±1 on at least 90% of 50 unknown words.
- **Meter:** at least 85% line-level agreement with hand scans on 100 public-domain lines across 4 meters. No line misread as a different meter family.
- **Speaker attribution (high-precision mode):** precision at least 90% on attributed quotes in 3 public-domain chapters. Recall is reported, not barred.
- **Filter-verb rule:** at most 1 in 4 flags judged a false flag on unseen public-domain fiction, with labels set blind (as research/19 did).
- **Model reactions:** 100% pass C1 (verbatim quote). 0 outputs containing new prose. Catch rate on planted problems reported.
- **Exact-negation pairs:** 0 false contradictions on the Paine sweep pool (research/18's 1,500 sentences).
- **Provenance:** 100% of single-record edits, deletions and reorders detected by the chain check. Log overhead below 1 ms per batch. Nothing captured outside the editor (verify with no Input Monitoring or Accessibility entitlement requested).

## 5. Practical notes
- **Build:** `cd app && DEVELOPER_DIR=/Library/Developer/CommandLineTools swift build -c release --scratch-path /Volumes/ExtSSD/Claude/marginalia-build/app-build`. Bundle and sign with `./bundle.sh`.
- **Self-test:** `/Volumes/ExtSSD/Claude/marginalia-build/app-build/release/marginalia-selftest` (expect ALL PASS).
- **Data location:** downloaded data (CMUdict and the rest) goes to `/Volumes/ExtSSD/Claude/marginalia-build/data/`, never into the repo. Licence notices go into the app bundle and `docs/`.
- **Project Gutenberg is local (Michael, 2026-12-02):** `/Volumes/ExtSSD/ProjGuten/gutenberg_en_all_2025-11.zim` (Kiwix, 221 GB, ZIM v6.3, zstd clusters). Read it with [research/probes/zim/zimprobe.swift](../research/probes/zim/zimprobe.swift) (`swiftc -O`; `find <words>` lists entries, `get <index>` prints one; decompresses with the Homebrew `zstd` CLI already installed, no new dependency). Book pages are named `<Title>.<PG id>`: Sonnets 1041, Hiawatha 19, Dickinson 2678/2679/12241/12242, *The Raven* in 55749. Strip PG headers and licence text before use. **Moby (#3205) is only its readme in the ZIM**, not the data file; still blocked on gutenberg.org (503 on 2026-12-02), and it's only a cross-check.
- **Public-domain texts** for probes live in `/Volumes/ExtSSD/Claude/marginalia-build/pdtext/`, one paragraph per line. The Paine files are already there.
- **Test folders for driving the app** go in the session scratchpad, not the repo. Set the app's folder with `defaults write local.marginalia.app folderPath …` and clear it afterwards with `defaults delete local.marginalia.app`.
- **Driving the app in the background:** `app_menu` and `app_click` by element index work. Arrow keys and Return don't reach the app.
- **CLT Swift gotchas:** no `@State` macro (use `@Published` on models), and split long SwiftUI view chains. The "Conflicting identity for mlx-swift" warning is harmless.
- **Things that bit Phase C** (don't repeat them):
  - A workflow agent wrote the line extraction in Python. Put "Swift or awk/shell only, no Python" in every agent prompt that writes tooling.
  - Two dev labels were changed with the scanner's output in view. That tuned the code toward one reading of *into* while the test gold used the other. Freeze dev labels before the code runs on them, or log each change as a convention change.
  - Before writing a probe's line rule, check that the stanzas and lines it names exist (Mariner I has 20 stanzas; the Evangeline Prelude has 19 lines).
- **Things that bit slice 4** (don't repeat them):
  - The reloaded editor reports its caret asynchronously. Ignore caret reports for a moment after a programmatic document switch.
  - Don't keep per-claim results across edits.

## 6. Not in scope for that session
- The storyboard, sprites and overnight processing (M6/M7).
- The Phase 2 monthly recap.
- **Gemini or any other AI:** the project is **Claude-only** (Michael, 2026-12-02). prompts/03 is retired. Don't hand work to other models.

---

## Iteration log
- **v1, 2026-12-02:** first brief, written after research/20. Ten decisions pending. Phases A–G with proposed bars.
- **v2, 2026-12-02:** added writing provenance and revision history (decisions 11–15, phase H, provenance bar). The project is Claude-only; the Gemini handoff is retired.
- **v3, 2026-12-02:** Phase A done. Michael accepted all 15 recommendations except his own scenes (PD only), put H right after D, and asked for stricter bars (DECISIONS.md has the adopted table). Phase B started in the same session.
- **v4, 2026-12-02:** Michael: no AI models in the final app ("Rebuild with rules", "Allow Apple's tagger"). E loses the Gemma reactions; G now also rebuilds the three model features with rules; new final phase M removes MLX and the models. Phase B done (research/21 PASS). Order: C → D → H → E → F → G → M.
- **v5, 2026-12-03:** Phase C ran (research/22): **FAIL**, 3 of 4 bars missed (beat 77/100, 4 wrong single-line families, windows 93/100; coverage 83 passes). The run was verified by two independent checkers, and the write-up was corrected after verification (generous count 85, not 89; 20 lines have a non-CMUdict word, not 5). Line extraction was ported from Python to Swift (byte-identical). Open for Michael: (1) what to do after the FAIL, (2) the inversion convention, (3) how to show words built from CMUdict parts. Commit `9d94550`.
