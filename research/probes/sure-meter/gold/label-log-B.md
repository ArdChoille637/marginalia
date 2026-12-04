# Labeller B log — research/27 (2026-12-04)

**Output:** `label-B.tsv` (120 rows + header; SHA-256 5c989baa57e6672f3d58a61537df4cd6c3809043733ed014dbf65e4ddd227d04).
Columns: id, kind, beats, alternate, reason. `beats` is `-` for common metre, `free` for free verse, `mixed` for mixed. `alternate` is `-` or one declared reading in the form `family N` / `common metre`.

## What I opened
- `/Users/home/Claude/marginalia/research/27-sure-meter-detection.md` (the plan and label rules).
- `r27-gold/passages.tsv` (SHA-256 a513282277ea3e08650bf6c7fb5c3595fba4cdc70be4bf289bb8be6fc98871a4): **only the header and the first ~3,000 bytes** (rows p001–p005), because my task named this file.
- `r27-gold/passages.txt` (SHA-256 5728be461400420d686c45bea679b8902ba9f0f7e8c4f01061e85f638450e40b): all of it. **All labels were made from this file.**
- A directory listing of `r27-gold/` (file names only).

## What I did not open
`label-A.tsv`, `label-log-A.md`, `extraction-log-A.md`, `recheck-A/`, `candidates.md`, `books/`, `overlap/`, `overlap-log.md`, `.fetch-list.tsv`, anything under `app/`, any scanner, binary or Swift source, CMUdict, and any published scansion or description of a work's meter. I ran nothing on the passages except `grep`/`awk` to check that my ids match `passages.txt` and to count my labels.

## Blindness problems (stated plainly)
1. **`passages.tsv` is not blind.** It has `work` and `source` columns (author, title, book file, stanza position). The plan says labellers get `passages.txt` only. Before I saw this, I read the first 5 rows, so I saw the work names for **p001–p005**. I then switched to `passages.txt` for all labelling. The reconciler should know that the task text for labeller B pointed at the non-blind file; if labeller A's task did too, that should be checked.
2. **I recognised many works from general knowledge** while reading the verse (for example the hexameter letters and idylls, the Finnish epic in trochees, a long Norse epic in 6-beat lines, several famous ballads and sonnets). I did not look any of them up. My labels come from hearing the lines, but recognition may have nudged some choices.

## Counts
- iambic 22, trochaic 21, anapestic 19, dactylic 21, common metre 16, free 18, mixed 3 (total 120).
- 10 labels carry an alternate: p002, p004, p006, p013, p017, p020, p072, p093, p100, p109.

## Judgement calls the reconciler should look at
- **Mixed (3):** p012 and p077 (3-beat ballad lines with a run of 4-beat lines in the middle); p090 (iambic lines from 1 to 5 beats). Under the rules these are metrical passages labelled mixed, so they would be replaced.
- **Ballad lines with feminine endings (p017, p020, p072):** I hear 3 beats on the odd lines ("And PLAINly AND more PLAINly"), so iambic 3, with common metre as the declared alternate because one or two odd lines carry 4 beats.
- **7-syllable lines (p004, p006, p093, p109, p100):** trochaic 4 with iambic 4 as the alternate (the standard headless-iambic reading).
- **p013:** mostly 2-beat lines, but line 5 has 3 beats and the last line 4. I labelled dactylic 2 (alt anapestic 2) rather than mixed; it could fairly be called mixed.
- **p074:** elegiac couplets. I count 6 beats on the shorter second line too (two half-lines of 3 with a clash in the middle), so dactylic 6. Someone counting that line as 5 would call it mixed.
- **p070:** long rhymed iambic lines, 7 beats (line 1 has 6). Labelled iambic 7, not free, even though the surrounding work may be free verse.
- **p110:** reads as steady iambic 4 with ABAB rhyme. If it comes from a free-verse work, this is one I say keeps one regular meter.
- **p002:** dactylic 4 with anapestic 4 as alternate; the lines move between the two.

Committed nothing. Changed no file outside `r27-gold/label-B.tsv` and this log.
