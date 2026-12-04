# Plain wording under a line (research/25a) — 2026-12-04

**Question:** research/25's verifier found three gaps in the notes the beat view shows under a line. Can they be fixed without changing a single mark or beat?

**Answer: yes.** All three are fixed in `app/Sources/MarginaliaKit/Scansion.swift`, on branch `beat-view` (starting from `da3447f`). On every set research/25 scores, every scan column is the same as the frozen run, and no line went from right to wrong.

**Rules kept:** wording and added notes only. No change to marks, beats, costs or meter detection. Swift, shell and awk only. No new dependencies. The app target was not built.

## What changed

**1. A stressed syllable off the beat, beside a beat that is also stressed, now gets a note.**
- Before, a stressed syllable off the beat got a note only when its beat was light.
- *Hangs a Thrush…* (anapestic 4) now says: "Hangs is stressed but isn't on a beat; beat 1, Thrush, is stressed too."
- *Woman much missed, how you call to me* (dactylic 4) now says: "how is stressed but isn't on a beat; beat 2, missed, is stressed too."
- When both stressed syllables belong to one word, the note says so: "Sometime is stressed on two syllables, but only one of them is on a beat (beat 1)."
- The note covers the stressed syllables and their beat, so clicking either one shows it.
- It applies to every meter, two-syllable feet included, because the marks look the same there.
- Research label (what `batch-scan` prints): `stress off the beat at foot N, beside a stressed beat`.

**2. A built word said in fewer syllables now gets its length.**
- *loveliest* is read as *lovely + -est* and said in 2 syllables. Before, the note named only the parts.
- Now it shows two notes: "loveliest is said shorter, in 2 syllables." and "loveliest isn't in the dictionary as spelled, so it is read as lovely + -est."
- The same holds for *labouring* and for a made-up check, *wanderer's*.

**3. "Said shorter" is kept only when a word really is shorter than usual.**
- A word's usual length is now the fewest syllables it has in any of its readings that drop nothing. That counts every reading the pronouncing dictionary gives for the word, or for the full form it was read as.
- Below that length, the note still says "shorter": *heav'n* (heaven has 2), *o'er*, *earliest* in 2, *'T were* (it were has 2).
- At an ordinary length, the note just gives the count: "cheer'd is said in 1 syllable." Likewise *delay'd* in 2, *thro'* in 1, and *our* in 1 (the dictionary also gives *our* as 1 syllable).
- Two words follow the dictionary rather than the verifier's examples. *lingering* in 2 and *every* in 2 are now plain counts, because the dictionary lists both at 2.

## The regression proof
Run from the worktree with a release build of `marginalia-pronounce` (scratch path `marginalia-build/beats-build`):
`PRONOUNCE=…/beats-build/release/marginalia-pronounce sh research/probes/scansion-fixes/score-regression.sh all <dir>`, then `compare frozen <dir>`. The outputs are saved in [probes/scansion-fixes/r25a/](probes/scansion-fixes/r25a/).

| Set | Frozen | Now | Right → wrong | Wrong → right |
|---|---|---|---|---|
| a | 94/100 | 94/100 | 0 | 0 |
| b | 19/20 | 19/20 | 0 | 0 |
| c | 84/100 | 84/100 | 0 | 0 |
| d | 337/357 | 337/357 | 0 | 0 |
| e | 38/54 | 38/54 | 0 | 0 |
| e2 | 2/4 | 2/4 | 0 | 0 |
| named checks | 14/14 | 14/14 | — | — |

- **Scan columns are identical.** Every `batch-scan` column except `deviations` and `ms` matches `frozen/*-run.tsv` on all 7 files. That covers id, scan, both family and foot columns, and unknown words. The per-row verdict files (`a.tsv` … `named.tsv`) are byte-identical to `frozen/`.
- **Research labels: additions only.** 58 rows gained 64 labels, all `stress off the beat at foot N, beside a stressed beat`: a 6 rows, c 14, d 35, e2 1, named 2. With that label removed, every row's labels match the frozen run exactly. The list is in [r25a/label-changes.tsv](probes/scansion-fixes/r25a/label-changes.tsv).
- **Plain-wording changes, all set lines through the beat-view call.** I ran all 635 lines in sets a–e2, grouped by their given meter, through `passage` before and after the change. The full diff is in [r25a/plain-changes.diff](probes/scansion-fixes/r25a/plain-changes.diff). These counts are notes, not lines:
  - 55 new "… is stressed but isn't on a beat; beat N, …, is stressed too."
  - 11 new "… is stressed on two syllables, but only one of them is on a beat (beat N)."
  - 56 notes went from "said shorter" to a plain count. 39 are in 1 syllable (*our* ×13, *Flash'd*, *turn'd*, *tho'*, *thro'*, *hour* …) and 17 in 2 syllables (*every*, *dismay'd*, *ruin'd*, *different*, *Warriors* …).
  - Still "shorter": *o'er*, *O'er*, *wondering*, *o'ershadowed*, *Assyrian*, *towers*, *mysterious*, *memories*, *ignorant*, *fiery*, *death-fire*, *dangerous*, *Sire*, *Plutonian*, *Indian*, *Heaven*, *Funeral*. Each is said in fewer syllables than any dictionary reading of it.
  - No marks changed. No built word in these sets is also shortened, so item 2 shows up only in the self-tests.
- **Speed (beat-view call).** 40 Andromeda lines took 64–65 ms and 40 Whitman lines 38–43 ms (three runs each), against research/25's 66–71 and 40–42. The bar is under 200 ms.

## Self-tests
`marginalia-selftest`: **ALL PASS, 651 checks**, 12 of them new (tagged "25a"; output in [r25a/selftest.txt](probes/scansion-fixes/r25a/selftest.txt)). They use their own small dictionary, copied from CMUdict.
- The 11 test lines keep the scans they had before the change.
- **Item 1:** *Hangs*, tied to its syllables; *how*; a made-up line where *down* gets the new note and *sea*, beside a light beat, keeps the old one; *Sometime* (development line s018-05).
- **Item 2:** *loveliest* (its parts and 2 syllables), *labouring*, made-up *wanderer's*.
- **Item 3:** *cheer'd*, *lov'd*, *delay'd*, *lingering* and *our* get plain counts. "Shorter" appears only for *loveliest*, *labouring*, *wanderer's* and *heav'n*. The research labels are unchanged.
- **No term to look up** in any of the new wording. The check uses research/25's list of words to avoid (foot, elision, inversion …).
- Before the change, the same lines through `passage` showed the three gaps. *Hangs* and *how* had no note, *loveliest* named only its parts, and *cheer'd* and *our* said "shorter".

## Seen, not fixed (no wording change can fix them)
- *ev'ning* comes out as 1 syllable. CMUdict already gives *evening* as 2, and the "less one syllable" rule drops another. That is a reading bug, not a wording one: it changes marks, so it belongs in a scanner fix, not here.
- The built-word note for *thro'* says "read as through (shortened)". That refers to the spelling, which is fair, but it could be read as the sound. I left it alone.
