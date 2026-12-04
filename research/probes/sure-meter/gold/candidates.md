# research/27 candidate works (fixed order, with reserves) — 2026-12-04

**Blind material. Keep out of the repo until the freeze.** Only this file's SHA-256 and counts go into
`research/27-sure-meter-detection.md` before the freeze.

- **Who may read this folder:** the planner (wrote it), the extractor, the reconciler and the independent verifier.
- **Who may not:** anyone who changes `Scansion.swift`, its self-tests or the scan/detect commands (the builder), before
  the scored run. **Labellers A and B may not read this file** either: the "planner expects" column is a guess and would
  bias them. They get only the passage texts the extractor prepares.
- The planner (this session, Claude) read these books while checking them. So the planner may not change
  `Scansion.swift` for research/27.

Works are listed, not passages. The extractor picks passages by position with the rule below, never by reading the
words. Every work here was first published before 1919 (all are public domain in the US
by publication date). Source: Michael's local Gutenberg ZIM, `/Volumes/ExtSSD/ProjGuten/gutenberg_en_all_2025-11.zim`.
Each book was saved with `zimprobe get <entry>` then `zimtext/html2text` (SHA-256 `bfc3b831…`, the research/23 tool)
into `books/<file>.txt`. Full hashes: `overlap/books.sha256`.

## How passages are picked (fixed now)
1. **Stanza:** a run of verse lines between blank lines, headings, section or poem numerals, or speaker names. Titles,
   numerals, epigraphs, prose notes and line numbers printed in the margin are not verse lines.
2. **Eligible stanza:** 2 or more verse lines, from the named poem's own text, with **no line that the overlap check
   (`overlap/hits.tsv`) or the extractor's own re-check marks as a whole-line hit** (any length, 3 words or more).
   A stanza longer than 40 lines is eligible; its passage is its **first 40 lines** (the beat view's limit).
3. **Positions:** a work with S eligible stanzas and an allotment of k passages gives stanzas number
   `floor((i - 0.5) * S / k) + 1` for i = 1 … k (spread evenly, counted in printed order).
4. **Replacement** (a passage the labellers can't agree on, or that the extractor's re-check rules out): the next
   eligible stanza **after** it in the same work that hasn't been picked or tried (wrapping to the start once). When
   the work has none left, the next work in that kind's reserve list, starting at its first stanza by the same rule
   with k = its own reserve allotment. Reserve works are used in the order listed, never skipped.
5. Lines are copied as printed: trimmed, runs of spaces collapsed, punctuation, capitals and apostrophes kept.
   **Clean-up allowed and logged:** the `°` note marks and fused margin line numbers some editions print (for example
   `kings,5` → `kings,`). Nothing else is changed. Dropped (indented half-) lines stay separate lines, as the writer
   would type them.

## Main list (100 metrical + 20 free verse)
"Planner expects" is a guess for balance only. **The labels decide.** No re-balancing after labelling.

| # | Kind | Author, work (year) | Book file (ZIM entry) | Where in the file | Planner expects | k |
|---|---|---|---|---|---|---|
| I1 | iambic | Elizabeth Barrett Browning, *Sonnets from the Portuguese* (1850) | `ebb-sonnets-portuguese.txt` (1337824) | whole; each sonnet is one stanza (roman-numeral headings) | iambic 5 | 4 |
| I2 | iambic | Tennyson, *In Memoriam A. H. H.* (1850) | `tennyson-in-memoriam.txt` (1284292) | from line 18 (Prologue) to the Epilogue's end. **Section CVI (lines 3024–3062) is out:** *Beauties of Tennyson* (`pdtext/zim-verse/tennyson-beauties.txt`, research/22's source) prints it | iambic 4 | 4 |
| I3 | iambic | Robert Frost, *North of Boston* (1914) | `frost-north-of-boston.txt` (1311881) | the poems, from "Mending Wall" (line 57); blank-verse paragraphs, some with dropped lines | iambic 5 | 4 |
| I4 | iambic | Wordsworth, "Michael, a Pastoral Poem" (1800) | `lyrical-ballads-1800-v2.txt` (1299640) | from line 3316 to the poem's end (blank-verse paragraphs). Nothing else in this book is a candidate: it also holds "A slumber did my spirit seal" and "Poor Susan", which research/25's verifier used | iambic 5 | 4 |
| I5 | iambic | A. E. Housman, *A Shropshire Lad* (1896) | `housman-shropshire-lad.txt` (1226260) | poems I–LXIII, from line 27 | iambic 4 / 3, some common metre | 4 |
| T1 | trochaic | Shakespeare, "The Phoenix and the Turtle" (1601) | `shakespeare-phoenix-turtle.txt` (1381047) | from line 5; 13 quatrains and the Threnos | trochaic 4 | 4 |
| T2 | trochaic | *Kalevala*, tr. John Martin Crawford (1888) | `kalevala-crawford.txt` (1292024) | the runes, from line 427 (Rune I) | trochaic 4 | 4 |
| T3 | trochaic | Elizabeth Barrett Browning, "Lady Geraldine's Courtship" (1844) | `ebb-works-v2.txt` (1381746) | from line 3866 to the poem's end; numbered quatrains | trochaic 8 | 4 |
| T4 | trochaic | Robert Browning, "A Toccata of Galuppi's" (1855) | `browning-selections.txt` (1333910) | lines 1250–1311 (strip fused line numbers) | trochaic 8 | 4 |
| T5 | trochaic | Robert Browning, "One Word More" (1855) | `browning-selections.txt` (1333910) | from line 5579 to the poem's end, before "ABT VOGLER" (strip fused line numbers) | trochaic 5 | 4 |
| A1 | anapestic | Thomas Campbell, "Lochiel's Warning" (1802) | `campbell-works.txt` (1381824) | from line 6196 to the poem's end (speaker names end stanzas) | anapestic 4 | 3 |
| A2 | anapestic | Thomas Campbell, "Exile of Erin" (1801) | `campbell-works.txt` (1381824) | lines 9485–9572 | anapestic 4 | 3 |
| A3 | anapestic | Poe, "Ulalume" (1847) | `poe-complete-poetical.txt` (1354385) | from line 579 to the poem's end. Nothing else in this book is a candidate: it holds *The Raven* (development) and quotes *The Bridge of Sighs* (research/23) | anapestic 3 | 4 |
| A4 | anapestic | William Morris, *The Story of Sigurd the Volsung* (1876) | `morris-sigurd.txt` (1390091) | from line 118 (Book I) | anapestic 6 (long lines) | 7 |
| A5 | anapestic | Samuel Woodworth, "The Bucket" ("The Old Oaken Bucket", 1817) | `home-book-verse-v1.txt` (1366640) | lines 20332–20363 | anapestic 4 | 3 |
| D1 | dactylic | Arthur Hugh Clough, *The Bothie of Tober-na-Vuolich* (1848) | `clough-poems.txt` (1320984) | from line 11351 to the poem's end | dactylic 6 | 7 |
| D2 | dactylic | Arthur Hugh Clough, *Amours de Voyage* (1858) | `clough-amours.txt` (1233312) | the poem, from line 40 | dactylic 6 | 6 |
| D3 | dactylic | Longfellow, tr. of Tegnér, "The Children of the Lord's Supper" (1841) | `longfellow-complete.txt` (1354388) | lines 41160–41523 | dactylic 6 | 5 |
| D4 | dactylic | Robert Browning, "The Lost Leader" (1845) | `browning-selections.txt` (1333910) | lines 827–861 only (the next poem, "How They Brought the Good News", is a spent development poem) | dactylic 4 | 2 |
| C1 | common metre | Longfellow, "The Wreck of the Hesperus" (1840) | `longfellow-complete.txt` (1354388) | lines 2328–2439 | common metre | 4 |
| C2 | common metre | Wordsworth, "Lucy Gray" (1800) | `lyrical-ballads-1800-v2.txt` (1299640) | from line 1223 to the poem's end | common metre | 4 |
| C3 | common metre | Macaulay, "Horatius" (*Lays of Ancient Rome*, 1842) | `macaulay-lays.txt` (1294311) | the poem, from its first line (line 378) | common metre (ballad metre) | 5 |
| C4 | common metre | Thomas Hardy, "The Darkling Thrush" (1900) | `hardy-past-present.txt` (1321092) | lines 2866–2905 | common metre (double) | 3 |
| C5 | common metre | Goldsmith, "The Hermit" ("Edwin and Angelina", 1766) | `goldsmith-poems.txt` (1381669) | lines 1296–1505 (the poem's own text, not the contents or notes) | common metre | 4 |
| F1 | free verse | H.D., *Sea Garden* (1916) | `hd-sea-garden.txt` (1333280) | the poems, from line 85 | free | 4 |
| F2 | free verse | Lola Ridge, *The Ghetto, and Other Poems* (1918) | `ridge-ghetto.txt` (1362283) | the poems, from line 69 | free | 4 |
| F3 | free verse | William Carlos Williams, *Al Que Quiere!* (1917) | `williams-al-que-quiere.txt` (1220106) | the poems, from line 143 | free | 4 |
| F4 | free verse | *Some Imagist Poets* (1915 anthology) | `imagist-1915.txt` (1337352) | the poems, from line 63 | free | 4 |
| F5 | free verse | Walt Whitman, *Drum-Taps* (1865) | `whitman-drum-taps.txt` (1258848) | the poems, from line 9 | free | 4 |

Totals: iambic 20, trochaic 20, anapestic 20, dactylic 20, common metre 20 (100 metrical); free verse 20.

**A free-verse passage** is a stanza from a work whose author wrote it without a regular meter. The work sets the
label. It is replaced only if **both** labellers independently say the whole stanza keeps one regular meter **and** the
reconciler agrees (logged; its detector output is still reported, without a bar).

## Reserve list (fixed order, per kind)
Same-work replacements come first (rule 4). Then:

| Kind | Order | Author, work (year) | Book file (ZIM entry) | Where | k |
|---|---|---|---|---|---|
| iambic | R-I1 | Arthur Hugh Clough, *Mari Magno* (1862) | `clough-poems.txt` (1320984) | from line 18164 to its end | 4 |
| trochaic | R-T1 | *Kalevala* (Crawford), continued | as T2 | the eligible stanza after the last one taken (rule 4) | as needed |
| anapestic | R-A1 | Robert Southey, "The Cataract of Lodore" (1820) | `home-book-verse-v3.txt` (1366646) | lines 6149–6279 | 3 |
| dactylic | R-D1 | Southey, "The Cataract of Lodore", if R-A1 hasn't used it; otherwise *The Bothie* continued | as above | | 3 |
| common metre | R-C1 | Isaac Watts, *Hymns and Spiritual Songs* (1707) | `watts-hymns.txt` (1283036) | hymns in book order, from line 52; a stanza is one numbered verse. The book mixes common, long and short metre and rarely marks which: the labels decide (a long-metre hymn counts as iambic 4; a short-metre one is "mixed" and replaced) | 4 |
| free verse | R-F1 | Ezra Pound, *Lustra* (1916) | `pound-lustra.txt` (1299515) | the poems | 4 |
| free verse | R-F2 | John Gould Fletcher, *Irradiations: Sand and Spray* (1915) | `fletcher-irradiations.txt` (1286516) | the poems | 4 |
| free verse | R-F3 | D. H. Lawrence, *Look! We Have Come Through!* (1917) | `lawrence-look.txt` (1298414) | the poems | 4 |

**Looked at and rejected (logged so nobody re-adds them):**
- *Some Imagist Poets, 1916* — holds Amy Lowell's "Patterns", a development text (94 whole-line hits).
- Owen Meredith, *Lucile* — dramatic layout: speaker names and split half-lines make most stanzas fragments.
- Sidney, *Astrophel and Stella* (PG 1335870 edition) — one line per paragraph, no sonnet breaks, old spelling.
- Elizabeth Barrett Browning, "The Cry of the Children" — stanzas alternate 5- and 4-beat lines (would be "mixed").
- Scott, *The Lady of the Lake* (incl. "Hail to the Chief") — a line of it is quoted in `Scansion.swift` and lines are
  quoted in `pdtext/zim-verse-dev/marmion.txt`, so the work is used.
- Browning, "Saul" — in the development file `browning-dramatic-romances.html`.
- Goldsmith, "The Traveller" — three lines quoted in `marmion.txt`. Goldsmith's "The Deserted Village" — research/25.
- Moore, "Believe me, if all those endearing young charms"; Wolfe, "The Burial of Sir John Moore" — 4/3 anapestic
  alternation (no label for it).
- Not in the ZIM: Sandburg's *Chicago Poems* and *Cornhuskers*, Swinburne's *Poems and Ballads* (first series),
  Browning's *Fifine*, Drayton's *Poly-Olbion*, Meredith's *Modern Love*, Shenstone, Moore's *Irish Melodies*,
  Scott's "Bonnie Dundee", Carpenter's *Towards Democracy*, the *Olney Hymns*, Longfellow's "Elizabeth".

## Overlap check (done 2026-12-04, before any passage was picked)
**Question:** has any line of a candidate work been seen anywhere in this project before?

**Corpus searched** (`overlap/corpus-manifest.txt`, 1,730 sources, 31.2 MB, SHA-256 in `overlap/corpus.sha256`):
- every text blob in the repo's object store: all branches (`master`, `beat-view`, `rhyme-panel`, `folder-lock`, the
  `origin/*` copies), all history, and unreachable objects too: 524 blobs (`overlap/git-blobs.txt`). This covers
  `research/probes/`, the app source and self-tests, every research note and every deleted file;
- the working files of the three other worktrees and of the ExtSSD clone, read only (`*.md *.txt *.tsv *.swift *.sh
  *.awk *.json *.html`, no `.git`, no `.build`). Nothing was run in those folders;
- everything in `marginalia-build/pdtext/` (the essay corpus, `zim-verse/`, `zim-verse-dev/`, `zim-verse2/`),
  `scansion2-test/`, `reviews/`, `zimtext/`, and the notes and sources of `promptprobe/` and `demo/`.

**Not searchable:** research/25's verifier hand-scanned 30 lines (`handscan.tsv`) that aren't on disk. Its works are
named in research/25 (Goldsmith's *Deserted Village*; Hardy's "Channel Firing" and "The Voice"; Wordsworth's "A
slumber did my spirit seal" and "The Reverie of Poor Susan"; Blake's *Songs of Innocence* "Introduction"; Amy Lowell's
"The Taxi"). None is a candidate.

**Method** (`overlap/overlap.awk`, awk only): every line of every candidate book (whole book, not just the poem) and of
the anthology poems' ranges (`overlap/candidate-lines.tsv`, 208,990 lines) is normalised to lower-case letters and
single spaces. Lines of 5+ words are cut into 5-word runs; lines of 3–4 words are kept whole. Every corpus line is
normalised the same way (split at HTML tags, `|`, tabs and ` / ` first) and every 3-, 4- and 5-word run in it is
looked up. A **whole-line hit** means every run of the candidate line occurs somewhere in the corpus. Results:
`overlap/hits.tsv` (per line: book, line, words, runs hit, first source, text) and `overlap/summary.txt`.

**Positive control:** the check finds what it should. Browning's books score 1,949 and 1,069 whole-line hits, nearly
all from the development file `browning-dramatic-romances.html`; the lines of "How They Brought the Good News" (a
spent spot-check poem) after "The Lost Leader" are found in `verifier-spotcheck.txt`; Tennyson's CVI is found in
*Beauties of Tennyson*; *Some Imagist Poets, 1916* is found to hold "Patterns".

**Inside the chosen poems' ranges (main list):**
| Work | Lines checked (whole book) | Whole-line hits inside the poem | What they are | Action |
|---|---|---|---|---|
| I1 Sonnets from the Portuguese | 665 | 0 (1 hit is the book title in `se-pd-filter.tsv`) | — | none |
| I2 In Memoriam | 2,962 | 32 + 1 | CVI ("Ring out, wild bells"), all of it, in *Beauties of Tennyson* | CVI out (above); stanzas with any hit are ineligible |
| I3 North of Boston | 2,076 | 6, all 3-word dialogue scraps ("Who is it?") found in the essays | chance | their stanzas ineligible (rule 2) |
| I4 Michael | (book 3,200) | 0 | — | none |
| I5 A Shropshire Lad | 1,356 | 3, all 3–4 words ("Under the sun.") | chance | stanzas ineligible |
| T1 Phoenix and the Turtle | 70 | 0 (the author line) | — | none |
| T2 Kalevala | 22,841 | 16: stock phrases shared with Hiawatha and prose ("In the middle of the forest.") | chance, but strict | stanzas ineligible |
| T3 Lady Geraldine | (book 4,721) | 0 | — | none |
| T4 Toccata | (book 9,054) | 0 | — | none |
| T5 One Word More | (book 9,054) | 0 | — | none |
| A1 Lochiel's Warning | (book 7,423) | 0 | — | none |
| A2 Exile of Erin | (book 7,423) | 0 | — | none |
| A3 Ulalume | (book 4,237) | 0 | — | none |
| A4 Sigurd | 9,903 | 9, all 3-word speech tags ("And he spake:") or the copyright line | chance | stanzas ineligible |
| A5 The Bucket | 28 | 0 | — | none |
| D1 Bothie | (book 12,695) | 0 | — | none |
| D2 Amours de Voyage | 1,321 | 0 | — | none |
| D3 Children of the Lord's Supper | 354 | 0 | — | none |
| D4 The Lost Leader | (book 9,054) | 0 | — | none |
| C1 Wreck of the Hesperus | 89 | 0 | — | none |
| C2 Lucy Gray | (book 3,200) | 1: "To serve them for a guide." (6 words; also in Paine's *Age of Reason*) | chance, but strict | its stanza ineligible |
| C3 Horatius | 2,067 | 0 | — | none |
| C4 Darkling Thrush | (book 2,797) | 0 | — | none |
| C5 The Hermit | (book 3,065) | 0 | — | none |
| F1 Sea Garden | 1,058 | 28, short lines (3–4 words) found in the essays and elsewhere | chance | stanzas ineligible |
| F2 The Ghetto | 1,696 | 13, short lines | chance | stanzas ineligible |
| F3 Al Que Quiere! | 1,597 | 32, short lines | chance | stanzas ineligible |
| F4 Some Imagist Poets (1915) | 1,120 | 35, short lines and the copyright line | chance | stanzas ineligible |
| F5 Drum-Taps | 1,270 | 8, short lines | chance | stanzas ineligible |

Lines with some 5-word runs found but not all ("partial") were read: every one is a stock phrase ("On the borders of
the", "To the bottom of the"). None is a quotation.

**Titles and authors** (`overlap/corpus-titles.tsv`, `overlap/gitgrep-titles.txt`): every title above, searched
case-insensitively in the corpus, with `git grep` on each of the 7 branch refs and with `git log --all -S`. Hits:
*Kalevala* (a catalogue row in `research/data/se-pd-filter.tsv`, no text, and a mention in Hiawatha's notes), *Lady of
the Lake* (Marmion's notes; the work is rejected above), "Lustra" (only inside words like *illustrate*), "In Memoriam"
(a heading in `marmion.txt`), "The Ghetto" (a phrase in the Browning file), "Lochiel" (a mention in Paine). Authors
Goldsmith, Southey, Macaulay and Longfellow are named in research notes, self-tests and catalogue rows for *other*
works (listed above as used or rejected). **No candidate work's text was found in the project apart from the lines
listed.**

**The extractor repeats the line check on every picked passage** with the same script against a corpus rebuilt on the
day (so anything committed since today is covered) and logs it before labelling.

**Addendum (same day):** commit `94b8f45` (encryption notes, another workflow) landed on `master` at 11:08, just after
the corpus was taken from the object store (11:07). Its three files were checked the same way: one whole-line hit, a
4-word chance phrase in `DECISIONS.md` ("stay as they are—", F3 line 1222). That stanza is ineligible by rule 2.
