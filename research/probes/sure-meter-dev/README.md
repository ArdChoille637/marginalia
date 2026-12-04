# research/27 — sure meter detection: builder's development folder and log

**What this is:** the development work for research/27 step 5 ("Build the sure rule"). The code is in
`app/Sources/MarginaliaKit/Scansion.swift` (`MeterScanner.detectPassage`, `detectAndScanPassage`, the `sure…`
settings), the command `marginalia-pronounce detect-passage`, and the "Sure meter for a passage" self-tests. Nothing
here is test evidence. The scored run uses `../sure-meter/score-r27.sh` and is done by someone else.

**State (2026-12-04):** reviewed, the review's findings fixed (see "Review fixes" below), and **frozen**. The frozen
commit is `b7e63c4`, recorded in research/27 ("Pre-run record").

## Blindness statement (the builder, and the agent that made the review fixes)
- Neither of us opened, listed or read anything in `/Volumes/ExtSSD/Claude/marginalia-build/data/r27-gold/`: not the
  passages, not the gold, not `candidates.md`, not the logs.
- We ran nothing on the test passages. No word of them is in the code or the self-tests.
- What we read about the test set is only research/27 itself: counts and SHA-256 fingerprints. The two fingerprints in
  `../sure-meter/score-r27.sh` are copied from that note.
- We don't know the passages' file layout. So `detect-passage` reads several layouts (see its usage), and both scorers
  stop if the ids, counts or labels can't be read exactly.
- Tuning used only research/27 §5's list: the works already saved in `marginalia-build/pdtext/zim-verse`,
  `zim-verse-dev` and `zim-verse2` (for the review fixes, also Scott's *Marmion* canto introductions, from
  `zim-verse-dev/marmion.txt`); research/23's 120 windows (`../scansion2/test-lines.tsv`); research/25's sets (for the
  regression check) and its two 40-line passages (for timing); made-up phrases.

## Development passages
- **`dev-stanzas.tsv`: 562 whole stanzas** from 19 development works (`works.tsv`). They're cut by the research/27 rules
  (`cut-stanzas.awk`): a stanza is the lines between blank lines or headings; the first 40 lines of a longer one; no
  one-line stanzas. At most 30 per work, picked by position (`pick.awk`). The exceptions are Song of Myself (40), and
  Black Riders and the Mariner (all of them).
- **`r23-windows.tsv`:** research/23's 120 windows (up to 4 lines each) as passages.
- **Labels are ours, one per work, as development labels: one labeller, never evidence.**
  - Mariner: 4- and 8-line stanzas are common metre; other lengths are `mixed`.
  - Hunting of the Snark: `mixed`. Its anapestic lines take turns between 4 and 3 beats, which could be read as
    loose ballad metre or as mixed.
  - Keats's "Fancy": trochaic 4, with iambic 4 as the alternate.
  - Gilpin: common.
  - The free-verse works are Black Riders, Crossing Brooklyn Ferry, Song of Myself and Patterns.
  - **Two known label errors from "one label per work":** Shakespeare's sonnet 145 (`sonnets-145`) is the tetrameter
    sonnet, so iambic 4 is right for it, not the work's iambic 5. Hood's "Bridge of Sighs" is labelled dactylic 2, but
    some of its lines are anapestic 2 (stanza 11 from its second line: "So far in the river, / With many a light …").
- Rebuild with `sh build-dev.sh` (shell and awk only).
- **The review's extra probes** are in `review/` (rebuild with `sh review/build-review.sh`, run and score with
  `sh review/run-review.sh`; results in `review/review-score.txt`). They add *Marmion*'s six canto introductions
  (iambic 4) to the works (`review/works-x.tsv`) and cut, from development works only:
  - **`review/dev-tercets.tsv`: 516 three-line passages** (the first 3 lines of a stanza, at most 30 per work by
    position). 3-line passages were nearly missing from the tuning set (1 metrical 3-line stanza).
  - **`review/heldout.tsv`: 1,286 held-out stanzas**: every stanza of the same works that `pick.awk` did *not* pick for
    tuning (with sonnet 145 relabelled iambic 4).
  - every 2-, 3- and 4-line window inside a stanza (13,668, 11,591 and 9,781 windows);
  - passages of 2 or 3 consecutive stanzas of one work (1,617), and of one work's lines followed by a stanza of another
    (1,188);
  - `dev-stanzas.tsv` with a blank line after every line (562), and `review/probe.tsv`: the review's own cases (Locksley
    Hall growing from 2 to 40 lines, a blank line after every line, a title above the poem, stanzas of two meters).

## The rule, in plain words
The detector tries every meter on the whole passage: each family at 1 to 8 beats a line, plus lines taking turns
between 4 and 3 beats, counted from each stanza's first line. It fits each line the way a scan with that meter would,
and adds up the costs. The cheapest meter is the best reading (on an exact tie, one beat count wins over lines taking
turns). It is **named only if every one of these holds**:

1. **At least 3 lines.** Two lines count only if each line averages 12 or more syllables, the two lines differ by at
   most 1 syllable, both lines on their own are called this meter with these beats, the next family is at least 0.6 a
   line worse, and the cost is at most 0.10 a syllable.
2. **The fit is close:** the cost is at most 0.12 a syllable.
3. **The next family is at least 0.4 a line worse.** No near tie between, say, trochaic and iambic. When nearly every
   line agrees (4 or more lines, at least 85% called this family on their own, at most 5% another), 0.15 a line is
   enough, so giving more lines of the same poem doesn't take the name away.
4. **The lines mostly agree when read alone:** at least 1 in 4 is called this family on its own (2 of 3 when there are
   3 lines), and at most 1 in 5 another family.
5. **The beats stay the same:** at least 3 in 4 lines have exactly the beats the meter asks for.
6. **The beat count is clear:** the same family with another beat count (or common metre instead of even beats) is at
   least 0.3 a line worse.
7. **The line lengths are even:** the spread of syllable counts is at most 0.16 of the average. For common metre,
   odd and even lines are measured apart.
8. **Lines don't mostly start the other way round.** For example, headless iambic lines read just as well as
   trochaic.
9. **Lines taking turns between 4 and 3 beats are named only as common metre (iambic),** and only on **4 or more lines
   with at least 2 of each length.** Three lines are never common metre.
10. **Every stanza follows the meter on its own** (when the passage has more than one): in a stanza of 3 or more lines,
    more than half the lines have the beats asked for and aren't called another family, and at most a third are called
    another family; in a stanza of 2 lines, at least one. A free-verse stanza after blank verse can't ride along.
11. **Titles and blank lines.** A stanza of one line much shorter than the rest (at most 0.6 of the other lines' middle
    syllable count), such as "Canto I" with a blank line after it, is a heading: it is left out and scanned with plain
    stress. With a blank line after every line, lines taking turns between 4 and 3 beats are tried by their order
    instead; if that fits best, nothing is named (the stanzas can't be told apart).

When it isn't sure, the reason comes back in plain words. Examples: "The lines don't keep one steady pattern of light
and strong syllables." "Two patterns fit about equally well: trochaic, 4 beats a line and iambic, 4 beats a line."
"Part of the passage, from line 22, doesn't follow iambic, 5 beats a line."

## Development numbers
**In-sample** means the thresholds were tuned on these same passages, so they flatter the rule. **Held out** means
stanzas from the same works that were *not* used for tuning. Neither is test evidence: the labels are one labeller's,
per work.

| Set | Free verse named (false) | Metrical named | Wrong |
|---|---|---|---|
| 562 development stanzas (**in-sample**, `dev-score.txt`) | 0 of 158 | 283 of 335 (84%) | **0** |
| research/23's 120 windows (**in-sample**) | 0 of 20 | 65 of 87 (75%) | **0** |
| **1,286 held-out stanzas** (same works, not used for tuning) | **1 of 289** | **848 of 886 (96%)** | **0** |
| 516 development tercets (3-line passages, new) | 0 of 82 | 238 of 344 (69%) | **0** |
| 1,617 passages of 2–3 stanzas of one work | 0 of 362 | 1,021 of 1,079 | **0** |
| the 562 stanzas with a blank line after every line | 0 of 158 | 169 of 335 | **0** |

- **Held out, the one false name:** Song of Myself stanza 310 ("To his work without flinching the accoucheur
  comes, …"), named anapestic 5.
- **Per family (in-sample stanzas):** trochaic 56 of 74, anapestic 15 of 15, dactylic 38 of 50, iambic 60 of 61,
  common metre 114 of 135.
- **Mixed, no bar:** 13 of 69 irregular Mariner stanzas were named common metre. All 13 are 6-line stanzas whose lines
  do take turns 4/3. No mixed stanza was named anything else.
- **The review fixes changed no call** on the 562 in-sample stanzas, research/23's windows or the 1,286 held-out
  stanzas (every call identical before and after). Every passage there is one stanza with no title, and for one stanza
  the new tests follow from the old ones, except the 3-line, common-metre and two-line ones.
- **Windows inside stanzas** (`review/review-score.txt`): 2-line windows: 3 of 1,871 free-verse windows named (all Song
  of Myself), 895 metrical named, 0 wrong. 3-line windows: 5 of 1,424 free-verse named (was 12), 0 wrong apart from
  sonnet 145's label error (was 151 wrong: 134 common-metre calls on 3 lines, plus Marmion and Fancy). 4-line windows:
  2 of 1,123 free-verse named, 0 wrong apart from the two label errors above.
- **A work's lines followed by a stanza of a different meter or free verse:** 10 of 1,116 named (was 325). The 10:
  *Marmion* followed by the first lines of *Patterns* (which open close to iambic 4) or by 3 lines of a Gilpin stanza.
- **The old window detector on research/23's windows,** counted research/27's way: 99 of 100 named, 3 wrong, and 8 of
  20 free-verse windows named. The 13 Snark windows are labelled mixed here, so only 87 metrical windows are scored.

**Tuning history.** All of it is on development data.

| Version | Settings | Stanzas named | Windows named | Free verse named | Wrong |
|---|---|---|---|---|---|
| v1 | cost 0.15, family gap 0.3, agree 1 in 2, beats 0.7, spread 0.3, at least 3 lines | 245 of 335 | 47 of 87 | 0 | 0 |
| v2 | cost 0.12, agree 1 in 4, beats 0.75, spread 0.2; two-line rule; 4/3 alternation tried in every family (so a Snark stanza can't pass as anapestic 4) | 288 | 65 | 0 | 0 |
| v3 | family gap 0.4, spread 0.16, starts-the-other-way rule | 283 | 65 | 0 | 0 |
| v4 (frozen) | review fixes: common metre only on 4+ lines with 2 of each length; 2 of 3 lines agree; 4/3 candidate only when a stanza has a second line, ties to one beat count; headings; every stanza follows; smaller family gap when nearly all lines agree; two lines within 1 syllable | 283 | 65 | 0 | 0 |

v3 gave up 5 named stanzas for safety. `sim.awk` re-decides from a run's numbers with every threshold loosened:
- **loosened 25%:** 0 of 178 free-verse passages named. One wrong name appears: Locksley Hall couplet 031, iambic 7.
  "Cursed" is read as one syllable, so the trochaic line reads as headless iambic.
- **loosened 50%:** 3 of 178 free-verse passages named, all Crane.

So the free-verse guard has some room in-sample. Short-line free verse like Crane's is the closest call.

## Review fixes (2026-12-04)
The review found 8 things. All 8 were real; all were fixed. Where the review offered a choice, the choice is said.
1. **3-line passages (medium).** Common metre is never named on fewer than 4 lines or with fewer than 2 lines of each
   length; 3 lines need 2 that agree on their own. Tercets were added to the development set (`review/dev-tercets.tsv`).
   On every 3-line window: wrong names 151 → 0 (sonnet 145's label error apart), free-verse names 12 → 5, coverage
   7,982 → 7,435 named (−7%). Self-tests: Marmion and Gilpin 3-line passages are never named common metre.
2. **Scorer A could count iambic 4 as right on a "4 and 3" label (medium).** Both scorers now read labels strictly: a
   cell with more than one number, or a word they don't know, stops the run with an error. The explicit iambic
   "4 and 3" / "4/3" forms are common metre. `score-r27.sh` now says **VERDICT: NOT VALID** and exits 1 when the two
   scorers' counts differ or the repeat run differs. Checked on made-up gold (no test data): the review's example is
   now wrong in both scorers (`right 3 wrong 2` in both), and a forced disagreement gives NOT VALID, exit 1.
3. **README numbers were in-sample (low).** Labelled as in-sample above; the held-out line is added; sonnet 145's label
   error is noted. The two-line rule now also needs the two lines within 1 syllable of each other: free-verse 2-line
   windows named 7 → 3, at a cost of 2-line coverage (metrical 2-line windows named 1,063 → 895, nearly all of it
   dactylic hexameter: 992 → 824). The test uses whole stanzas, so this matters only for 2-line stanzas.
4. **A blank line after every line (high).** The 4/3 candidate is only tried by stanza place when a stanza has a second
   line; ties go to one beat count. Hiawatha, Marmion (iambic 4) and Lochinvar with a blank line after every line
   are named again, never with a false "take turns" reason. A ballad stanza spaced that way is tried with lines taking
   turns by their order, and isn't named (the first fix alone named 7 spaced Mariner stanzas iambic 4; that guard put
   it back to 0). On the 562 stanzas spaced out: 126 → 169 named, 0 wrong. Self-tests: spaced Hiawatha and Ulysses are
   named; a spaced Gilpin stanza isn't.
5. **A title above the poem (medium).** Option (a): a one-line stanza much shorter than the rest is a heading, left
   out and scanned with plain stress; `PassageMeterCall.headingLines` lists it, and `detect-passage` prints it. Pope,
   Andromeda, Ulysses and Gilpin with their titles are named as without them. The docs say a title needs a blank line
   after it. Self-tests: "Canto I" over Pope, "Ulysses" over Ulysses.
6. **A stanza in another meter rode along (medium).** Every stanza of 2 or more lines must follow the meter on its own
   (rule 10). Ulysses + Black Riders and Ulysses + Gilpin aren't named; same-work passages of 2–3 stanzas go from 1,062
   to 1,052 named. Self-test: Ulysses + Black Riders, with the reason pointing at line 22.
7. **More lines could take the name away (medium).** Rule 3's smaller gap when nearly all lines agree. Locksley Hall at
   8, 12, 20 and 40 lines (and in 20 couplets) is trochaic 8 again. Self-test: 8 and 40 lines.
8. **Doc comments on the wrong setting (low).** Moved: `sureOffStartShare` and `sureTwoLines` each have their own.

## Checks
- **Scans with a given meter are unchanged.** research/25's `score-regression.sh all regression` and then
  `compare frozen regression` give 0 right→wrong in every set, and 14/14 named checks. Every batch-scan column except
  `ms` is byte-identical to the frozen `4158bed` run (`regression/compare.txt`).
- **Self-tests:** `marginalia-selftest` **ALL PASS: 584 checks, 27 of them for the sure rule** (`selftest.txt`). They
  check:
  - the calls on Gilpin, Ulysses, Hiawatha, Crane, Snark and Locksley Hall;
  - that one or two short lines, and two lines of different length, are never enough;
  - that 3 lines are never common metre;
  - a blank line after every line (Hiawatha and Ulysses named, a ballad stanza not);
  - titles ("Canto I", "Ulysses") left out as headings and scanned plain;
  - a free-verse or ballad stanza after blank verse isn't named;
  - Locksley Hall at 8 and 40 lines, and in couplets, stays trochaic 8;
  - common metre across a stanza break;
  - that `detectAndScanPassage` gives exactly `detectPassage`'s call and `scanPassage`'s scans;
  - that no reason uses a term you'd have to look up;
  - the 40-line speed.
- **Speed** (`timing.txt`, `sh time-40.sh`): detection plus scan of a 40-line passage takes **96–101 ms** for
  Andromeda and **80–84 ms** for Whitman, each run a fresh process, under the 250 ms requirement. The slowest of the
  development stanzas, windows, held-out stanzas and tercets took 105 ms.

## Files
- **Building the passages:** `works.tsv`, `cut-stanzas.awk`, `pick.awk`, `r23-windows.awk`, `build-dev.sh`.
- **Development data:** `dev-stanzas.tsv`, `r23-windows.tsv`.
- **Runs:** `run-stanzas.tsv`, `run-r23.tsv` (raw `detect-passage` output, frozen code).
- **Scoring and tuning:** `score-dev.awk` (the development scorer), `sim.awk` (threshold what-ifs from a run).
- **Records:** `dev-score.txt`, `selftest.txt`, `timing.txt`, `time-40.sh`, `regression/`.
- **Review probes:** `review/` (`build-review.sh`, `run-review.sh`, `review-score.txt`; the tercets, held-out stanzas
  and the review's cases with their runs; the big window files are rebuilt, not kept).

## Known limits
- **The development labels are one labeller's**, per work, and not checked by anyone else.
- **Only 4 free-verse works,** two of them Whitman. Imagist or Spoon-River-style free verse isn't in the development
  list, so the free-verse rate on new works is a guess until the scored run. Song of Myself is where the false names
  left are (1 held-out stanza, 3 two-line windows).
- **A word with the wrong syllable count can make a meter look like its neighbour** ("Cursed" as one syllable). The
  family-gap rule and the two-line rule are what stop that here.
- **Trochaic lines that end on a strong syllable** (Psalm of Life, Fancy) are often not sure, because the iambic
  reading is nearly as good. That costs coverage, not correctness.
- **Passages that span stanzas of different meters** can still be named when the other stanza happens to read close
  to the meter (10 of 1,116 probes: *Patterns*' opening lines and a 3-line Gilpin fragment after *Marmion*). The test
  uses single stanzas, so this doesn't touch the bars.
- **A title with no blank line after it** counts as a verse line, and usually makes the call not sure.
