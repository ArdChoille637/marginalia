# Extraction log: research/23 test lines (2026-12-03)

**Role:** extractor only. No line was scanned, no stress was marked, nothing was labelled.
**Rule followed:** [research/23-scansion-probe-2.md](../../23-scansion-probe-2.md) as committed at `a310e16` (note blob `a37605a7`).
**This log has no line text.** Lines are named by id and verse-line number only, so the log can stay in the repo.

## Output
| File | Where | SHA-256 |
|---|---|---|
| `test-lines.tsv` (121 lines: header + 120 rows) | `/Volumes/ExtSSD/Claude/marginalia-build/scansion2-test/` (**not the repo**, rule 3) | `af2ea184b7a629098d6677efb0fe9765af6df973ddc54f22fd2dd7eb67566902` |
| `extract-test-lines.swift` | this folder | (in git) |
| `check.sh`, `check-tsv.awk`, `check-provenance.awk`, `check-recount.awk` | this folder | (in git) |

Columns, per the note's rule 1: `id family work verse_line meter_given line window`. The window lines are joined with ` | `. Ids are `q001`–`q120` in the note's table order: `q001`–`q100` are metrical and `q101`–`q120` free verse, with family `free` and meter_given `free`. `work` is "Author, Title", e.g. `Tennyson, Ulysses`.

**Two departures from the workflow brief, made in favour of the note:**
1. **Location.** The brief asked for `research/probes/scansion2/test-lines.tsv`, which is in the repo. The note's rule 3 says the test lines stay in `marginalia-build/scansion2-test/` and out of the repo until the run, "so the build track can't see it". The TSV was written only to the ExtSSD. Only the script, the awk checks and this text-free log are in the repo.
2. **Format.** The brief asked for research/22's format: ids `c001`–`c100` and `f001`–`f020`, a `pg_id` column, and windows joined with ` / `. The note's rule 1 names the columns above with `verse_line` and ` | `, and its table uses `q` ids. The note's format was used. `verse_line` lets verifiers re-check every row against the note's table directly. The mapping is c*nnn* = q*nnn* and f*nnn* = q(100+*nnn*). The PG ids are in the note's works table.

## Tools
- Swift only: `DEVELOPER_DIR=/Library/Developer/CommandLineTools swiftc -O extract-test-lines.swift -o /private/tmp/claude-501/…/scratchpad/extract-test-lines2` (Apple Swift 6.4.2, arm64). The checks are awk and `sh`. No Python was used anywhere, not even for scratch checks.
- No downloads and no new dependencies. The ZIM was not opened: every saved text's hash matched the note, so nothing was re-extracted.

## Inputs: SHA-256 checked against the note (in the script, and by `shasum` beforehand)
All ten files in `pdtext/zim-verse2/` match the note's works table byte for byte: `ulysses.txt`, `gilpin.txt`, `locksley-hall.txt`, `psalm-of-life.txt`, `snark.txt`, `selkirk.txt`, `miles-standish.txt`, `bridge-of-sighs.txt`, `brooklyn-ferry.txt`, `black-riders.txt`. The script reads the expected hashes from the note itself (the "ten test works" table) and stops on any difference. The texts contain no tabs, CRs or `|`, and no NBSPs, internal double spaces or trailing spaces. So collapsing whitespace changed only the leading indents.

## How each work was counted
The script asserts every count below; each matches the note's "Counts" table.

| Work | Structure as parsed | Verse lines | Rule → verse lines chosen |
|---|---|---|---|
| Ulysses | no blank lines; a line indented exactly 4 spaces starts a paragraph (lines 33, 44), line 1 starts para 1 → paragraphs 32, 11, 27 | 70 | every 5th from 1, 13 lines: 1, 6, … 61 |
| John Gilpin | blank-line blocks → 63 stanzas of 4; no headings in the saved text | 252 | stanzas 1, 6, … 56 (12); stanza line 1, 2, 3, 4, 1, … → 1, 22, 43, 64, 81, 102, 123, 144, 161, 182, 203, 224; `iambic:4` on stanza lines 1, 3, `iambic:3` on 2, 4 |
| Locksley Hall | blank-line blocks → 97 couplets of 2 | 194 | couplets 16–20 dropped, leaving 92; the 1st, 8th, … 85th kept couplet = original couplets 1, 8, 15, 27, 34, 41, 48, 55, 62, 69, 76, 83, 90; line 1, 2, 1, 2, … |
| A Psalm of Life | 9 stanzas of 4 | 36 | every 3rd from 1, 12 lines: 1, 4, … 34 |
| The Hunting of the Snark | 8 heading blocks of 2 lines ("Fit the …" + capitalised title); 141 stanzas of 4 = 22, 21, 14, 18, 29, 18, 10, 9 per Fit, counted straight through | 564 | stanzas 1, 12, … 133 (13); stanza line 1, 2, 3, 4, 1, … ; `anapestic:4` on lines 1, 3, `anapestic:3` on 2, 4 |
| Alexander Selkirk | 7 stanzas of 8 | 56 | every 5th from 1, 12 lines: 1, 6, … 56 |
| Miles Standish | 9 heading blocks (Roman numeral in order + capitalised title); 57 blank-line paragraphs; sections 86, 98, 154, 143, 145, 98, 100, 101, 93; counted through all sections | 1,018 | every 78th from 1, 13 lines: 1, 79, … 937 |
| The Bridge of Sighs | 18 stanzas: 4, 4, 6, 6, 6, 4, 5, 7, 6, 7, 7, 9, 8, 4, 6, 5, 8, 4 | 106 | every 9th from 1, 12 lines: 1, 10, … 100 |
| Crossing Brooklyn Ferry | a verse line is indented 2 spaces. A line indented 6 spaces is a continuation, joined to the line above with one space (46 joins). Section numbers 1–9 (indented 7, alone on a line) aren't counted and end a paragraph, as blank lines do → 17 paragraphs; sections 5, 14, 29, 5, 11, 21, 6, 9, 32 | 132 | every 13th from 1, 10 lines: 1, 14, … 118 |
| The Black Riders | a numeral line is a poem number only when it is the next number in order (I … LXVIII). The six other numeral lines are part numbers in LIII (I–III) and LXI (I–III). All numeral lines break blocks and aren't counted → 105 blocks, 68 poems | 768 | line 1 of poems II, IX, … LXV (10) = verse lines 7, 81, 133, 213, 296, 380, 463, 544, 624, 712 |

**Windows:** the note's rule is the test line, then up to 3 following lines of the same stanza or paragraph; if fewer than 3 follow, the gap is filled with the lines just before, up to 4 in all. A window never crosses a stanza, paragraph or section break. This gives 106 windows of 4 lines and 14 of 2: the 13 Locksley Hall couplets, plus q101, whose paragraph has 2 lines. Distinct windows: 97 metrical (the three Psalm pairs share), 20 free, as the note says.

## Judgement calls (on structure only, never on a line's wording)
1. **Output location and format follow the note, not the brief** (see Output above).
2. **The progressions are capped at the table's line count.** Four rules, read as bare arithmetic, would allow one more line: Ulysses 66; Locksley Hall's 92nd kept couplet, i.e. couplet 97; Miles Standish 1015; Brooklyn Ferry 131. The note's Lines column (13, 13, 13, 10), its listed last values ("…, 61", "…, 90", "…, 937", "…, 118") and its 120-row table all stop before them. No line was added or dropped.
3. **Snark heading case:** the saved text prints "Fit the fourth" in lower case. Headings were matched case-insensitively against the eight ordinals in order.
4. **Locksley Hall lines 31–40** (judgement call 6 in the note) were dropped before counting couplets. The script asserts that no test line and no window line falls in 31–40.
5. **Black Riders first stanzas:** the script asserts that every chosen poem's first stanza has ≥5 lines (the note's judgement call 7). Every window is the poem's lines 1–4.
6. **Line text:** cleaned only by collapsing whitespace and trimming. Curly and straight quotes, apostrophes, em dashes, capitals and all punctuation are kept as printed. Nothing was skipped, substituted or moved: every line and window the rule names exists. The note's overlap check (rule 2) is a separate, later step and was not done here.

## Checks run (all passed)
- **In the Swift script:** input SHA-256s against the note; every structural count above; all 120 rows checked against the note's "Every line" table, cell by cell. That covers id, family, work, verse line, the "where" text (re-generated in the note's own wording, e.g. `section III, line 129; para 6 (30 lines), line 29`) and meter_given. Each window's verse-line range is checked against the note's too (e.g. `29–32`). Also: the family counts (25/25/25/25/20), the meter tally against the note's "By meter" line, no duplicate line, no tab or `|` in a line, every window holding its line at the right position, and 97 + 20 distinct windows. On any failure the script stops with `STOP:` and writes nothing.
- **awk, independent of the Swift (`sh check.sh`):**
  - `check-tsv.awk`: 121 lines including the header; 7 columns on every row; ids in sequence; iambic/trochaic/anapestic/dactylic 25 each, free 20; no empty field; no duplicate line; every window contains its line; no stray whitespace.
  - `check-provenance.awk`: all 452 window segments are lines of their source text. The Ferry lines were re-joined in awk: 132 lines, 46 joins. (The first draft of this check built the joined Ferry set in `END`, after the TSV rows had already been checked, and reported 38 false misses, all Ferry. It was fixed to build the set before reading the TSV. The TSV did not change.)
  - `check-recount.awk`: a separate awk count of verse lines puts every row's line at its `verse_line`. 120 of 120 agree.
- **Determinism:** a second run of the binary to a scratch path gave the same SHA-256, `af2ea184…6902`.

## Blindness (what I opened and didn't)
- **Opened:**
  - the note (research/23);
  - research/22's `extract-test-lines.swift`, as the model;
  - the header and the first two rows' id/family/work/pg_id/meter columns of research/22's spent `test-lines.tsv`, to see the old format (no line text was shown);
  - the ten saved test texts, for structure only: indents, blank-line blocks, numeral and heading lines, and the opening lines of some files during profiling;
  - this task's own outputs, checked through counts.
- **Not opened:** any Swift source under `app/`; any marginalia binary (none was run, and the app was not built); CMUdict; `probes/scansion/run-scan.tsv` or any other scanner output; any published scansion; the ZIM; the `rhyme-panel` worktree at `/Volumes/ExtSSD/Claude/marginalia-rhyme`. Directory listings showed some of those files' names, but none was read.
- No stress was marked and no line was scanned, in this task or in any scratch file.

## Left for the next steps (not done here)
- The note's pre-run record: put this file's SHA-256 (`af2ea184b7a629098d6677efb0fe9765af6df973ddc54f22fd2dd7eb67566902`) in `research/23`'s "test-lines.tsv SHA-256" line.
- Rule 2, the overlap check (counts only), before labelling. A move there changes the TSV and must be logged.
