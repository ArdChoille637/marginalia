# Sure meter detection for the beat view (P2d): bars, test-set plan, blindness — 2026-12-04

**Question:** can the beat view name a passage's meter on its own, **only when it is sure**, without ever naming a wrong meter and almost never putting a meter on free verse?

**Your go-ahead (2026-12-04):** "meter should be detected, the syllable stress should be visualized and adjustable by the writer." You chose **"Only when confident"** (DECISIONS.md, 2026-12-04): the beat view detects the meter, but names it only when detection is sure. Otherwise it shows plain stress and offers the meter menu. Your own pick always wins. Rules for the app: rules, CMUdict and Apple's `NLTagger` only. No AI models, and no `NLEmbedding`.

**Status:** written and committed **before** any change to `Scansion.swift`, to the scan or detect commands of `marginalia-pronounce`, or to the Scansion section of `marginalia-selftest`. The tree was clean at `94b8f45`. Until the bars below pass, the panel behaves as built: you pick the meter. Results go below the line.

**Words used here:**
- **meter family:** the repeating pattern of light and strong syllables. *Iambic* is da-DUM, *trochaic* DUM-da, *anapestic* da-da-DUM, *dactylic* DUM-da-da.
- **beats per line:** how many strong beats a line of the pattern carries. "Iambic 5" is five da-DUMs a line.
- **common metre:** stanzas whose lines take turns between 4 beats and 3 beats, in the da-DUM pattern (the hymn and ballad stanza).
- **free verse:** verse the poet wrote without a regular meter.
- **naming a meter:** the panel says "iambic 5" (or another meter) for the passage by itself. **Not sure:** the panel shows plain stress and asks you to pick.
- **blind:** a person or agent who must not see something, so it can't steer their work.
- **frozen commit:** the exact version of the code that gets tested, recorded by its git hash before the test runs.
- **SHA-256:** a fingerprint of a file. If one character changes, the fingerprint changes.

## Why
- On 2026-12-03 you chose "You pick the meter", because research/23 showed detection wasn't safe to use alone. On 2026-12-04 you asked for detection again, but only when it is sure. This note sets what "sure" has to achieve before it ships.
- **research/23's numbers** (frozen commit `16d130d`, windows of up to 4 lines from one stanza):
  - On 100 metrical windows, the detector named the **right family on 98**. On 2 it was wrong or silent: q099 was named anapestic (it is dactylic) and q096 got `none`.
  - On **8 of 20 free-verse windows** it named a meter. All 8 were Stephen Crane's short-line poems.
  - Beats per line were right on 96 of the 98 right-family windows. q040 and q045 (*A Psalm of Life*) were named trochaic 3, not 4.
- **Counted the way this note counts** (family **and** beats must both match), that old run named 99 of 100 metrical windows and got 3 wrong (q099, q040, q045), and named a meter on 8 of 20 free-verse windows. **It would fail both bars below.** Those 120 windows are development data now; the code may be tuned on them.
- research/25 froze the current scanner at `4158bed` and showed the word fixes broke nothing that was right. Its regression scorer, [probes/scansion-fixes/score-regression.sh](probes/scansion-fixes/score-regression.sh), stays the guard for scans (see "Rules for the builder").

## The bars (approved by Michael, 2026-12-04)
Both bars are measured on **new test material** (below), with **one scored run** of the frozen code. Both must hold.

| | Test | Bar |
|---|---|---|
| **1** | **Free verse:** 20 new free-verse passages. Any meter named on free verse is false. | **At most 1** of 20 gets a meter named |
| **2** | **Metrical:** 100 new metrical passages | **At least 70** of 100 get a meter named, and **all of those are correct**: **0 named wrong** |

**How a named meter is counted:**
- **Correct** means the family **and** the beats per line both match the passage's reconciled label, or the one alternate that label declares.
- **Common metre is its own label.** On a passage labelled common metre, only "common metre" is correct (or the label's declared alternate). On a passage labelled iambic 4, "common metre" is wrong.
- **Wrong** is any named meter that is not correct. One wrong name fails bar 2, however many are right.
- **Not sure** (plain stress, no meter named) is never wrong. It just doesn't count toward the 70.
- Free-verse labels have no alternates. Any meter named there counts against bar 1.

**Speed (an app requirement, not a quality bar):** deciding whether it is sure, plus scanning the passage, takes **under 250 ms for a 40-line passage** on this Mac (Apple M1 Pro, macOS 27.3).
- Timed in-process with the release build, after the CMUdict index has loaded (the load is reported apart; the app does it once). The first call after the load counts, so the tagger's warm-up is in the time.
- **During development:** five runs, each a fresh process, on each of research/25's two 40-line passages ([andromeda-40.txt](probes/scansion-fixes/passages/andromeda-40.txt) and [whitman-40.txt](probes/scansion-fixes/passages/whitman-40.txt)). Every run must be under 250 ms.
- **At the scored run:** every one of the 120 test passages is timed once the same way. The slowest must be under 250 ms.
- For comparison: research/25's passage scan alone took 70.6 ms at most on 40 lines. `batch-scan`, which also detects every line and window, took about 250 ms.
- If speed fails but both bars pass, the speed may be fixed and re-timed **only if** every call on all 120 passages is byte-identical before and after (shown by re-running). That isn't tuning on the test set. Any change to a call is.

**The rule ships only if bars 1 and 2 pass and the speed requirement holds.**

**Size:** 0 wrong out of 70 or more named gives a 95% upper bound (Wilson) of about 5% wrong names. 1 false out of 20 free-verse passages gives a 95% interval of about 1–24%. 20 is a small set, and that is a known limit.

## What a passage is
- **A passage is the unit the beat view scans:** one stanza, up to 40 lines. A stanza is the verse lines between blank lines, headings, section or poem numbers, or a speaker's name. Titles, numbers, epigraphs and notes aren't verse lines.
- A stanza of 2 to 40 lines is a passage as it stands. A stanza longer than 40 lines gives a passage of its **first 40 lines**. (The app takes 40 lines around the cursor; the test takes the first 40 so the choice can't be steered.) One-line stanzas aren't used.
- **A free-verse passage** is a stanza of verse whose author wrote it without a regular meter. The work decides this, not the labellers. It is dropped only if both labellers, each on their own, say the whole stanza keeps one regular meter, and the reconciler agrees. Its detector result is still reported, without a bar.
- **A metrical passage** is a stanza from a work written in a regular meter. Its label is the meter the poet used for that stanza: a family and beats per line, or common metre.
  - Feminine endings, headless or shortened lines, swapped feet and half-lines dropped onto the next printed line don't change the label.
  - Stanzas whose lines don't keep one beat count, and aren't common metre (for example, lines taking turns between 5 and 4 beats), get the label **mixed**. A metrical passage labelled mixed or free is replaced.
- Lines are copied as printed: trimmed, runs of spaces collapsed, punctuation, capitals and apostrophes kept. The only clean-up allowed is removing note marks (`°`) and margin line numbers that some editions fuse to line ends. Each clean-up is logged.

## The test set (plan, fixed now)
**Where it lives:** `/Volumes/ExtSSD/Claude/marginalia-build/data/r27-gold/`, **outside the repo**. Only SHA-256 fingerprints and counts go into the repo before the freeze. The passages, labels and logs are copied into the repo (`research/probes/sure-meter/`) with the results, and the verifier checks them against the fingerprints.

**Size and spread:**
- **100 metrical passages:** 20 each from works expected to be iambic, trochaic, anapestic, dactylic and common metre. That's 24 works, 2 to 7 passages each.
- **20 free-verse passages:** 4 from each of 5 works.
- **Beats per line the works are expected to cover:** 3, 4, 5, 6 and 8, plus common metre in single and double stanzas.
- **Periods:** from the early 1600s to the late 1910s. All are public domain in the US. (Titles, forms and exact years stay off-repo, so the builder can't aim at them.)
- **The expected family is a guess, for balance only. The labels decide.** If a stanza from an "iambic" work is labelled common metre, it counts as common metre. There's no re-balancing after labelling, because that would be choosing by content.
- The list of works, with a fixed-order reserve list, is in `r27-gold/candidates.md` (SHA-256 below). **It names no passage.** Passages are picked by position:
  - a work with S usable stanzas and k passages gives stanzas number `floor((i − 0.5) × S / k) + 1`, for i = 1 … k;
  - a passage that has to be replaced is replaced by the next usable stanza after it in the same work, then by the reserve works, in their written order.

**Source:** Project Gutenberg, from your local Kiwix copy (`/Volumes/ExtSSD/ProjGuten/gutenberg_en_all_2025-11.zim`). Each book was saved with `zimprobe` and research/23's `html2text` (SHA-256 `bfc3b831…`) into `r27-gold/books/` (40 files; their fingerprints are in `r27-gold/overlap/books.sha256`). Only verse lines are used: no Gutenberg header, licence or branding. No downloads.

### Not used anywhere before: the overlap check (done 2026-12-04, before any passage was picked)
**Every candidate work, and every line of every candidate book, was checked against everything this project has touched.**

**What was searched** (1,730 sources, 31.2 MB):
- **every text file git has ever stored for this repo:** all branches (`master`, `beat-view`, `rhyme-panel`, `folder-lock` and the `origin/*` copies), all history, deleted files and unreachable objects. That's 524 stored files, so it covers `research/probes/`, every research note, the app source and the self-tests;
- the working files of the three other worktrees and of the ExtSSD clone, **read only**. Nothing was built, run or changed there;
- all of `marginalia-build/pdtext/`: the essay corpus, `zim-verse/`, `zim-verse-dev/` and `zim-verse2/`. Also `scansion2-test/`, `reviews/`, `zimtext/`, and the notes and sources of `promptprobe/` and `demo/`.

**How:**
- Every line was cut to lower-case letters and spaces.
- Each candidate line was split into 5-word runs (a line of 3–4 words was kept whole), and every run was looked up in the searched text.
- A **whole-line hit** means every run of the line was found somewhere.
- The tool is plain awk (`overlap/overlap.awk`). It checked **208,990 lines** from the 40 candidate books, whole books and not just the chosen poems.
- `git grep` on each of the 7 branch refs and `git log --all -S` were also run for every work's title. The only title hits were a catalogue row with no text, short titles found only inside longer words, and mentions inside development texts. Each is logged.

**Check that the check works:** it finds what it should.
- One candidate book shares most of its poems with a development file: 1,949 whole-line hits. Only three poems from that book are candidates, and they have none.
- A spent spot-check poem printed next to one candidate is found in the development files.
- A rejected anthology is found to hold a development poem.

**What it found inside the chosen poems:**
- **One section of one candidate work** is printed in one of research/22's development files. That section is ruled out.
- **One chance 6-word match** with an essay in the corpus.
- **Short lines of 3–4 words** that are stock phrases (speech tags, short questions, common phrases), found in the essay corpus and elsewhere; the same kind in the free-verse books.
- **Rule:** any stanza with a whole-line hit, of any length, can't be picked. That is stricter than needed, but simple.
- **Also ruled out by name:** works that a project file quotes even one line of (for example, one work has a line quoted in a code comment in `Scansion.swift`), works in a development file or used by research/25, an anthology that holds a development poem, works whose layout can't give clean stanzas, and stanza forms with no label (lines taking turns between two beat counts outside common metre). 10 works were rejected for these reasons, and 12 more couldn't be used because they aren't in the ZIM. All are logged in `candidates.md` so nobody re-adds them.
- **Not searchable:** research/25's verifier hand-scanned 30 lines (`handscan.tsv`) that aren't on disk. Its works are named in research/25, so they are excluded by name. None is a candidate.
- **One late commit:** `94b8f45` (encryption notes) landed on `master` a minute after the search was taken. Its three files were checked the same way: one chance 4-word hit. The stanza it touches can't be picked.

**The extractor repeats the line check on every picked passage**, against a search built fresh that day, and logs it before any labelling.

**Fingerprints (SHA-256) of the off-repo planning files, as committed now:**

| File in `r27-gold/` | SHA-256 |
|---|---|
| `candidates.md` (works, allotments, picking rule, reserves, overlap log) | `748b1fc8024ba250c754d8d93e8caf1f075f0cf35da27507d9a01ee77c8e3450` |
| `overlap/overlap.awk` (the line check) | `6aeee68c72773b6d71873fae89d0b48b65eb73143d92e691c24da37e18647d43` |
| `overlap/build-corpus.sh` (rebuilds the searched text) | `b814aa57cccf95149441929ab7f61f616ede355947001781b364dd2a37d7ed5b` |
| `overlap/corpus.txt` (the searched text, 1,730 sources) | `9373240ca4c327508021bb2910fe0a14a4b672453e1210c68371523d508319ca` |
| `overlap/candidate-lines.tsv` (208,990 lines checked) | `79cc63cdc460c53bfdf4fd78879c4db6bfab209a7ca68b1e16bab4e59a43225e` |
| `overlap/hits.tsv` (every line with any hit) | `7b646e3d82c68b3122715150fc7c24a8e95bb17ece97d2a2b3cbeea04d94366a` |
| `overlap/summary.txt` (per book) | `628d6e9a423a9a612e34116d9584db986291e3e48fae0ef8165881a567603ef1` |
| `overlap/hits-addendum-94b8f45.tsv` | `774d25fcd5abd0b5ac9e8d40a68ce5a3bc032fd83638b9fe1e71350bfaec45b8` |
| `overlap/books.sha256` (fingerprints of the 40 saved books) | `8ba49019734fea17383f8abc080e8481f9365b848b5df16b167829ffea9f8a58` |
| `overlap/corpus-titles.tsv` (title and author search) | `262816e19db18de62b6654feb245035abb19150a7c3cfef9070413c216ac0f61` |
| `overlap/gitgrep-titles.txt` (`git grep` per branch, `git log -S`) | `9163ed92dc80e945428ac657a80c1e1519a6a65f880f90d918cb245973ce309a` |

## Steps and roles
Each role is a separate agent. Each writes a log of what it opened and what it didn't. research/23's labeller B left no log; this time a missing log stops the step.

| Step | Who | Opens | Never opens |
|---|---|---|---|
| 1. Plan (this note, `candidates.md`) | planner (this session) | the candidate books, the repo, the searched text | — |
| 2. Extract | extractor | `candidates.md`, `books/` | `app/` source, any scanner output |
| 3. Label | labellers A and B, separately | only `passages.txt` and the label rules below | `candidates.md`, `books/`, each other's labels, `app/`, scanner output, CMUdict, published scansions or descriptions of a work's meter |
| 4. Reconcile | reconciler | `passages.txt`, A's and B's labels and reasons | `app/`, scanner output, CMUdict, published scansions |
| 5. Build the sure rule | builder | the development data below, `app/` | **anything in `r27-gold/`**; never runs anything on the test passages |
| 6. Score (one run) | scorer, not the builder | the frozen binary, `passages.txt`, the gold | — |
| 7. Verify | independent verifier | everything | — |

**The planner has read the candidate books, so the planner may not change `Scansion.swift` for research/27.**

### 2. Extraction
- Before anything else, the extractor checks every book's SHA-256 against `overlap/books.sha256`.
- It counts each work's stanzas, marks which are usable (rules above), picks passages by position, and re-runs the line check on every picked line. It uses Swift, awk or plain shell only.
- **Outputs:**
  - `passages-master.tsv`: id, work, stanza number, line range, passage text. This file maps each id to its work.
  - `passages.txt`: what the labellers get. Each passage has its id and its lines, nothing else: no work, no author, no expected meter. The ids `p001`–`p120` follow a shuffled order (sorted by each passage's SHA-256), so free and metrical passages are mixed together.
  - An extraction log with counts, checks, every skip and its reason, and the extractor's blindness statement.
- If a book's hash, a line range or a stanza count doesn't match what `candidates.md` says, extraction stops and the problem is reported. Nothing is substituted silently.
- **The SHA-256 of `passages-master.tsv` and `passages.txt` is committed into this note before labelling starts.**

### 3. Labelling (two blind labellers)
Each labeller, alone, gives every passage:
- a **kind:** `iambic`, `trochaic`, `anapestic`, `dactylic`, `common metre`, `free` or `mixed`;
- **beats per line** (1–8) for the four families;
- an **optional alternate**, in the same form, only where a second reading is just as standard (a headless iambic line read as trochaic, say, or ballad metre that could be read as plain iambic 4 and 3);
- a **one-line reason.**

Common metre covers single (4 lines) and double (8 lines) stanzas and loose ballad metre with extra light syllables. The labellers don't look the works up and don't read about them.

### 4. Reconciliation and replacement
- **A and B agree:** that is the label.
- **They differ:** the reconciler proposes one label, with a written reason, and may give the other reading as the declared alternate.
  - At most **15 of the 100 metrical labels** may carry an alternate (as research/23).
  - Free-verse labels carry none.
- **Then A and B each accept or reject the reconciled label, on their own.** If either rejects it, the two can't agree after reconciliation, and **the passage is replaced** by the rule in `candidates.md`. The replacement goes through steps 2–4 the same way.
- A metrical passage whose reconciled label is `free` or `mixed` is replaced.
- A free-verse passage is replaced only on the narrow rule above.
- Every replacement is logged with its reason. Replaced passages are kept and reported, without a bar.
- **Agreement before reconciliation** (whole label, and family alone) is reported.
- **Gold fingerprint:** the SHA-256 of the final `gold.tsv` (id, kind, beats, alternate, reason; 120 rows) is committed into this note **before the code freeze**. The frozen commit must have that commit as an ancestor in git.

### 5. Development data (a closed list; the builder may tune only on this)
- research/22's sets: [probes/scansion/](probes/scansion/) (test lines, A, B, gold, runs).
- research/23's sets: [probes/scansion2/](probes/scansion2/) (120 lines, their windows, gold, runs). **These 120 windows are where the old detector failed:** 8 Crane windows named and 3 metrical windows wrong. They're the obvious place to start.
- research/25's sets: [probes/scansion-fixes/](probes/scansion-fixes/) (named checks, baseline and frozen runs, the two 40-line passages).
- [probes/scansion-dev/](probes/scansion-dev/): `dev-src.txt`, `dev-lines.tsv`, **`dev-v2.tsv`**, `family-dev.tsv`, **`verifier-hard-r23.tsv`** and `-extra.tsv`, `verifier-spotcheck.txt`, and the scripts.
- The whole texts already saved for those probes: `marginalia-build/pdtext/zim-verse/`, `zim-verse-dev/` and `zim-verse2/`. These are spent or development works, never test material. The builder may cut its own development passages (whole stanzas) from them and label them as development labels: one labeller, logged, never counted as evidence.
- Made-up lines and phrases for self-tests.

**Nothing else.** The builder may not bring in any other public-domain verse for tuning or self-tests. The builder can't see the candidate list, so a closed list is the only way to be sure it doesn't tune on a candidate.

## Rules for the builder
- Code changes only in `Scansion.swift`, the scan and detect commands of `marginalia-pronounce`, and the Scansion section of `marginalia-selftest`, on `master` in `/Users/home/Claude/marginalia`.
- Build only the products `marginalia-pronounce` and `marginalia-selftest`: `cd app && DEVELOPER_DIR=/Library/Developer/CommandLineTools swift build -c release --scratch-path /Volumes/ExtSSD/Claude/marginalia-build/c2-build --product <name> --disable-automatic-resolution`. Never the app target, never `bundle.sh`.
- Never edit, build in, commit in or check out the other worktrees.
- Swift, awk and plain shell only; no Python anywhere. No downloads, no new dependencies, no GPL code. No AI models in the app: `NLTagger` is allowed; `NLEmbedding` and `NLContextualEmbedding` are not.
- **Blindness:** never open `r27-gold/`, never run anything on the test passages, never put their words in code. The builder's log says so.
- **One call for the app.** The sure rule is one function the beat view will call with a passage (its lines). It returns either a named meter (family and beats, or common metre) or "not sure".
  - `marginalia-pronounce` gets a command that runs **that same function** on a file of passages (blank-line separated, each with its id). For each passage it prints a row: `id`, `call` (for example `iambic:5`, `common`, or `none` for not sure), and `ms` (detection plus scan, timed as above).
  - Nothing else in the scored path may differ from what the app calls.
- **Scans must not regress.** If the sure rule touches anything a scan uses, `sh probes/scansion-fixes/score-regression.sh all <dir>` then `compare frozen <dir>` must show **zero right→wrong** in every set. Any right→wrong is fixed before the freeze. `marginalia-selftest` must be ALL PASS. New Scansion self-tests cover the sure rule (on development material and made-up lines only).
- **Freeze:** the code is frozen at a commit after the gold fingerprint commit. Its hash is recorded here before the scored run. Commits end with the trailer `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>` and are pushed to `origin master`.

## The scored run (one run)
- The scorer builds the frozen commit (the two products only), checks `gold.tsv`, `passages.txt` and `passages-master.tsv` against their committed fingerprints, then runs the new command once on all 120 passages.
- It then scores the output with awk against `gold.tsv`. It reports:
  - bar 1: how many free-verse passages got a meter named;
  - bar 2: how many metrical passages got a meter named, how many were correct, and how many were wrong;
  - speed: the slowest passage, plus the five development runs on each 40-line passage.
- **A second awk pass**, written separately, re-scores from the raw output. Both must give the same counts.
- A second full run must give the same calls (timing apart). Otherwise the result isn't repeatable, and that is reported.
- **This run is the result.** If a bar fails, the verdict is FAIL. A fix after scoring is tuning on the test set: its re-run is reported as "tuned on research/27", never as a pass. These 120 passages then become development data, and a new attempt needs new passages and a new note. Until a pass, the panel stays "you pick".
- **Reported without a bar:**
  - per kind, per beats per line and per work: how many named, correct and wrong;
  - every wrong or false name, with the passage's label;
  - every not-sure metrical passage;
  - the replaced passages' calls;
  - the old detector (`4158bed`'s window detection) on the same 120 passages, for comparison;
  - labeller agreement;
  - timing per passage.
- The passages, gold, logs and raw output are copied into `research/probes/sure-meter/` with the results.

## Independent verifier
- A separate agent rebuilds the frozen commit from `git archive` (outside the repo) and re-runs the 120 passages.
- It re-scores with its own awk, finding columns by header name and not using the scorer's script.
- It checks:
  - every fingerprint in this note;
  - that the gold fingerprint commit is an ancestor of the frozen commit;
  - that the bars commit (this one) came before any change under `app/`.
- It re-runs the overlap check on the 120 passages against a search rebuilt with `overlap/build-corpus.sh`.
- It reads every role's blindness log, re-checks a sample of labels by ear against the label rules, and re-times the speed.
- Its findings are added under "Verification". Anything it corrects is marked as corrected.

## Known limits (stated now)
- **All labellers, the reconciler and the verifier are Claude**, not a human prosodist. They can share blind spots. Meter labels are partly judgement.
- **20 free-verse passages is a small set.** "At most 1 of 20" can pass with a true false-name rate as high as about 1 in 4 (95% upper bound).
- **The planner read the candidate books** to check them and to find where each poem starts. That's why the planner may not build. Passages are still picked by position, never by words.
- **The family split is the planner's guess.** The labels decide, so the final count per family may not be 20 each, and there's no re-balancing.
- **Only whole stanzas from the start of the stanza** are tested (the first 40 lines of a long one). The app also scans selections and 40-line windows around the cursor. Common metre is counted from the stanza's first line, as the app does.
- **English metres only:** the four families and common metre. Accentual, sprung, syllabic and mixed-meter stanzas aren't covered; mixed stanzas are replaced, not tested.
- **Some candidate works share an author or a Gutenberg edition with development works.** No candidate's lines were found in the project. Sharing a poet's habits may still make them a little easier than truly unseen verse.
- **Old editions:** Gutenberg texts can have typos and old spellings. Words not in CMUdict make detection harder. That can cost bar 2 coverage, and the sure rule must not let it cause a wrong name.
- **`NLTagger` can change between macOS versions.** The results hold on macOS 27.3 (26C5056a) only. Speed is timed on this Mac only.
- **"Sure" is the app's decision, not the truth.** A passage named correctly can still have individual lines scanned wrong. The scans' own evidence stays research/23's 91/100 and research/25's regression check.
- `Pronounce.swift` belongs to the rhyme work and may change after a rhyme merge. Any such merge before the freeze needs research/25's regression re-run and a re-check that the sure rule's development numbers haven't moved.

## Gold fingerprint (committed before the freeze, 2026-12-04)
The test set is labelled and reconciled. The passages and labels stay in `r27-gold/` until the scored run. This section holds counts and fingerprints only.

**Final test set: 120 passages.**

| Label | Passages |
|---|---|
| iambic | 18 |
| trochaic | 21 |
| anapestic | 19 |
| dactylic | 21 |
| common metre | 21 |
| **metrical, total** | **100** |
| **free verse** | **20** |

**Agreement before reconciliation** (labellers A and B, on the first 120 passages):
- family and beats per line: **114 of 120 (95.0%)**;
- family alone: **114 of 120 (95.0%)**;
- the whole label, alternate included: 109 of 120 (90.8%).

**Replaced: 5 passages.** 3 metrical passages were labelled mixed or couldn't be agreed. 2 free-verse stanzas were ones both labellers, on their own, said keep one regular meter, and the reconciler agreed. On the way, 10 more stanzas were tried as replacements and ruled out by the same rules.
- **Two departures from the plan, stated plainly.** A and B couldn't be asked to accept or reject the reconciled labels. So a reconciled label counted as agreed only if **both** had already written it down, as their label or their alternate. The reconciler labelled the 5 replacements alone; there was no second labeller.
- Every decision and every stanza tried is logged off-repo (`r27-gold/reconcile-log.md`, `r27-gold/reconcile/`). The new passages passed the overlap check: 0 whole-line hits.

**Fingerprints (SHA-256):**

| File in `r27-gold/` | SHA-256 |
|---|---|
| `passages.tsv` (final 120) | `df394f136b241b1e4f6df5c60b1dce9fb5fe62cc2e0eca5eeed950c714799283` |
| `gold.tsv` (id, kind, beats, alternate, reason; 120 rows) | `a103dff4d06562a4aa86edf637b7cc9c2a802fb3cd93b095b86d6901fec44dbb` |

The code freeze must come after this commit, and this commit must be its ancestor in git.

## Pre-run record (written before the scored run, 2026-12-04)
**Frozen commit: `b7e63c4206805af0db12dd42b15998ce026c7cfc`** (`b7e63c4`, pushed to `origin master`).
- The gold fingerprint commit `290a0fa` is its parent, so it is an ancestor (checked with `git merge-base --is-ancestor`).
- It holds the sure rule (`MeterScanner.detectPassage` and `detectAndScanPassage` in `Scansion.swift`, settings
  `sure…`), the command `marginalia-pronounce detect-passage`, the self-tests, and the scorer
  ([probes/sure-meter/](probes/sure-meter/): `score-r27.sh`, `score-a.awk`, `score-b.sh`). Nothing else.
- **The scored run:** build the two products from that commit, then
  `sh research/probes/sure-meter/score-r27.sh <r27-gold/passages.tsv> <r27-gold/gold.tsv> <outdir>`. It checks both
  fingerprints above, runs the passages twice, and scores them with two scorers written apart. It says
  **NOT VALID** and exits 1 if the two scorers' counts differ or the two runs differ. Either scorer stops with an error
  if it can't read a label exactly.

**What the frozen code was checked against (development data only; nobody who changed the code opened `r27-gold/`):**
- **Self-tests:** `marginalia-selftest` **ALL PASS, 584 checks**, 27 of them for the sure rule.
- **Scans unchanged:** research/25's regression gives 0 right→wrong in every set and 14/14 named checks. Every
  `batch-scan` column except the time is byte-identical to the frozen `4158bed` run.
- **Speed:** detection plus scan of a 40-line passage, each run a fresh process: 96–101 ms (Andromeda) and 80–84 ms
  (Whitman). The slowest development passage took 105 ms. All under 250 ms.
- **Development numbers.** "In-sample" means the thresholds were tuned on those passages. "Held out" means stanzas of
  the same works that weren't used for tuning. The labels are the builder's, one per work: development labels, not
  evidence.

| Development set | Free verse named (false) | Metrical named | Named wrong |
|---|---|---|---|
| 562 stanzas (in-sample) | 0 of 158 | 283 of 335 | 0 |
| research/23's 120 windows (in-sample) | 0 of 20 | 65 of 87 | 0 |
| 1,286 held-out stanzas | 1 of 289 | 848 of 886 | 0 |
| 516 three-line passages (added after the review) | 0 of 82 | 238 of 344 | 0 |

- **Review before the freeze:** an independent review found 8 problems. All 8 were real and all 8 were fixed before
  this freeze:
  - 3-line passages could be named common metre;
  - scorer A could count iambic 4 as right on a "4 and 3" label;
  - the development numbers were in-sample only;
  - a blank line after every line lost the meter name and gave a false reason;
  - a title above the poem stopped the name;
  - a stanza in another meter could ride along with the rest;
  - more lines of the same poem could take the name away;
  - two doc comments sat on the wrong setting.

  What changed, and what each fix cost, is in [probes/sure-meter-dev/README.md](probes/sure-meter-dev/README.md)
  ("Review fixes"). None of the fixes changed a single call on the in-sample or held-out stanzas. Those are all one
  stanza with no title, which is what the test passages are.
- **The builder's log and blindness statement** are in the same README.

---

## Results
**Verdict: PASS.** Both bars hold and the speed requirement holds. The beat view may name a meter on its own when the
sure rule says it is sure. Bar 2 passed by **one passage** (71 named, 70 needed), so this is a narrow pass, not a wide one.

**The scored run:** one run, 2026-12-04 13:01 EST, by the scorer (who did not change the code). Apple M1 Pro,
macOS 27.3 (26C5056a), release build.

### Checks before the run
- **Frozen commit:** `b7e63c4206805af0db12dd42b15998ce026c7cfc`. `git diff b7e63c4 -- app/` is empty, and nothing under
  `app/` was uncommitted. The gold fingerprint commit `290a0fa` is its ancestor (`git merge-base --is-ancestor`).
- **Binaries match the frozen code:** both `c2-build` release binaries (`marginalia-pronounce` 12:58:23,
  `marginalia-selftest` 12:58:47) are newer than every file under `app/` (newest: `Scansion.swift`, 12:57:55). A build
  of the two products right before the run had nothing to relink. `marginalia-pronounce` SHA-256
  `da5d8017a4bc7ef51f1d3d035618c5efa5464d30e844566465fe00aedb1092e6`.
- **Fingerprints:** `passages.tsv` and `gold.tsv` match the Gold fingerprint section. The scorer checked them itself,
  and so did I. All 11 planning-file fingerprints above also match, plus all 40 saved books (`overlap/books.sha256`).
- **Nobody ran the frozen code on the test passages before this run.** The scratch runs from before the freeze used
  research/23's development windows (ids `q001`–`q120`), not these passages (`p…`).

### The bars
| | Bar | Needed | Got | Holds? |
|---|---|---|---|---|
| **1** | Free verse: meters named on 20 free-verse passages | at most 1 | **0 of 20** | **yes** |
| **2** | Metrical: passages named | at least 70 of 100 | **71 of 100** | **yes** (by 1) |
| **2** | Metrical: named wrong | 0 | **0** (71 of 71 correct) | **yes** |
| speed | Slowest passage, detection plus scan | under 250 ms | **87.3 ms** (`p022`, 40 lines) | **yes** |

- **Free-verse passages that got a meter named: none.** All 20 got "not sure":
  `p005 p019 p024 p028 p036 p037 p038 p041 p042 p046 p059 p083 p085 p101 p105 p107 p114 p115 p122 p125`
  (H.D., *Some Imagist Poets*, Whitman, W. C. Williams and Lola Ridge, 4 each).
- **Metrical passages named wrong: none.**
- **One correct name counted only through a declared alternate:** `p017` (labelled common metre, alternate iambic 3)
  was named **iambic 3**. The rules count that as correct. Without the alternate it would have been a wrong name and
  bar 2 would have failed. 12 of the 100 metrical labels carry an alternate (the limit was 15).
- **Named:** 71 of 100. Not sure: 29 of 100. Not sure is never wrong; it just means you pick, as now.
- **Repeat and cross-check:** the run was done twice in a row, and the calls were identical (timing apart). The two
  scorers, written apart (`score-a.awk`, `score-b.sh`), gave the same counts. The run is valid (exit 0).

### Speed
- **In the scored run** (all 120 passages in one process, index load timed apart at 6.7 ms): slowest **87.3 ms**
  (`p022`, 40 lines), average 16.9 ms.
- **Each passage in its own fresh process** (timing only, so the tagger's warm-up lands on every passage): slowest
  **102.5 ms** (`p022`, 40 lines). Every call was byte-identical to the scored run.
- **Development check, five fresh runs each:** Andromeda 40 lines 96.0–102.1 ms, Whitman 40 lines 79.6–82.0 ms.
- All under 250 ms.

### Per kind and per beats per line (no bar)
| Label | Named | Correct | Wrong | Of |
|---|---|---|---|---|
| iambic | 17 | 17 | 0 | 18 |
| trochaic | 14 | 14 | 0 | 21 |
| anapestic | 9 | 9 | 0 | 19 |
| dactylic | 16 | 16 | 0 | 21 |
| common metre | 15 | 15 | 0 | 21 |
| **metrical, total** | **71** | **71** | **0** | **100** |

| Beats per line | Named | Of |
|---|---|---|
| 2 | 0 | 2 |
| 3 | 4 | 5 |
| 4 | 15 | 22 |
| 5 | 15 | 16 |
| 6 | 16 | 26 |
| 8 | 6 | 8 |
| common metre | 15 | 21 |

**Weakest spot: anapestic, 9 of 19.** All 7 passages of one long anapestic-6 poem got "not sure", and so did 4 of
5 passages of one common-metre ballad.

### Per work (no bar; named of tested)
| Work | Label(s) | Named |
|---|---|---|
| A. E. Housman, *A Shropshire Lad* | common, iambic 4, trochaic 4, iambic 3 | 3 of 4 |
| A. H. Clough, *Amours de Voyage* | dactylic 6 | 4 of 6 |
| A. H. Clough, *The Bothie of Tober-na-Vuolich* (incl. reserve) | dactylic 6 | 7 of 8 |
| E. B. Browning, *Lady Geraldine's Courtship* | trochaic 8 | 3 of 4 |
| E. B. Browning, *Sonnets from the Portuguese* | iambic 5 | 4 of 4 |
| Goldsmith, *The Hermit* | common | 3 of 4 |
| *Kalevala*, tr. J. M. Crawford | trochaic 4 | 4 of 4 |
| Longfellow, *The Wreck of the Hesperus* | common | 3 of 4 |
| Longfellow, tr. Tegnér, *The Children of the Lord's Supper* | dactylic 6 | 5 of 5 |
| Macaulay, *Horatius* (incl. 2 replacements) | common | 1 of 5 |
| Poe, *Ulalume* | anapestic 3 | 3 of 4 |
| R. Browning, *A Toccata of Galuppi's* | trochaic 8 | 3 of 4 |
| R. Browning, *One Word More* | trochaic 5 | 4 of 4 |
| R. Browning, *The Lost Leader* | dactylic 4 | 0 of 1 |
| Robert Frost, *North of Boston* (incl. 1 replacement) | iambic 5 | 3 of 4 |
| Southey, *The Cataract of Lodore* | dactylic 2, anapestic 2 | 0 of 2 |
| Samuel Woodworth, *The Bucket* | anapestic 4 | 3 of 3 |
| Shakespeare, *The Phoenix and the Turtle* | trochaic 4 | 0 of 4 |
| Tennyson, *In Memoriam A. H. H.* | iambic 4 | 4 of 4 |
| Thomas Campbell, *Exile of Erin* | anapestic 4 | 0 of 1 |
| Thomas Campbell, *Lochiel's Warning* | anapestic 4 | 3 of 3 |
| Thomas Hardy, *The Darkling Thrush* | common | 3 of 3 |
| William Morris, *The Story of Sigurd the Volsung* | anapestic 6 | 0 of 7 |
| Wordsworth, *Lucy Gray* | common | 4 of 4 |
| Wordsworth, *Michael* | iambic 5 | 4 of 4 |
| H.D., *Sea Garden* | free | 0 of 4 |
| *Some Imagist Poets* (1915) | free | 0 of 4 |
| Whitman, *Drum-Taps* (incl. 1 replacement) | free | 0 of 4 |
| W. C. Williams, *Al Que Quiere!* | free | 0 of 4 |
| Lola Ridge, *The Ghetto* (incl. 1 replacement) | free | 0 of 4 |

**Every not-sure metrical passage**, with its label and the reason the panel gives, is listed in
[probes/sure-meter/scored-run/verdict.txt](probes/sure-meter/scored-run/verdict.txt) (29 passages).

### Not done in this step (left for the independent verifier)
- The old detector (`4158bed`'s window detection) on the same 120 passages. That needs a second build of old code,
  and this step may only build the frozen products into `c2-build`.
- The calls on the 5 replaced passages.
- Labeller agreement is already reported above (Gold fingerprint section): 114 of 120 on family and beats.

### Files
In [probes/sure-meter/](probes/sure-meter/):
- `scored-run/`: `run1.tsv` and `run2.tsv` (raw output), `run1.err`, `run2.err`, `score-a.txt`, `score-b.txt`,
  `verdict.txt`, `by-passage.tsv` (work, id, label, alternate, call, lines, ms), `fresh-process-timing.tsv`,
  `dev-speed-5x2.txt`.
- `gold/`: the test set, copied now that the freeze has happened: `passages.tsv`, `passages.txt`, `gold.tsv`, both
  labellers' labels and logs, the reconcile log and folder, the extraction and overlap logs, `candidates.md`, and the
  `overlap/` files. **Left out** because they are large or are whole book text: `books/` (33 MB),
  `overlap/corpus.txt` (30 MB) and the two copies of it in `recheck-A/` and `reconcile/`, and
  `overlap/candidate-lines.tsv` (11 MB). They stay in `marginalia-build/data/r27-gold/`. The two overlap files'
  fingerprints were re-checked there and match.

### What this means for the app
- The beat view may now say "iambic 5" (or another meter) by itself **when the sure rule is sure**. It did that on
  71 of 100 new metrical stanzas, with no wrong names, and on none of 20 free-verse stanzas.
- On the other 29 it says nothing and you pick, as now. Your own pick always wins.
- **Limits still stand** (see Known limits): the labels are Claude's, 20 free-verse stanzas is a small set, and the
  pass on bar 2 had a margin of one passage.

## Verification (independent, 2026-12-04)

Two verifiers each rebuilt the frozen code (b7e63c4) on their own, re-ran it and scored it with their own awk scorer. **Every number above reproduces.** The verdict stands: PASS.
- Free verse: 0 of 20 named.
- Metrical passages: 71 of 100 named, 0 wrong.
- Slowest passage: 92–104 ms in a fresh process.
- The research/25 regression: 0 right→wrong.
- The binary's fingerprint matches (da5d8017…).
- No test line appears in the code or in the development data.

**How narrow the pass is:**
- The coverage bar passed by one passage. p017 counts as correct only through its declared alternate (iambic 3). That alternate was declared before the freeze, by blind labeller B as their main label and by labeller A as A's alternate.
- At 95% confidence, coverage is between 61.5% and 79.0%. A fresh draw of passages could fall below 70.
- Loosening each "sure" threshold by 10% still gives 0 wrong. Making the cost ceiling 10% stricter drops coverage to 65.
- 16 of the 71 named passages come from works close to the development data (Longfellow, Tennyson, the Kalevala).
- Where it holds back most: all 7 anapestic-6 passages from Sigurd, and 4 of 5 Horatius passages, got "not sure".

**Process slips this note did not state (none changes a count):**
1. **Labeller A was not blind.** A also picked the passages, so A had read the candidate list, the books and the planner's guessed meters. This was a fault in how the workflow was set up (Claude's), not in the labelling itself. The mitigation: every one of the 71 named calls matches blind labeller B's own reading. B did see the work names for p001–p005, and recognised many works from general knowledge.
2. **The 5 replacement passages were labelled by the reconciler alone, who was not blind.** None of them was named.
3. **The passage fingerprint was not committed before labelling,** although the plan said it would be. The hashes were logged off-repo, and they match passages-v1.*. passages.tsv was fingerprinted before the freeze.
4. **The work counts drifted.** 25 metrical works were used, not 24. *The Lost Leader* and *Exile of Erin* gave 1 passage each, and *The Bothie* gave 8. The extraction log records this.
5. **The reconciler alone dropped 9 free-verse replacement stanzas.** The plan's rule needs both labellers to agree on a drop. Both free-verse replacements that were used got "not sure".
6. **The tercet count is wrong in the pre-run table.** It should read 238 of 394, not 238 of 344: the 50 common-metre tercets are labelled "x", and all of them got "not sure". The named share is 60%, not 69%.

**The old detector, for comparison (approximate; 4158bed was not built).** On the same 120 passages, the old window detection named 3 of 20 free-verse passages and 87 of 100 metrical ones. Of those 87, 3 were outright wrong, and 15 more were common metre named as iambic 4. The "sure" rule's "not sure" answers are what remove those errors.

**Calls on the 5 replaced passages (no bar):**
- p077 was named iambic 3. That is A's alternate reading; B called it mixed.
- p110 was named iambic 4. It is a free-verse-book stanza that both labellers heard as iambic 4. Kept as free verse, bar 1 would have been 1 of 20, which still passes.
- p012, p070 and p090 got no meter.

**Lesson for the next probe:** the agent that picks the passages must never also label them. Give each role its own agent, and write into its prompt the files it may open.

Full reports: `marginalia-build/reviews/r27-result.json` (ExtSSD).
