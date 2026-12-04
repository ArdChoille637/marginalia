# research/27 reconciliation log — 2026-12-04

**Blind material. Keep out of the repo until the freeze.** The builder must not open this file.

## Who and what
- **Role:** reconciler (step 4). One agent (Claude). Also did the replacements, as the workflow told it to: "replace passages that can't be agreed from the reserve list, labelling replacements yourself and recording that".
- **Opened:** research/27 (repo, read only); `label-A.tsv`, `label-B.tsv`, `label-log-A.md`, `label-log-B.md`; `passages.txt`; `passages.tsv`; `extraction-log-A.md`; `candidates.md`; `overlap-log.md`; the extractor's scripts and outputs in `recheck-A/`; the four books needed for replacements (`frost-north-of-boston`, `macaulay-lays`, `ridge-ghetto`, `whitman-drum-taps`), only around the stanzas tried.
- **Ran:** `overlap/build-corpus.sh` into `reconcile/` (reads the repo's git objects and the other worktrees' files, read only; nothing built, run, changed or checked out there); the extractor's `stz.awk` and `extract.awk`, unchanged; `overlap/overlap.awk`, unchanged; my own `reconcile/build-gold.sh` (shell + awk).
- **Did not open or run:** anything under `app/`, any scanner, binary or scanner output, CMUdict, any published scansion or description of a work's meter. Nothing in the repo changed except the "Gold fingerprint" section of research/27.
- **Not blind:** I read `candidates.md`, the books and the work names (needed to do the replacements). I am not the builder and may not change `Scansion.swift` for research/27.

## Inputs, fingerprints checked
| File | SHA-256 | Matches |
|---|---|---|
| `passages-v1.tsv` (the extractor's `passages.tsv`, copied unchanged) | `a513282277ea3e08650bf6c7fb5c3595fba4cdc70be4bf289bb8be6fc98871a4` | extraction log and B's log |
| `passages-v1.txt` (the extractor's `passages.txt`, copied unchanged) | `5728be461400420d686c45bea679b8902ba9f0f7e8c4f01061e85f638450e40b` | extraction log and B's log |
| `label-A.tsv` | `4b297eb3d240e39f34946457820e8cb05c7507380dcaac14395b981799b4f201` | — (A's log gives none) |
| `label-B.tsv` | `5c989baa57e6672f3d58a61537df4cd6c3809043733ed014dbf65e4ddd227d04` | B's log |

`passages.tsv` and `passages.txt` are now the **final** 120 (see below); the extractor's originals are kept as `passages-v1.*`.

## Agreement before reconciliation (120 passages)
- **Kind and beats per line:** 114 / 120 (95.0%).
- **Family alone** (common metre, free and mixed count as kinds): 114 / 120 (95.0%). All six differences were differences of kind.
- **Whole label including the alternate:** 109 / 120 (90.8%). The other 5 agreed on kind and beats but not on the alternate.
- **Caveat:** labeller A was not blind (A also extracted, and saw `candidates.md`, the books and the planner's guessed meter). Labeller B was blind except for the work names of p001–p005, seen in the first 3,000 bytes of `passages.tsv` (B's log). So this agreement rate is between one blind and one non-blind labeller.

## How "can't be agreed" was decided
The plan has A and B each accept or reject the reconciled label. They are separate, finished agents and could not be asked. **Rule used instead (stated before applying it):** a reconciled label counts as agreed only if it is a reading **both** labellers wrote down for that passage (as their label or their declared alternate). If no such reading exists, the passage is replaced. This is stricter than asking them, never looser: it only accepts readings each already gave.

## Decisions
**Six disagreements:**
| Id | A | B | Decision |
|---|---|---|---|
| p013 | anapestic 2, alt dactylic 2 | dactylic 2, alt anapestic 2 | **dactylic 2, alt anapestic 2.** Both gave both readings. 18 of 20 lines have 2 beats; 11 lines fall, 9 rise |
| p017, p020, p072 | common, alt iambic 3 | iambic 3, alt common | **common metre, alt iambic 3.** Both gave both readings. Loose ballad stanza, which the label rules put under common metre |
| p012, p077 | common, alt iambic 3 | mixed | **Can't be agreed → replaced.** No reading is on both lists. My own reading: a rhymed run of 4-beat lines inside 3-beat ballad lines breaks the 4/3 alternation, so mixed, and a metrical passage labelled mixed is replaced anyway |

**Agreed on kind, but not on the alternate (5):**
- p004, p006, p093, p109: trochaic 4; B gave alternate iambic 4, A none. **Alternate iambic 4 accepted:** all lines are 7 syllables, starting and ending strong, the same form on which **both** gave that alternate (p100). Treating identical forms alike.
- p061: iambic 4; A gave alternate trochaic 4, B none. **No alternate:** 11 of 18 lines are full 8-syllable da-DUM lines, so the 7-syllable ones are headless iambic; trochaic 4 is not an equally standard reading.

**Agreed, but replaced by rule (3):**
- p090: both said **mixed** (rhymed da-DUM lines of 1 to 6 beats). A metrical passage labelled mixed is replaced. I agree.
- p070 and p110: from free-verse works, but **both** labellers, on their own, said the stanza keeps one regular meter (iambic 7; iambic 4). I agree: both are rhymed and steady. Under the plan's narrow rule they are replaced.

**Alternates in the final gold:** 12 of 100 metrical labels (cap 15). Free-verse labels carry none.

## Replacements (rule 4 of `candidates.md`: next eligible stanza after it in the same work, not picked or tried)
Stanza lists were rebuilt with the extractor's `stz.awk` and the same flags (`reconcile/st-*.tsv`); eligibility as `gen.sh` (2+ verse lines, no whole-line hit from `recheck-A/whole.tsv`, not a footnote). Text cut with the extractor's `extract.awk` (`reconcile/repl-extract.tsv`, clean-ups in `reconcile/repl-cleanup.log`: one 40-line cut, two run-over joins in the Drum-Taps stanza, the same kind of join the extractor made).

**I labelled the replacements myself** (no second labeller). Where a replacement stanza from a free-verse work kept a regular meter, or a metrical one was mixed, I ruled it out by the same rules and moved on to the next stanza. Every stanza tried is in `reconcile/tried.tsv`:
| Replaces | Work slot | Stanzas tried and ruled out | Taken | New id | Label |
|---|---|---|---|---|---|
| p012 | C3 | — | stanza 51 | p121 | common metre, alt iambic 3 |
| p070 | F5 | 124 (same metrical poem as p070) | stanza 125 | p122 | free |
| p077 | C3 | 37 (mixed: rhymed run of 4-beat lines) | stanza 38 | p123 | common metre, alt iambic 3 |
| p090 | I3 | — (19 is a one-line title, not eligible) | stanza 20, first 40 lines | p124 | iambic 5 |
| p110 | F2 | 162 (iambic 4, same poem as p110), 163–169 (a rhymed anapestic 3 poem) | stanza 170 | p125 | free |

- 5 passages replaced; 10 further stanzas tried and ruled out on the way.
- **Overlap re-check of the 5 new passages** (66 lines) against a search text rebuilt today: `reconcile/corpus.txt`, 1,790 sources, SHA-256 `0643614a5f5c451059efa7140b1058fa8b4880823cf7dbe9a6e6fb95aa96a63b`. **0 whole-line hits.** 1 partial hit (1 of 6 runs, a stock phrase found in Thoreau's essays: p124 line 35). Positive control: a line of In Memoriam CVI was found (4/4 runs) in *Beauties of Tennyson*. Results: `reconcile/repl-hits.tsv`, `reconcile/repl-summary.txt`.
- New ids p121–p125 are appended after the extractor's shuffled ids; the 115 kept passages keep their ids and text byte for byte.

## Extractor's open questions (accepted)
- **Two-job agent (extractor = labeller A):** recorded above; B's label is the blind one, and every disagreement was settled only on readings B also gave.
- **2–3 line stanzas and 5–7 passages per work:** the plan and `candidates.md` allow them. Accepted.
- **Three wrong line numbers in `candidates.md`** (Horatius, Some Imagist Poets, Drum-Taps) and the Bucket's last two lines: the extractor used each poem's real start and whole stanzas. Accepted; the books' fingerprints match.
- **Blank line after every line** (Campbell and Clough books): stanzas end at headings, numerals, speaker names, epigraphs and notes. Accepted.
- **Drum-Taps run-over joins:** the printer's wraps of one long line, not the poet's dropped half-lines; the writer would type one line. Accepted, and used the same way in p122.

## Process gaps found (for the verifier)
- The plan says the SHA-256 of `passages-master.tsv` and `passages.txt` is committed into research/27 **before labelling**. It wasn't: the last commit before labelling is `219e9b9`, and the note has no such fingerprint. The extractor's file is named `passages.tsv`, not `passages-master.tsv`. The hashes were recorded in the extraction log and B's log (off-repo) and match the files kept as `passages-v1.*`.
- A and B could not accept or reject the reconciled labels themselves (rule above), and the replacements have one labeller (me), not two.

## Final files
- `passages.tsv`: id, work, source, lines, text; 120 rows + header. `passages.txt`: built from it (id, lines, blank line).
- `gold.tsv`: id, kind, beats, alternate, reason; 120 rows + header. `kind` is iambic, trochaic, anapestic, dactylic, common or free; `beats` is `-` for common and free; `alternate` is `-`, `family:N` or `common`.
- Counts: iambic 18, trochaic 21, anapestic 19, dactylic 21, common metre 21 (100 metrical); free 20.
- Rebuild: `sh reconcile/build-gold.sh` (from `passages-v1.tsv`, both label files, `reconcile/decisions.tsv`, `reconcile/replacements.tsv`, `reconcile/repl-extract.tsv`).
