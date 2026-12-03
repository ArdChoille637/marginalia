# Development labels relabelled to conventions v2 (research/23, rule 5) — 2026-12-03

**Output:** [dev-v2.tsv](dev-v2.tsv), 357 rows: the 257 development lines of [dev-lines.tsv](dev-lines.tsv) (`source` = `dev`) and research/22's 100 spent test lines with their gold, from [../scansion/scans.tsv](../scansion/scans.tsv) (`source` = `r22`). Columns: `id family meter_given line window scan alternate source`.

**Conventions:** [research/23, "Hand-scan conventions v2"](../../23-scansion-probe-2.md). A scan was changed only where a v2 amendment (v2-a rule 4 inversions and the order of demotion and promotion, v2-b particle/interjection/adverb/existential-*there* classes, v2-c neutral two-syllable prepositions, v2-e accent marks and `&`, v2-g `--`) or a gold-quality note in [research/22](../../22-scansion-probe.md) required it. Every other scan is copied unchanged. `dev-lines.tsv`, `dev-src.txt` and every research/22 file are untouched.

## Blindness
- **Opened:** research/23 and research/22 (both notes in full), `dev-lines.tsv`, `dev-src.txt` (for its header and section notes), `../scansion/scans.tsv`, `../scansion/scan-labelling-log.md`, and the rows of `scan-A.tsv` and `scan-B.tsv` for the six lines named in research/22's gold-quality notes (c016, c024, c027, c060, c070, c072).
- **Not opened:** no Swift source under `app/`, no marginalia binary run, no CMUdict, no `run-scan.tsv`, `score-scan.tsv` or other scanner output, no published scansion. Nothing in `scansion2/` or `pdtext/zim-verse2/` was read, listed or searched, and no test work named in research/23 was opened. `build-dev.swift`, `score.swift`, `detect-sim.swift`, `family-dev.tsv` and `verifier-spotcheck.txt` weren't opened either.
- **Disclosed exposure:** research/22's Results section, which the task named as an input, quotes the frozen research/22 scanner's output for its 23 beat misses (the "Got" column). The `dev-src.txt` header also says that three dev labels (r13-02, r17-02, r14-02) were edited "with the scanner's output in view". Several r22 labels below now agree with that quoted output (c007, c018, c037, c043, c044, c056, c070, c072). Each one follows from a written v2 amendment that research/23 had already adopted from research/22's analysis (for example, v2-b names *And there lay the steed* as existential *there*). None was set by matching output. The three header-flagged dev labels were re-derived from v2 alone (see "Reviewed, no change").
- **Method:** each line was read aloud by ear and checked against the written rules: first marks (polysyllables by rule 2, content monosyllables `/`, function words `x`), then demotion of off-beat content monosyllables next to a `/` in the same phrase (phrase edge = punctuation only), then promotion. An awk flagger (scratch only, not kept) listed every content monosyllable with no stressed neighbour in its phrase, every adjacent pair of stresses, and every promotion that doesn't fit. Every flag was judged by hand. No Python was used anywhere.

## Format notes (no scan changed)
- `meter_given` is copied verbatim from each source, so the two vocabularies are mixed: dev uses `iambic pentameter`, `common metre: iambic 4 / 3` and the like, and r22 uses `iambic:5`. They weren't normalised: the dev Mariner lines would need a 4-or-3 call per line.
- **r22 windows:** the separator is changed from ` / ` to ` | `, as in dev-lines.tsv and research/23's test-lines.tsv (research/22 lists "batch-scan splits a window cell on ' / '" as a defect). Window text is otherwise byte-identical, and the separator count matches on all 100 rows.
- `alternate` is empty for dev rows except wb-02 and wb-03 (below). r22 alternates are carried over except where noted.
- dev-lines.tsv already prints dashes as em dashes, so v2-g (`--`) changes no grouping. No line contains `&`, a diaeresis or *-èd*. The only accent mark is *Grand-Pré* (c082, c084), already `//` with *Pré* stressed, so v2-e changes nothing.

## Checks (awk, [dev-v2-check.awk](dev-v2-check.awk))
`awk -F'\t' -f dev-v2-check.awk dev-v2.tsv` gives `rows=357 dev=257 r22=100 alternates=14 (dev 2, r22 12) problems=0`. It checks the header and 8 columns per row. Scans and alternates may contain only `/` and `x` in single-space-separated groups. Groups must equal words (rule 7 with v2-g) for every scan and every alternate. No alternate may equal its scan. Each line must be inside its window, with no ` / ` separator left, and there must be no CR. Separately: the ids are identical to the inputs and in the same order. Columns 2–5 are identical to the inputs, with the r22 window separator normalised as above. A full row diff against the inputs shows exactly the 20 rows below and nothing else.

## Summary
**20 rows changed: 15 scans** (5 dev, 10 r22) and **5 alternates only** (all r22). Two of the dev scan changes also gained an alternate.

| Rule | Scan changes | Rows |
|---|---|---|
| **v2-c** neutral *into* follows the beat | 5 | m2-12, c018, c037, c043, c044 |
| **v2-b** word class (*then*, *ah*, *but* = "only", *now*, exclamative *how*, existential *there*), with v2-a where it decides the mark | 7 | s030-09, r13-06, wb-03, c056, c060, c070, c072 |
| **v2-a** rule 4 on first marks: demotion only beside a `/` in the same phrase, a fronted phrase is no longer a phrase edge | 3 | c007, c085, wb-02 |
| v2-e accent marks, `&`; v2-g `--` | 0 | — |
| **Total** | **15** | |

Of these, five also carry a research/22 gold-quality note: c056 (filed (d)), c060, c070, c072, and the *into* split (c018, c037, c043, c044).

| Alternate change | Rows |
|---|---|
| Dropped: the alternate encodes a reading a v2 amendment rejects (v2-a inversion, v2-b *O*/*no* classes) | c002, c003, c006 |
| Added: a research/22 gold-quality note says the line deserved one | c024, c027 |
| Added: the old scan kept as alternate where v2 moved the main scan on a word-class call | wb-02, wb-03 |

Alternates now: r22 12 of 100 (was 13; cap 15), dev 2.

## Scan changes (15)
| id | Line | Old | New | Rule and reason |
|---|---|---|---|---|
| s030-09 | Then can I grieve at grievances foregone, | `x / x / x /xx x/` | `/ x x / x /xx x/` | **v2-b + v2-a.** *Then* is an adverb, so a content word (v2-b names *then*). Line-initial, beside the line edge and the auxiliary *can* (`x`), it has no `/` beside it, so it keeps its stress as an initial inversion. *can* sits on a beat next to `/`, so it isn't promoted. |
| m2-12 | Into that silent sea. | `/x x /x /` | `x/ x /x /` | **v2-c.** *into* is neutral: the syllable on the beat (*-to*, position 2 of an iambic line) is `/`. This supersedes dev-src's 2026-12-03 note "line-initial 'Into' stays /x". |
| r13-06 | She shall press, ah, nevermore! | `/ x / x /x/` | `/ x / / /x/` | **v2-b + v2-a.** *ah* is an interjection, so a content word. Commas on both sides are phrase edges, so nothing demotes it. |
| wb-02 | I need not have wandered from far Galilee; | `x / x x /x x / /x/` | `x x / x /x x / /x/` (alt = old) | **v2-a, with rule 3.** In *need not have*, *need* is the modal auxiliary (no *-s*, bare infinitive), so it's a function word (`x`). *not* is an adverb; with an auxiliary on each side it has no `/` beside it, so it keeps its stress, and *need* isn't promoted. Under research/22's position reading this made no difference, and under v2 it decides the line. The old scan (*I NEED not*, *need* read as a lexical verb) is a standard performance, so it is kept as the alternate. **Word-class call:** revisit if Michael wants modal *need* treated as stressed. |
| wb-03 | It was but abjuring my creed to efface | `x / x x/x x / x x/` | `x x / x/x x / x x/` (alt = old) | **v2-b + v2-a.** *but* here means "only", so it's an adverb and a content word. Between *was* (copula, `x`) and *ab-* (`x`) it keeps its stress, and *was* isn't promoted. The old scan (*it WAS but ab-JUR-ing*, the headless anapest) is the natural metrical reading, so it is kept as the alternate. **Word-class call**, as above. ti-07 *beheld but the* has the same *but*, demoted next to *-held*, so it doesn't change. |
| c007 | In the old age black was not counted fair, | `x / x / / x x /x /` | `x / x / x / x /x /` | **v2-a.** The reconciler kept *black* stressed because it "opens the clause after the fronted *In the old age*" (reading 2). v2 drops the fronted phrase as a phrase edge: only punctuation counts. So *black* is off the beat, directly after `/` *age* in the same phrase, and is demoted. Then *was* is on a beat between two `x` and is promoted. B's pyrrhic + spondee alternate `x x / / / x x /x /` is kept (rule 9, a spondee reading). |
| c018 | The bride hath paced into the hall, | `x / x / /x x /` | `x / x / x/ x /` | **v2-c.** *-to* is on the beat (position 6). This was A's alternate, dropped in research/22, and the cause of 4 misses (the *into* split). |
| c037 | Sinking down into the water; | `/x / /x x /x` | `/x / x/ x /x` | **v2-c.** *-to* on the beat (position 5, trochaic). |
| c043 | Deep into that darkness peering, long I stood there wondering, fearing, | `/ /x x /x /x / x / x /x /x` | `/ x/ x /x /x / x / x /x /x` | **v2-c.** *-to* on the beat (position 3, trochaic). |
| c044 | Back into the chamber turning, all my soul within me burning, | `/ /x x /x /x / x / x/ x /x` | `/ x/ x /x /x / x / x/ x /x` | **v2-c.** As c043. (*within* was already `x/`, with *-in* on the beat.) |
| c056 | Now, Dasher! now, Dancer! now, Prancer and Vixen! | `x /x x /x x /x x /x` | `/ /x / /x / /x x /x` | **v2-b + v2-a; research/22 gold note (d).** *now* is an adverb (v2-b names it); the "urging particle" class (reconciliation reading 4) is gone. Each *now* has punctuation on both sides, so nothing demotes it. |
| c060 | His eyes—how they twinkled! his dimples how merry! | `x / x x /x x /x x /x` | `x / / x /x x /x x /x` | **v2-b + v2-a; research/22 gold-quality note.** Exclamative *how* is a content word (v2-b's own example). The first *how* follows the dash (a phrase edge) and has *they* (`x`) after it, so it keeps `/`. The second *how* is off the beat directly before *mer-* (`/`) in the same phrase, so it is demoted. |
| c070 | And there lay the steed with his nostril all wide, | `x / x x / x x /x x /` | `x x / x / x x /x x /` | **v2-b; research/22 gold-quality note.** v2-b names this line: *there* before *lay* is existential, a function word. *lay* has `x` on both sides (*there*, *the*), so it keeps `/`, and *there* isn't promoted. Both alignments (headless, or the first beat on *lay*) give the same marks. The old locative-*there* reading isn't kept as an alternate, because v2-b rejects it. |
| c072 | And there lay the rider distorted and pale, | `x / x x /x x/x x /` | `x x / x /x x/x x /` | **v2-b; research/22 gold-quality note.** As c070. |
| c085 | IT was the month of May. Far down the Beautiful River, | `/ x x / x / x / x /xx /x` | `/ x x / x / / x x /xx /x` | **v2-a.** *down* here is a preposition (*down the Beautiful River*), so its first mark is `x`. *Far* (adverb) follows a full stop, so it has a phrase edge on one side and the function word *down* on the other: no `/` beside it, so it keeps its stress. *down* sits on a beat next to `/` *Far*, so it isn't promoted. The research/22 note "Far demoted next to down on the beat" read *down* as stressed. That gives *MAY. FAR down the BEAU-ti-ful RIV-er*, the natural reading. |

## Alternate-only changes (5)
| id | Line | Scan (unchanged) | Old alternate | New alternate | Rule and reason |
|---|---|---|---|---|---|
| c002 | Not mine own fears, nor the prophetic soul | `/ x x / x / x/x /` | `x / x / x / x/x /` | none | **v2-a.** The alternate demotes the line-initial adverb *Not* before the function word *mine*. That is the case "Show the inversion" settles (the same as c013's B alternate, which research/22 already dropped). |
| c003 | O! for my sake do you with Fortune chide, | `x / x / x / x /x /` | `/ x x / x / x /x /` | none | **v2-b.** Vocative and exclamatory *O* is a function word, so the "*O!* stressed as an interjection" reading is no longer a convention reading. |
| c006 | No, Time, thou shalt not boast that I do change: | `/ / x / x / x / x /` | `x / x / x / x / x /` | none | **v2-b + v2-a.** *no* is listed as a content interjection, and the line edge and the comma after it are both `x`, so it keeps its stress. The "weak response particle" class that the alternate used no longer exists. |
| c024 | "God save thee, ancient Mariner! | `x / x /x /xx` | none | `/ / x /x /xx` | **research/22 gold-quality note:** "*God save thee*: GOD SAVE is the natural reading and deserved an alternate." The scan stays: under v2, *God* is off the beat beside `/` *save* and is demoted. The spondee goes in as the alternate (rule 9). |
| c027 | From the Great Bear of the mountains, | `/ x / x / x /x` | none | `x x / / x x /x` | **research/22 gold-quality note:** "A's alternate (GREAT BEAR) was the natural reading." This restores A's alternate exactly as A wrote it (`scan-A.tsv`). The scan is v2-consistent and stays. |

## Reviewed, no change (judgement calls, for the record)
- **r13-02, r17-02 (*into* `x/` mid-line), r14-02 (*Seraphim* `/x/`)**: the three dev labels edited with scanner output in view (dev-src header). Re-derived from v2 alone. *into* has *-to* on the beat in both lines, so v2-c gives `x/`. *Seraphim* comes out `/x/` whichever syllable is primary, because *Ser-* and *-phim* are both on beats (rule 2: a primary is always `/`, a secondary is `/` on a beat). All three are unchanged.
- **s029-03 *deaf heaven*** `/ /`: *heaven* is elided to one syllable (rule 5) but is a polysyllable, so rule 2 keeps its primary. Rule 4 demotion doesn't apply. Unchanged.
- **s029-09 *Yet*, r15-03 *yet***: read as the conjunction ("nevertheless"), so a function word. If they were read as adverbs, s029-09 would become `/ x x / x / // x/x`.
- **r15-05 *Is there—is there balm*, c093 *Was there a man*, c053 *there arose***: existential *there* in an inverted question, or before a verb that isn't *be*/*come*/*lie*. Read as existential (function word) by sense. In c053 *there* is demoted beside *lawn* either way. Unchanged.
- **wb-08 *Live on***: *on* is the adverb particle (*live on*), a content word, so *Live* is demoted beside it. Unchanged.
- **jd-18 *Let my memory***: *Let* is read as a main verb (imperative), a content word, at the line edge before *my*, so it keeps `/`. Unchanged.
- **m2-17 *Day after day, day after day***: *after* is neutral and *af-* is on the beat, so both *Day*s are demoted beside it. Unchanged.
- **c089** (B's chanted alternate, *league* demoted across the comma): kept. It's a demotion alternate that research/22 allowed under the same "same phrase" rule, and v2 doesn't target it.
- **c016, c002, c046**: research/22 called them "rule-consistent but unnatural". Still rule-consistent under v2, so no change is required.
- **h00-12 *the great lakes***: the same shape as c027, but the gold-quality note names only c027, so no alternate was added.
- No other dev line has a content monosyllable without a `/` beside it in its phrase, or a stressed content monosyllable off the beat beside a `/`, or a promotion that breaks rule 3 with v2-a's line edges. The awk flags were checked line by line.
