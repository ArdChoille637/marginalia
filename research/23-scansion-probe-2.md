# Second scansion probe (P2b): beat patterns and meter family on new works — 2026-12-03

**Question:** after the fixes listed in research/22, does `MarginaliaKit/Scansion.swift` scan public-domain verse the way a careful reader does, well enough to drive the beat view? Same question as [research/22](22-scansion-probe.md), asked on works the code has never been tuned on.

**Status:** works, line rule, conventions v2 and bars written and committed **before** any test line is extracted, labelled or scanned, and before any research/23 code change (the repo tree was clean at `6d2521c`). Results go below the line.

## Why a second probe
- research/22 **failed**: beat agreement 77/100 (bar 90), 4 wrong single-line families (bar 0), 93/100 windows (bar 100). Only coverage passed (83, bar 80).
- Michael chose **"Fix, re-test"** (DECISIONS.md, 2026-12-03): fix the defects in research/22's "What the next attempt has to fix", then test on **new lines from works not used before**, with the bars written first. **The bars are unchanged.** The beat view stays blocked until this probe passes.
- He also chose **"Show the inversion"** (rule 4 now means "next to a stressed beat") and **"Show, marked as built"** (built words are scanned, never passed off as dictionary words). Both are in conventions v2 below.
- **The research/22 lines are spent.** All 100 of them, with their gold scans, are now development lines.

What is done differently this time, from research/22's lessons:
- Every line the rule names was counted and checked to exist before this note was written (research/22 named Mariner stanza 21 and Evangeline Prelude line 21, which don't exist).
- Every text is saved, hashed and rebuilt from the ZIM by a script. No Python anywhere: Swift, awk and plain shell only.
- The test lines and the gold stay **out of the repo** until the run; only their SHA-256 hashes go into this note first (the gold's before the code freeze).
- Dev labels are relabelled to conventions v2 by an agent who never sees scanner output (research/22's dev labels were moved toward the scanner on *into*).
- The two convention gaps behind 5 misses (inversions, interjections and particles) and the *into* split are closed in the conventions.
- A new bar checks that free verse isn't given a meter.

## Source
Project Gutenberg, from Michael's local Kiwix copy: `/Volumes/ExtSSD/ProjGuten/gutenberg_en_all_2025-11.zim` (221,251,590,584 bytes). All ten test works were first published before 1900, and their authors died before 1910. Only the verse lines are copied; no Gutenberg header, licence or branding.

**Tools (dev tooling on the ExtSSD, not in the repo):**
- `zimprobe` (`/Volumes/ExtSSD/Claude/marginalia-build/zimprobe`, source [probes/zim/zimprobe.swift](probes/zim/zimprobe.swift)): `find <words>` lists entries, `get <index>` prints one.
- `html2text.swift` (`/Volumes/ExtSSD/Claude/marginalia-build/zimtext/`, SHA-256 `bfc3b8311a5f6f682589f193ec97889a53bd434d03bcd8fdf826570fa79d2edc`): one ZIM HTML entry to plain text. It keeps `<br>` line breaks with their leading indent, keeps `<pre>` lines, reads `<div class="line">` as a verse line, and turns block tags into blank lines. It drops `<style>`, footnote markers (`<sup>`, note links) and page-number spans, and decodes entities.
- `make-zim-verse2.sh` (same folder, SHA-256 `b48013b8dcf365e6ac35a14ae22a40c43705d5c34349b40cc4d79da2ade6f105`) rebuilds every text below from the ZIM. A fresh rebuild on 2026-12-03 gave byte-identical files (all 16 hashes match).

Each saved text is lines A–B of `html2text`'s output for one ZIM entry, copied unchanged. Test texts are in `/Volumes/ExtSSD/Claude/marginalia-build/pdtext/zim-verse2/`.

### What can't be a test work
- research/22's eight test works: Shakespeare's Sonnets, *The Rime of the Ancient Mariner*, *The Song of Hiawatha*, *The Raven*, *A Visit from St. Nicholas*, "The Destruction of Sennacherib", *Evangeline*, "The Charge of the Light Brigade".
- Every development work in `probes/scansion-dev/dev-src.txt` and `family-dev.tsv`: the above, Byron's other Hebrew Melodies and "Song of Saul before his Last Battle" (*Works* Vol. 3), and Wordsworth's "The world is too much with us".
- Every poem in `probes/scansion-dev/verifier-spotcheck.txt` (exclusion is by poem): Keats "On First Looking into Chapman's Homer" and "La Belle Dame sans Merci"; Donne Holy Sonnets X and XIV and "A Valediction: Forbidding Mourning"; Shelley "Ozymandias"; Wordsworth "Composed upon Westminster Bridge"; Pope *An Essay on Man*; Milton *Paradise Lost*; Coleridge "Kubla Khan"; Blake "The Tyger"; Browning "How They Brought the Good News from Ghent to Aix"; Carroll "Jabberwocky"; Dickinson "Because I could not stop for Death", "I heard a Fly buzz", "Hope is the thing with feathers", "Tell all the truth but tell it slant"; Hopkins "Pied Beauty", "The Windhover", "Spring and Fall"; Whitman "Song of Myself", "When Lilacs Last in the Dooryard Bloom'd", "Out of the Cradle Endlessly Rocking"; Gray's *Elegy*.
- Anything already in a development folder (see judgement call 1).

### The ten test works
| Family | Work | Edition (PG id) | ZIM entry | `html2text` lines | Saved as | SHA-256 of the saved text |
|---|---|---|---|---|---|---|
| **Iambic** | Tennyson, "Ulysses" (1842) | *The Early Poems of Alfred Lord Tennyson*, ed. J. C. Collins (8601) | 1358287 | 10203–10272 | `ulysses.txt` | `e446968d144e43ffe7261ec7853739049b6d5204e2b0244158d5f3b44af7338f` |
| | Cowper, "The Diverting History of John Gilpin" (1782) | *The Works of William Cowper* (47790) | 1397011 | 31808–32121 | `gilpin.txt` | `fe2bc5c17e43e8fda065902c2eecb0a7c35278e32e9c037cac9aa72439d75e4c` |
| **Trochaic** | Tennyson, "Locksley Hall" (1842) | *The Early Poems of Alfred Lord Tennyson* (8601) | 1358287 | 10309–10598 | `locksley-hall.txt` | `340451232f0c46021a3fff910b93bf541f2940cb106947dc91272560e6a6fca7` |
| | Longfellow, "A Psalm of Life" (1838) | *The Complete Poetical Works of Henry Wadsworth Longfellow* (1365) | 1354388 | 1449–1492 | `psalm-of-life.txt` | `069cba24ce161d6234308182f37bd3ed28f2fed0b8a17a189265a3d70b6d7558` |
| **Anapestic** | Carroll, *The Hunting of the Snark* (1876) | Millennium Fulcrum Edition 1.2 (13) | 1367263 | 76–803 | `snark.txt` | `769e65aeafc0e3a4e7ebfdeb78f460139b5f1448421d10b044ff9dc2488b649a` |
| | Cowper, "Verses Supposed to be Written by Alexander Selkirk" (1782) | *The Works of William Cowper* (47790) | 1397011 | 30656–30717 | `selkirk.txt` | `893a34644d31d1738a9e10a6f4877dc79d80d020836b74b0a3688cf5ede10504` |
| **Dactylic** | Longfellow, *The Courtship of Miles Standish* (1858) | *The Complete Poetical Works of Henry Wadsworth Longfellow* (1365) | 1354388 | 15426–16526 | `miles-standish.txt` | `30534d2af89ddeddac3d5b4616417fa49e4c97953d21b4bdf78e01aa14cc0f54` |
| | Hood, "The Bridge of Sighs" (1844) | Palgrave, *The Golden Treasury*, Collins Clear-Type Press (19221) | 1363443 | 9341–9463 | `bridge-of-sighs.txt` | `18050cd5ccedb01ad27a603294e08fe407dabc6c7136ac118bed7f82b13f798e` |
| **Free verse** | Whitman, "Crossing Brooklyn Ferry" (1856/1881) | *Leaves of Grass* (1322) | 1294471 | 5733–5935 | `brooklyn-ferry.txt` | `958a5d5dd520a3bf7403384d5a636635d3238182dd1966f73b59a72d133e03a1` |
| | Stephen Crane, *The Black Riders and Other Lines* (1895) | 1905 reprint (40786) | 1349073 | 16–1035 | `black-riders.txt` | `4b9182ee5abd5162e9570a874036e4d9c793787df8ca66ad4a0d0009188cc2ed` |

### Counts (checked by awk on the saved texts)
| Work | Verse lines | Stanzas or paragraphs | Sections |
|---|---|---|---|
| Ulysses | 70 | 3 verse paragraphs: lines 1–32, 33–43, 44–70. A paragraph starts at a line printed with a 4-space indent; there are no blank lines | — |
| John Gilpin | 252 | 63 stanzas, all 4 lines | — |
| Locksley Hall | 194 | 97 couplets | — |
| A Psalm of Life | 36 | 9 stanzas of 4 | — |
| The Hunting of the Snark | 564 | 141 stanzas, all 4 lines | 8 Fits of 22, 21, 14, 18, 29, 18, 10, 9 stanzas |
| Alexander Selkirk | 56 | 7 stanzas of 8 | — |
| Miles Standish | 1,018 | 57 verse paragraphs (blank-line separated) | 9 sections of 86, 98, 154, 143, 145, 98, 100, 101, 93 lines |
| The Bridge of Sighs | 106 | 18 stanzas of 4 to 9 lines | — |
| Crossing Brooklyn Ferry | 132 (after joining 46 wrapped continuation lines) | 17 verse paragraphs | 9 sections of 5, 14, 29, 5, 11, 21, 6, 9, 32 lines |
| The Black Riders | 768 | 105 blank-line blocks (poem LX's indented last line prints as a block of its own) | 68 poems, I–LXVIII. LIII and LXI each have parts numbered I–III; those numerals aren't poem numbers |

No saved test text has a digit (other than Whitman's section numbers on their own lines), a square bracket, a tab, a `|`, or leftover markup.

### Judgement calls (made before any extraction, on edition, structure and provenance only, never on a line's wording)
1. **Lochinvar is out; Cowper's "Alexander Selkirk" is in** (the listed fallback). Scott's *Marmion* (PG 5077, entry 1301631) has sat in the development folder `pdtext/zim-verse-dev/marmion.txt` since 2026-12-02, unlogged. "Lochinvar" is in its Canto V, so the build track may already have read it.
2. **"The Bridge of Sighs" comes from *The Golden Treasury*, not Hood's own *Poetical Works*** (PG 15652, entry 1381827). That text is damaged: "Bash" for "Rash", "Swit" for "Swift", and the stanza breaks exist only in the HTML markup. Compared line by line, the two copies have the same 106 lines; apart from those two typos they differ only in punctuation and spelling (*dishonour*/*dishonor*, *O!*/*Oh!*).
3. **"John Gilpin" comes from Cowper's *Works*,** like "Selkirk". Of the two stand-alone editions, PG 11979 prints each line as its own paragraph, and PG 23753 prints almost no quotation marks and writes dashes as `--`. The *Works* text has 63 stanzas and true dashes. It also prints almost no quotation marks (one quoted line); that is kept as printed.
4. ***Miles Standish* and "A Psalm of Life" come from Longfellow's *Complete Poetical Works*.** The three stand-alone *Miles Standish* editions are noisy: PG 54414 loses each section's decorated first letter and fuses line numbers to line ends; PG 59216 prints one paragraph per line with illustration captions; PG 57417 is a school edition with notes. "A Psalm of Life" has no stand-alone edition.
5. **"Ulysses" and "Locksley Hall" come from Collins's *Early Poems*.** Neither has a stand-alone edition. Collins's introductions quote a few lines of each; only the poem itself is saved.
6. **Locksley Hall couplets 16–20 (lines 31–40) are out.** An exact-text check of every line of all ten test works against every development and spent file found one overlap: *Beauties of Tennyson* (PG 23597, research/22's source for the Charge, `pdtext/zim-verse/tennyson-beauties.txt`) prints those ten lines as an excerpt. They are neither test lines nor window lines, and the build track must not use that excerpt either.
7. **The Black Riders sample starts at poem II, not I.** Poem XV's first stanza is one line, which would give a one-line window. Starting at II, every chosen poem's first stanza has at least 5 lines.
8. **The Snark's meter is given by position.** Carroll's stanza alternates 4 and 3 beats, like common metre, so lines 1 and 3 get `anapestic:4` and lines 2 and 4 get `anapestic:3`.

The test texts were read while counting stanzas and comparing editions; that is unavoidable. No line's text is written into this note, and nothing in the conventions was chosen by looking at a test line: amendments a–f come from research/22 and DECISIONS.md, g and h from the texts' format. For this note no Swift source under `app/` was read, no marginalia binary was run, and no scanner output, CMUdict or published scansion was opened. (One file-names-only grep of the repo for *Marmion*/*Lochinvar*, `app/` included, found nothing.)

## The 120 test lines (chosen by position, never by content)
100 metrical lines (25 per family: 13 from the first work, 12 from the second) and 20 free-verse lines (10 per work).

**Counting:** a verse line is a printed line of the poem in the saved text. Titles, section and poem numerals, Fit headings and blank lines don't count. Lines are counted through the whole work, across sections, unless the table says otherwise. In *Leaves of Grass*, Whitman's long lines are hard-wrapped: a line indented 6 spaces continues the line above it and is joined to it with one space. A stanza or paragraph is a run of lines between blank lines, section numbers or headings; in "Ulysses", a line indented 4 spaces also starts a new paragraph.

**Line text:** as printed, trimmed, with runs of spaces collapsed to one. Punctuation, quotation marks, capitals and apostrophes (curly or straight) are kept.

**Window:** the test line, then the next lines of its stanza or paragraph, up to 3. If fewer than 3 follow, the gap is filled with the lines just before it in the same stanza or paragraph, up to 4 lines in all. A window never crosses a stanza, paragraph or section break. (Same as research/22.)

| Family | Work | Rule | meter_given | Lines |
|---|---|---|---|---|
| Iambic | Ulysses | every 5th line from line 1 (1, 6, 11, …, 61) | `iambic:5` | 13 |
| Iambic | John Gilpin | stanzas 1, 6, 11, …, 56 (every 5th); in turn line 1, 2, 3, 4, 1, 2, … of the stanza | `iambic:4` on stanza lines 1 and 3, `iambic:3` on lines 2 and 4 | 12 |
| Trochaic | Locksley Hall | couplets 16–20 removed; of the remaining 92 couplets in order, every 7th from the 1st (couplets 1, 8, 15, 27, 34, …, 90); in turn line 1, 2, 1, 2, … of the couplet | `trochaic:8` | 13 |
| Trochaic | A Psalm of Life | every 3rd line from line 1 (1, 4, 7, …, 34) | `trochaic:4` | 12 |
| Anapestic | The Hunting of the Snark | stanzas 1, 12, 23, …, 133 (every 11th, counted through all 8 Fits); in turn line 1, 2, 3, 4, 1, … | `anapestic:4` on stanza lines 1 and 3, `anapestic:3` on lines 2 and 4 | 13 |
| Anapestic | Alexander Selkirk | every 5th line from line 1 (1, 6, …, 56) | `anapestic:3` | 12 |
| Dactylic | Miles Standish | every 78th line from line 1 (1, 79, …, 937) | `dactylic:6` | 13 |
| Dactylic | The Bridge of Sighs | every 9th line from line 1 (1, 10, …, 100) | `dactylic:2` | 12 |
| Free verse | Crossing Brooklyn Ferry | every 13th line from line 1 (1, 14, …, 118) | `free` | 10 |
| Free verse | The Black Riders | line 1 of poems II, IX, XVI, …, LXV (every 7th poem from II) | `free` | 10 |

By meter: `iambic:5` ×13, `iambic:4` ×6, `iambic:3` ×6, `trochaic:8` ×13, `trochaic:4` ×12, `anapestic:4` ×7, `anapestic:3` ×18, `dactylic:6` ×13, `dactylic:2` ×12, `free` ×20.

Windows: Locksley Hall windows are the 2-line couplet (each line about 15 syllables). q101's paragraph has 2 lines. Three pairs of Psalm of Life lines share a stanza, and so a window (q039/q040, q043/q044, q047/q048). So there are 97 distinct metrical windows and 20 distinct free-verse windows. Windows are scored per row, as in research/22.

### Every line, for re-checking the extraction
"Verse line" and "window" are verse-line numbers within the work, counted as above. No line's text is given here on purpose: extraction comes after this note.

| id | family | work | verse line | where | meter_given | window (verse lines) |
|---|---|---|---|---|---|---|
| q001 | iambic | Ulysses | 1 | para 1, line 1 of 32 | `iambic:5` | 1–4 |
| q002 | iambic | Ulysses | 6 | para 1, line 6 of 32 | `iambic:5` | 6–9 |
| q003 | iambic | Ulysses | 11 | para 1, line 11 of 32 | `iambic:5` | 11–14 |
| q004 | iambic | Ulysses | 16 | para 1, line 16 of 32 | `iambic:5` | 16–19 |
| q005 | iambic | Ulysses | 21 | para 1, line 21 of 32 | `iambic:5` | 21–24 |
| q006 | iambic | Ulysses | 26 | para 1, line 26 of 32 | `iambic:5` | 26–29 |
| q007 | iambic | Ulysses | 31 | para 1, line 31 of 32 | `iambic:5` | 29–32 |
| q008 | iambic | Ulysses | 36 | para 2, line 4 of 11 | `iambic:5` | 36–39 |
| q009 | iambic | Ulysses | 41 | para 2, line 9 of 11 | `iambic:5` | 40–43 |
| q010 | iambic | Ulysses | 46 | para 3, line 3 of 27 | `iambic:5` | 46–49 |
| q011 | iambic | Ulysses | 51 | para 3, line 8 of 27 | `iambic:5` | 51–54 |
| q012 | iambic | Ulysses | 56 | para 3, line 13 of 27 | `iambic:5` | 56–59 |
| q013 | iambic | Ulysses | 61 | para 3, line 18 of 27 | `iambic:5` | 61–64 |
| q014 | iambic | John Gilpin | 1 | stanza 1, line 1 of 4 | `iambic:4` | 1–4 |
| q015 | iambic | John Gilpin | 22 | stanza 6, line 2 of 4 | `iambic:3` | 21–24 |
| q016 | iambic | John Gilpin | 43 | stanza 11, line 3 of 4 | `iambic:4` | 41–44 |
| q017 | iambic | John Gilpin | 64 | stanza 16, line 4 of 4 | `iambic:3` | 61–64 |
| q018 | iambic | John Gilpin | 81 | stanza 21, line 1 of 4 | `iambic:4` | 81–84 |
| q019 | iambic | John Gilpin | 102 | stanza 26, line 2 of 4 | `iambic:3` | 101–104 |
| q020 | iambic | John Gilpin | 123 | stanza 31, line 3 of 4 | `iambic:4` | 121–124 |
| q021 | iambic | John Gilpin | 144 | stanza 36, line 4 of 4 | `iambic:3` | 141–144 |
| q022 | iambic | John Gilpin | 161 | stanza 41, line 1 of 4 | `iambic:4` | 161–164 |
| q023 | iambic | John Gilpin | 182 | stanza 46, line 2 of 4 | `iambic:3` | 181–184 |
| q024 | iambic | John Gilpin | 203 | stanza 51, line 3 of 4 | `iambic:4` | 201–204 |
| q025 | iambic | John Gilpin | 224 | stanza 56, line 4 of 4 | `iambic:3` | 221–224 |
| q026 | trochaic | Locksley Hall | 1 | couplet 1, line 1 | `trochaic:8` | 1–2 |
| q027 | trochaic | Locksley Hall | 16 | couplet 8, line 2 | `trochaic:8` | 15–16 |
| q028 | trochaic | Locksley Hall | 29 | couplet 15, line 1 | `trochaic:8` | 29–30 |
| q029 | trochaic | Locksley Hall | 54 | couplet 27, line 2 | `trochaic:8` | 53–54 |
| q030 | trochaic | Locksley Hall | 67 | couplet 34, line 1 | `trochaic:8` | 67–68 |
| q031 | trochaic | Locksley Hall | 82 | couplet 41, line 2 | `trochaic:8` | 81–82 |
| q032 | trochaic | Locksley Hall | 95 | couplet 48, line 1 | `trochaic:8` | 95–96 |
| q033 | trochaic | Locksley Hall | 110 | couplet 55, line 2 | `trochaic:8` | 109–110 |
| q034 | trochaic | Locksley Hall | 123 | couplet 62, line 1 | `trochaic:8` | 123–124 |
| q035 | trochaic | Locksley Hall | 138 | couplet 69, line 2 | `trochaic:8` | 137–138 |
| q036 | trochaic | Locksley Hall | 151 | couplet 76, line 1 | `trochaic:8` | 151–152 |
| q037 | trochaic | Locksley Hall | 166 | couplet 83, line 2 | `trochaic:8` | 165–166 |
| q038 | trochaic | Locksley Hall | 179 | couplet 90, line 1 | `trochaic:8` | 179–180 |
| q039 | trochaic | A Psalm of Life | 1 | stanza 1, line 1 of 4 | `trochaic:4` | 1–4 |
| q040 | trochaic | A Psalm of Life | 4 | stanza 1, line 4 of 4 | `trochaic:4` | 1–4 |
| q041 | trochaic | A Psalm of Life | 7 | stanza 2, line 3 of 4 | `trochaic:4` | 5–8 |
| q042 | trochaic | A Psalm of Life | 10 | stanza 3, line 2 of 4 | `trochaic:4` | 9–12 |
| q043 | trochaic | A Psalm of Life | 13 | stanza 4, line 1 of 4 | `trochaic:4` | 13–16 |
| q044 | trochaic | A Psalm of Life | 16 | stanza 4, line 4 of 4 | `trochaic:4` | 13–16 |
| q045 | trochaic | A Psalm of Life | 19 | stanza 5, line 3 of 4 | `trochaic:4` | 17–20 |
| q046 | trochaic | A Psalm of Life | 22 | stanza 6, line 2 of 4 | `trochaic:4` | 21–24 |
| q047 | trochaic | A Psalm of Life | 25 | stanza 7, line 1 of 4 | `trochaic:4` | 25–28 |
| q048 | trochaic | A Psalm of Life | 28 | stanza 7, line 4 of 4 | `trochaic:4` | 25–28 |
| q049 | trochaic | A Psalm of Life | 31 | stanza 8, line 3 of 4 | `trochaic:4` | 29–32 |
| q050 | trochaic | A Psalm of Life | 34 | stanza 9, line 2 of 4 | `trochaic:4` | 33–36 |
| q051 | anapestic | The Hunting of the Snark | 1 | stanza 1 (Fit 1, its stanza 1), line 1 | `anapestic:4` | 1–4 |
| q052 | anapestic | The Hunting of the Snark | 46 | stanza 12 (Fit 1, its stanza 12), line 2 | `anapestic:3` | 45–48 |
| q053 | anapestic | The Hunting of the Snark | 91 | stanza 23 (Fit 2, its stanza 1), line 3 | `anapestic:4` | 89–92 |
| q054 | anapestic | The Hunting of the Snark | 136 | stanza 34 (Fit 2, its stanza 12), line 4 | `anapestic:3` | 133–136 |
| q055 | anapestic | The Hunting of the Snark | 177 | stanza 45 (Fit 3, its stanza 2), line 1 | `anapestic:4` | 177–180 |
| q056 | anapestic | The Hunting of the Snark | 222 | stanza 56 (Fit 3, its stanza 13), line 2 | `anapestic:3` | 221–224 |
| q057 | anapestic | The Hunting of the Snark | 267 | stanza 67 (Fit 4, its stanza 10), line 3 | `anapestic:4` | 265–268 |
| q058 | anapestic | The Hunting of the Snark | 312 | stanza 78 (Fit 5, its stanza 3), line 4 | `anapestic:3` | 309–312 |
| q059 | anapestic | The Hunting of the Snark | 353 | stanza 89 (Fit 5, its stanza 14), line 1 | `anapestic:4` | 353–356 |
| q060 | anapestic | The Hunting of the Snark | 398 | stanza 100 (Fit 5, its stanza 25), line 2 | `anapestic:3` | 397–400 |
| q061 | anapestic | The Hunting of the Snark | 443 | stanza 111 (Fit 6, its stanza 7), line 3 | `anapestic:4` | 441–444 |
| q062 | anapestic | The Hunting of the Snark | 488 | stanza 122 (Fit 6, its stanza 18), line 4 | `anapestic:3` | 485–488 |
| q063 | anapestic | The Hunting of the Snark | 529 | stanza 133 (Fit 8, its stanza 1), line 1 | `anapestic:4` | 529–532 |
| q064 | anapestic | Alexander Selkirk | 1 | stanza 1, line 1 of 8 | `anapestic:3` | 1–4 |
| q065 | anapestic | Alexander Selkirk | 6 | stanza 1, line 6 of 8 | `anapestic:3` | 5–8 |
| q066 | anapestic | Alexander Selkirk | 11 | stanza 2, line 3 of 8 | `anapestic:3` | 11–14 |
| q067 | anapestic | Alexander Selkirk | 16 | stanza 2, line 8 of 8 | `anapestic:3` | 13–16 |
| q068 | anapestic | Alexander Selkirk | 21 | stanza 3, line 5 of 8 | `anapestic:3` | 21–24 |
| q069 | anapestic | Alexander Selkirk | 26 | stanza 4, line 2 of 8 | `anapestic:3` | 26–29 |
| q070 | anapestic | Alexander Selkirk | 31 | stanza 4, line 7 of 8 | `anapestic:3` | 29–32 |
| q071 | anapestic | Alexander Selkirk | 36 | stanza 5, line 4 of 8 | `anapestic:3` | 36–39 |
| q072 | anapestic | Alexander Selkirk | 41 | stanza 6, line 1 of 8 | `anapestic:3` | 41–44 |
| q073 | anapestic | Alexander Selkirk | 46 | stanza 6, line 6 of 8 | `anapestic:3` | 45–48 |
| q074 | anapestic | Alexander Selkirk | 51 | stanza 7, line 3 of 8 | `anapestic:3` | 51–54 |
| q075 | anapestic | Alexander Selkirk | 56 | stanza 7, line 8 of 8 | `anapestic:3` | 53–56 |
| q076 | dactylic | Miles Standish | 1 | section I, line 1; para 1 (20 lines), line 1 | `dactylic:6` | 1–4 |
| q077 | dactylic | Miles Standish | 79 | section I, line 79; para 4 (19 lines), line 12 | `dactylic:6` | 79–82 |
| q078 | dactylic | Miles Standish | 157 | section II, line 71; para 3 (29 lines), line 2 | `dactylic:6` | 157–160 |
| q079 | dactylic | Miles Standish | 235 | section III, line 51; para 2 (41 lines), line 28 | `dactylic:6` | 235–238 |
| q080 | dactylic | Miles Standish | 313 | section III, line 129; para 6 (30 lines), line 29 | `dactylic:6` | 311–314 |
| q081 | dactylic | Miles Standish | 391 | section IV, line 53; para 5 (14 lines), line 3 | `dactylic:6` | 391–394 |
| q082 | dactylic | Miles Standish | 469 | section IV, line 131; para 8 (37 lines), line 32 | `dactylic:6` | 469–472 |
| q083 | dactylic | Miles Standish | 547 | section V, line 66; para 3 (29 lines), line 25 | `dactylic:6` | 547–550 |
| q084 | dactylic | Miles Standish | 625 | section V, line 144; para 7 (18 lines), line 17 | `dactylic:6` | 623–626 |
| q085 | dactylic | Miles Standish | 703 | section VI, line 77; para 4 (19 lines), line 4 | `dactylic:6` | 703–706 |
| q086 | dactylic | Miles Standish | 781 | section VII, line 57; para 4 (14 lines), line 14 | `dactylic:6` | 778–781 |
| q087 | dactylic | Miles Standish | 859 | section VIII, line 35; para 3 (14 lines), line 9 | `dactylic:6` | 859–862 |
| q088 | dactylic | Miles Standish | 937 | section IX, line 12; para 2 (11 lines), line 6 | `dactylic:6` | 937–940 |
| q089 | dactylic | The Bridge of Sighs | 1 | stanza 1, line 1 of 4 | `dactylic:2` | 1–4 |
| q090 | dactylic | The Bridge of Sighs | 10 | stanza 3, line 2 of 6 | `dactylic:2` | 10–13 |
| q091 | dactylic | The Bridge of Sighs | 19 | stanza 4, line 5 of 6 | `dactylic:2` | 17–20 |
| q092 | dactylic | The Bridge of Sighs | 28 | stanza 6, line 2 of 4 | `dactylic:2` | 27–30 |
| q093 | dactylic | The Bridge of Sighs | 37 | stanza 8, line 2 of 7 | `dactylic:2` | 37–40 |
| q094 | dactylic | The Bridge of Sighs | 46 | stanza 9, line 4 of 6 | `dactylic:2` | 45–48 |
| q095 | dactylic | The Bridge of Sighs | 55 | stanza 10, line 7 of 7 | `dactylic:2` | 52–55 |
| q096 | dactylic | The Bridge of Sighs | 64 | stanza 12, line 2 of 9 | `dactylic:2` | 64–67 |
| q097 | dactylic | The Bridge of Sighs | 73 | stanza 13, line 2 of 8 | `dactylic:2` | 73–76 |
| q098 | dactylic | The Bridge of Sighs | 82 | stanza 14, line 3 of 4 | `dactylic:2` | 80–83 |
| q099 | dactylic | The Bridge of Sighs | 91 | stanza 16, line 2 of 5 | `dactylic:2` | 91–94 |
| q100 | dactylic | The Bridge of Sighs | 100 | stanza 17, line 6 of 8 | `dactylic:2` | 99–102 |
| q101 | free | Crossing Brooklyn Ferry | 1 | section 1, line 1; para 1 (2 lines), line 1 | `free` | 1–2 |
| q102 | free | Crossing Brooklyn Ferry | 14 | section 2, line 9; para 4 (7 lines), line 2 | `free` | 14–17 |
| q103 | free | Crossing Brooklyn Ferry | 27 | section 3, line 8; para 6 (22 lines), line 1 | `free` | 27–30 |
| q104 | free | Crossing Brooklyn Ferry | 40 | section 3, line 21; para 6 (22 lines), line 14 | `free` | 40–43 |
| q105 | free | Crossing Brooklyn Ferry | 53 | section 4, line 5; para 7 (5 lines), line 5 | `free` | 50–53 |
| q106 | free | Crossing Brooklyn Ferry | 66 | section 6, line 2; para 10 (12 lines), line 2 | `free` | 66–69 |
| q107 | free | Crossing Brooklyn Ferry | 79 | section 6, line 15; para 11 (9 lines), line 3 | `free` | 79–82 |
| q108 | free | Crossing Brooklyn Ferry | 92 | section 8, line 1; para 14 (6 lines), line 1 | `free` | 92–95 |
| q109 | free | Crossing Brooklyn Ferry | 105 | section 9, line 5; para 16 (25 lines), line 5 | `free` | 105–108 |
| q110 | free | Crossing Brooklyn Ferry | 118 | section 9, line 18; para 16 (25 lines), line 18 | `free` | 118–121 |
| q111 | free | The Black Riders | 7 | poem II, line 1 (first stanza 10 lines) | `free` | 7–10 |
| q112 | free | The Black Riders | 81 | poem IX, line 1 (first stanza 6 lines) | `free` | 81–84 |
| q113 | free | The Black Riders | 133 | poem XVI, line 1 (first stanza 7 lines) | `free` | 133–136 |
| q114 | free | The Black Riders | 213 | poem XXIII, line 1 (first stanza 12 lines) | `free` | 213–216 |
| q115 | free | The Black Riders | 296 | poem XXX, line 1 (first stanza 8 lines) | `free` | 296–299 |
| q116 | free | The Black Riders | 380 | poem XXXVII, line 1 (first stanza 5 lines) | `free` | 380–383 |
| q117 | free | The Black Riders | 463 | poem XLIV, line 1 (first stanza 5 lines) | `free` | 463–466 |
| q118 | free | The Black Riders | 544 | poem LI, line 1 (first stanza 7 lines) | `free` | 544–547 |
| q119 | free | The Black Riders | 624 | poem LVIII, line 1 (first stanza 13 lines) | `free` | 624–627 |
| q120 | free | The Black Riders | 712 | poem LXV, line 1 (first stanza 11 lines) | `free` | 712–715 |

## Development material (the build track may tune only on this)
The build track **never opens** the test texts (`pdtext/zim-verse2/`), the extracted test lines or the gold, or any edition of a test work in the ZIM. That includes the whole of *Early Poems* (8601), Cowper's *Works* (47790), Longfellow's *Complete Poetical Works* (1365), *The Golden Treasury* (19221 and 32373), *Leaves of Grass* (1322), *The Hunting of the Snark* (13, 29888), *The Black Riders* (40786), Hood's *Poetical Works* (15652), and the stand-alone *Gilpin* and *Miles Standish* editions named above.

It may use:
- **research/22's eight works**, whole, in `pdtext/zim-verse/`. The one exception: the "From Locksley Hall" excerpt in `tennyson-beauties.txt` (judgement call 6) is off limits.
- **Everything in `probes/scansion-dev/`**: `dev-src.txt`, `dev-lines.tsv`, `family-dev.tsv`, `verifier-spotcheck.txt` and the scripts.
- **research/22's spent test set** in `probes/scansion/`: `test-lines.tsv`, `scan-A.tsv`, `scan-B.tsv`, `scans.tsv` (gold), the logs and the run files.
- **New development works**, saved in `/Volumes/ExtSSD/Claude/marginalia-build/pdtext/zim-verse-dev/` (excerpts only; none of these is a test work or a listed fallback):

| Family | Work | Source (PG id, ZIM entry, `html2text` lines) | File | SHA-256 |
|---|---|---|---|---|
| Iambic | Pope, *The Rape of the Lock* (pentameter couplets) | *The Rape of the Lock, and Other Poems* (9800, 1383918, 440–1558) | `pope-rape-of-the-lock.txt` | `dae0a321e5f5f6b953c7e03042119808d230415d12b1476913b0b193ce00ca6f` |
| Iambic | Scott, *Marmion* (tetrameter), whole poem | *Marmion* in Six Cantos (5077, 1301631); crude strip saved 2026-12-02, unlogged until now | `marmion.txt` | `fd09ea1d04174b31c4f30e112f61138a71b6d60938c2dc261601f8e0c2f10735` |
| Anapestic | Scott, "Lochinvar" (*Marmion* V; tetrameter) | same (5077, 1301631, 4721–4779) | `scott-lochinvar.txt` | `8e1f7ca9e1098a54bd38114964c3394c02ed7342989495c2a6e42bc7ec703506` |
| Trochaic | Keats, "Fancy" and "Ode" ("Bards of Passion and of Mirth") (tetrameter, mostly catalectic) | *Keats: Poems Published in 1820* (23684, 1292315, 2465–2606) | `keats-fancy-ode.txt` | `56f122736e81f28ba453deb7ad543cabcfd46e152e70d4c9ab64109f00767c7d` |
| Dactylic | Kingsley, "Andromeda" (hexameter) | *Andromeda, and Other Poems* (11064, 1235310, 92–590) | `kingsley-andromeda.txt` | `00132eecfd9b95194a55b3e5f96d2b0936f056c8c28782820b272208d40239d4` |
| Free verse | Whitman, "Song of Myself" (the verifier sampled only 2 lines) | *Leaves of Grass* (1322, 1294471, 1621–3687); excerpt only, because the book also holds "Crossing Brooklyn Ferry" | `whitman-song-of-myself.txt` | `c8a01293763ed7fb259cf64f790256b868fcc3eb91363d6c0982882ee71d7e1d` |
| Free verse | Amy Lowell, "Patterns" (1916) | *Men, Women and Ghosts* (841, 1304379, 126–241) | `lowell-patterns.txt` | `e84cdc76534081e9a486cc211815ea2001fbba71f65a91fe4160df00c94d4073` |

Also already in that folder and usable: `browning-dramatic-romances.html` (*Dramatic Romances*, PG 4253, saved 2026-12-02; it holds no test work). Byron's Hebrew Melodies and "Song of Saul" stay in development from research/22. Some development texts keep printed line numbers fused to line ends (Keats *leash;90*, Lochinvar *near; 350*); strip them before use. Whitman's wrapped lines join as in the test rule.

## Hand-scan conventions v2 (fixed before the run; labellers and code both follow them)
A scan marks each syllable as read aloud in a natural performance that respects the meter. Conventions 1–9 are research/22's. **Changes are marked [v2-a] to [v2-h].**

1. **Two marks only:** `/` beat (stressed in performance), `x` off-beat. No half stress.
2. **Polysyllables:** the primary-stressed syllable is always `/`, even where it lands off the meter's pattern (that's how an inversion shows). A secondary-stressed syllable is `/` only on a beat position. Other syllables are `x`.
   - **[v2-c] Exception: neutral two-syllable prepositions and conjunctions.** *into, unto, onto, upon, within, without, before, behind, beneath, between, beyond, below, above, across, along, among, against, around, about, after, over, under, until, unless*, used as a preposition or conjunction, are metrically neutral. The syllable on a beat is `/` and the other `x`. If the template puts neither syllable on a beat (and in free verse), they take ordinary speech stress: first syllable for *into, unto, onto, after, over, under*, second syllable for the rest. (research/22 kept *IN-to* by rule 2, while the dev labels moved to *in-TO*; four misses came from that split.)
   - **[v2-e] The poet's accent marks win** over dictionary and convention: an acute or grave on a vowel makes that syllable `/` (*Márgarét*, *áre*); *-èd* is sounded (*learnèd*); a diaeresis splits two vowels into two syllables (*Zoë*).
3. **Function-word monosyllables** (articles, prepositions, conjunctions, pronouns, auxiliaries, *to*, *of*): `x`, except on a beat position between two `x` syllables (promotion), where they are `/`.
   - **[v2-a] Line edges count as `x` for promotion** (research/22 reconciliation reading 3, now written down). A function word on a line's first beat followed by `x`, or on its last beat after `x`, is promoted.
   - **[v2-b]** Vocative and exclamatory *O* and *oh* are function words. So is existential *there*: *there* before a form of *be*, *come* or *lie* (*there was*, *there came*, *And there lay the steed*).
   - **[v2-e]** *&* is the word *and*.
4. **Content-word monosyllables** (nouns, main verbs, adjectives, adverbs): `/`, except **[v2-a] on an off-beat position directly next to a stressed syllable (a `/`) in the same phrase, where they are `x` (demotion). Line edges and phrase edges count as `x`.** So a strong monosyllable that opens a line or phrase keeps its stress as an initial inversion: *Love is too young to know what conscience is* (research/22's c013) is `/ x x / x / x /x /`, *LOVE is too YOUNG* (Michael 2026-12-03, "Show the inversion"). research/22's wording was "next to a beat", read by the code as a beat *position*, and its last sentence ("a content monosyllable ends up `/` off the beat only when the line can't be read otherwise") is **removed**.
   - **[v2-a] Order:** demotion is judged on the first marks (rules 2–4 before any demotion or promotion: polysyllables as rule 2, content monosyllables `/`, function words `x`). Promotion (rule 3) is then applied to the result. In *Love is too young*: *Love* has a line edge and *is* (`x`) beside it, so it keeps `/`; *too* is off the beat next to *young* (`/`), so it is demoted; *is* sits on a beat after `/` *Love*, so it isn't promoted.
   - **[v2-a] Phrase edge (clarification):** a punctuation mark between two words (comma, semicolon, colon, full stop, question mark, exclamation mark, dash, bracket). Nothing else is a phrase edge. Quotation marks alone are not. (research/22's reconciler also counted a fronted adverbial phrase. v2 doesn't, so that labellers and code can apply the rule the same way.)
   - **[v2-b] Adverbs are content words,** including *now, then, here, there, how, so, too* (except existential *there*, rule 3). Exclamative *how* and *what* are content words (*His eyes—how they twinkled!*). Interjections other than *O*/*oh* are content words: *ah, alas, lo, hark, ho, no, yes*.
5. **Elision:** a syllable merges or drops where the text marks it (*heav'n*, *o'er*, *dismay'd*, *th'*), or where the meter needs it and standard practice allows it (*every* as 2, *heaven* as 1, *-ed* silent unless spelled *-èd* or the meter needs it). Merged syllables count once. **[v2-e]** A printed *-èd* or diaeresis is always sounded (rule 2).
6. **Extra syllables:** a feminine (extra unstressed) ending, a headless or catalectic line and anapestic substitutions are scanned as read; they aren't forced into the template.
7. **Words:** a line is split on spaces and on em and en dashes, **[v2-g] and on a double hyphen `--` (and `—-`), which some texts print for a dash** (*The Black Riders* has 33). Leading and trailing punctuation and quotation marks are stripped. Internal apostrophes and hyphens stay inside the word. **[v2-e]** `&` is a word, not punctuation.
8. **Format:** one group of marks per word, in order, separated by single spaces, e.g. `x / x/ x / x /x /` for "Shall I compare thee to a summer's day". The number of groups equals the number of words.
9. **Alternates:** where two readings are both standard (a spondee or a demotion, say), the reconciled gold list may give one alternate full scan. **[v2-f] At most 15 of the 100 metrical lines may have one; the 20 free-verse lines may carry up to 5 more.** All are declared before the run.
10. **[v2-d] Built words** (Michael 2026-12-03, "Show, marked as built"). The gold is the performance, as before; labellers mark every word as performed and don't ask whether it's in a dictionary. A word the scanner **builds** from dictionary parts (compound, affix, elision, accent folding) is scored like any word: right if its marks match the gold. A word the scanner reports as **unknown** makes the line a miss, as before. The scanner must label built words as built; how many there are is reported.
11. **[v2-h] Free-verse lines** are scanned with no template, as plain beats (decision 5, 2026-12-02: "a plain beat display with no template"). Primary stress `/`; secondary stress and unstressed syllables `x`; function words `x` (no promotion); content monosyllables `/` (no demotion); rule 2's exceptions and rules 5–8 apply.

## Meter family (what the app may say about a line)
- Given no meter, the scanner names the line's family and foot count, or says **unclear** when two families fit about equally, or **[v2] none** when no regular meter fits. **Output vocabulary for family calls: `iambic`, `trochaic`, `anapestic`, `dactylic`, `unclear`, `none`.** A *definite* call is one of the four families.
- Common metre (*John Gilpin*) counts as iambic. The Snark's 4/3 stanza counts as anapestic.
- **Stanza window:** the test line plus up to 3 neighbouring lines from the same stanza or paragraph, as listed above. That's the realistic case, since the app scans the selection.

## Measures and bars
The first four rows are research/22's, unchanged (Michael 2026-12-02, "stricter bars"; 2026-12-03, "the bars are unchanged"). The fifth is new.

| Test | Bar |
|---|---|
| **Beat agreement:** the 100 metrical lines scanned with the work's meter given, compared word by word with the hand scan (or its declared alternate). Any group differing, including a syllable-count difference, is a miss. A line with a word the scanner reports as unknown is a miss | **≥90 of 100 lines** |
| **No wrong family, single line:** family named with no meter given | **0 lines** named as a different family |
| **Coverage, single line:** so that "unclear" or "none" can't be used to dodge the bar above | a definite family on **≥80 of 100** lines |
| **No wrong family, stanza window** | **100 of 100** windows named as the right family (`unclear` and `none` are not right) |
| **[new, stricter] Free verse not given a meter, stanza window:** the 20 free-verse windows, no meter given | **≥18 of 20** answered `none` or `unclear` |

**Reported without a bar:** beat agreement on the 20 free-verse lines (scanned with no template, rule 11); family calls on the 20 single free-verse lines; foot counts, single line and window (a window is compared with its test line's own count, except that either 4 or 3 is right in *John Gilpin* and Snark windows); per family and per work; lines with a built word and lines with an unknown word; timings.

**How this measures the brief's bar:** the brief says "≥85% line-level agreement (now ≥90%) … no line misread as a different meter family". Beat agreement is the line-level agreement. "No line misread" is measured three ways: single line, coverage and stanza window. The coverage bar and the free-verse bar are my additions: the first so that "unclear" can't be used to pass, the second because research/22's detector put a meter on every Whitman line it was shown. Michael can change any of this.

**Size:** a pass at exactly 90/100 has a 95% Wilson interval of about 83–94%.

## Rules for the run
As in research/22:
- The test lines are extracted by rule before labelling. Each line is scanned twice, independently, by labellers A and B who see neither the code, nor its output, nor CMUdict, nor published scansions, nor each other's scans. Disagreements are settled by a reconciler (same blindness) before the run, with reasons written down. Alternates are declared before the run (rule 9).
- The code is tuned only on development material, and **frozen at a commit before scoring**. That hash is recorded here.
- The frozen run is **the** result. A fix after scoring gets a separate re-run marked "tuned on the probe set".
- Two verifiers re-score the run independently from the raw files.
- The labels are by Claude, not a human prosodist. Scansion is partly judgement, and published scansions disagree. Both limits are stated with the verdict.

New for research/23:
1. **Extraction:** by an agent who labels nothing, with Swift or awk (no Python), from the saved texts after checking their SHA-256 against this note. Output `test-lines.tsv`: `id family work verse_line meter_given line window`, window lines joined with ` | `. The extractor's script and log (counts, checks, blindness) are kept. If any line or window in the table above doesn't exist, extraction stops and the problem is reported; nothing is substituted silently.
2. **Overlap check before labelling (counts only):** every test line and window line, normalised (lower case, letters and spaces), is searched in `app/` (file names and counts only; nobody reads the source), `research/probes/`, and `pdtext/zim-verse/` and `zim-verse-dev/`. A hit on a test line moves that row to the next verse line of its stanza or paragraph (the line before, if it is the last), and its window is rebuilt by the same rule. A hit on a window neighbour drops that neighbour. Every move is logged before labelling.
3. **Where the test material lives until the run:** `/Volumes/ExtSSD/Claude/marginalia-build/scansion2-test/` (test lines, A, B, gold, logs), **not the repo**, so the build track can't see it. The SHA-256 of `test-lines.tsv` is written into this note right after extraction. **The SHA-256 of the final gold file is written into this note and committed before the code freeze.** The files themselves are committed with the results, and the verifiers check both hashes.
4. **Blindness is written into every role's log**: extractor, A, B, reconciler and verifiers say what they opened and what they didn't (research/22's labeller logs didn't).
5. **Dev labels are relabelled to conventions v2** (`dev-src.txt`, so `dev-lines.tsv`, and research/22's spent gold `scans.tsv`) by an agent who never sees scanner output or the app source, before tuning starts. Every changed label is logged with its rule. **Any later dev-label change is logged as a convention change** (date, label, old, new, reason) and is never made with the scanner's output in view.
6. **No Python anywhere**, including extraction, scoring and checks. Swift, awk and plain shell only.

**Pre-run record** (filled in as each step happens):
- `test-lines.tsv` SHA-256: `af2ea184b7a629098d6677efb0fe9765af6df973ddc54f22fd2dd7eb67566902` (see "Gold fingerprint" below)
- Gold file SHA-256: `d8d59f52669e8a3cb23a3a9c256e8c6edecd423459396ed7f5c524d80f8c2090` (see "Gold fingerprint" below)
- Frozen commit: `16d130d93255ecebb6ff43f61cb1ebb7111b1e3a` (2026-12-03 18:07; recorded at scoring, see Results)

**Known limits, stated before the run:**
- Some words are probably not in CMUdict and can't be built: the Snark's nonsense names (*Snark*, *Boojum*, *Bandersnatch*, *Jubjub*) and the Native American names in *Miles Standish*. A line where the scanner reports one as unknown is a miss under the unchanged bar. The lines are chosen by position, so how many fall on such words isn't known yet. This is accepted with the works, as decision 9 ("show unknown first") stands.
- Locksley Hall windows are 2 lines, and q101's is 2 lines. Psalm of Life gives 9 distinct windows for 12 rows.
- A, B and the reconciler are all Claude and can share blind spots.
- 100 lines is a small set.

## Gold fingerprint (committed before the code freeze)
Recorded 2026-12-03 16:43 EST, after the reconciliation of A and B and before any code freeze. The files stay off-repo in `/Volumes/ExtSSD/Claude/marginalia-build/scansion2-test/` until the run (rule 3). Only these hashes are committed.

| File | SHA-256 (`shasum -a 256`) |
|---|---|
| `scans.tsv`, the final gold: 120 rows, `id family work meter_given line window scan alternate notes` | `d8d59f52669e8a3cb23a3a9c256e8c6edecd423459396ed7f5c524d80f8c2090` |
| `test-lines.tsv` (unchanged since extraction) | `af2ea184b7a629098d6677efb0fe9765af6df973ddc54f22fd2dd7eb67566902` |

- **Labeller agreement, before reconciliation:** 117 of 120 lines identical and 958 of 962 word groups. The 3 disagreements (q053, q076, q110) were all about stress on a monosyllable.
- **Alternates:** 10 metrical (cap 15) and 1 free verse (cap 5).
- **Word-class call the conventions leave open:** quantifier *all* and exclamative *such* (q053, q085, q110). Each of these lines declares both readings, so the score doesn't depend on the call.
- **Records:** every decision is in `scan-labelling-log.md` in the same folder. The awk checks (`check-gold.awk`) pass: 120 rows, groups equal words for every scan and alternate, only `/` and `x`, the alternate caps, no CR, and columns 2–6 byte-identical to `test-lines.tsv`.
- The reconciler opened no `app/` source, no scanner output, no CMUdict and no published scansion. No Python was used.

---

## Results

**Verdict: FAIL.** One of the five bars is met. Beat agreement passes, by one line: 91/100 (bar 90). The other four fail. One single line is named as the wrong family (bar 0). Only 73 single lines get a definite family (bar 80). 98 of 100 windows are named right (bar 100). 12 of 20 free-verse windows are left without a meter (bar 18). Of the 9 beat misses, 6 are words CMUdict doesn't have, 2 are code bugs and 1 is a CMUdict variant. Every family and free-verse failure is a detector failure. The beat view stays blocked.

**Frozen commit:** `16d130d93255ecebb6ff43f61cb1ebb7111b1e3a` ("Phase C2: Scansion.swift v2 …", 2026-12-03 18:07:20). HEAD was this commit when scored. `git diff 16d130d -- app/` is empty, and nothing under `app/` is untracked or ignored. The binary `marginalia-pronounce` was built at 18:06:33, after the last source edit (`Scansion.swift`, 18:06:05). The self-test binary from the same build (18:06:58) passes 342/342, 141 of them under Scansion. No Swift was edited and nothing was rebuilt for scoring. The index matches `cmudict.dict` (SHA-256 `81917843…`): 126,052 words, 135,164 pronunciations.

**Gold fingerprint check: passed.** The fingerprint commit `cff595b` (16:45:07) is an ancestor of the frozen commit. For the run, the gold and its records were copied unchanged (`cp -p`) from `marginalia-build/scansion2-test/` into [probes/scansion2/](probes/scansion2/): `scans.tsv`, `test-lines.tsv`, `scan-A.tsv`, `scan-B.tsv`, `scan-A-log.txt`, `scan-labelling-log.md`, `check-gold.awk`. In the repo, `scans.tsv` hashes to `d8d59f52669e8a3cb23a3a9c256e8c6edecd423459396ed7f5c524d80f8c2090` and `test-lines.tsv` to `af2ea184b7a629098d6677efb0fe9765af6df973ddc54f22fd2dd7eb67566902`. Both match the fingerprint. `check-gold.awk` still reports `problems=0`.

**Run:** 2026-12-03, `marginalia-pronounce batch-scan scans.tsv` with the default index. Raw output: [run-scan.tsv](probes/scansion2/run-scan.tsv). Scored with awk, no Python: [score-scan.sh](probes/scansion2/score-scan.sh) (adapted from research/22's) writes [score-scan.tsv](probes/scansion2/score-scan.tsv). A separate awk one-liner gives the same five bar numbers. A second run, and a run on `test-lines.tsv` (which has no gold columns), give the same output apart from timing. So the gold doesn't leak into the result. No fixes were made, so there is no tuned re-run.

Ids: `q001`–`q100` are the metrical lines and `q101`–`q120` the free-verse lines. (A research/22-style `c`*nnn* is `q`*nnn*, and `f`*nnn* is `q`(100+*nnn*), as the extraction log says.)

| Test | Bar | Result | |
|---|---|---|---|
| Beat agreement (meter given) | ≥90/100 | **91/100** (90 on the scan, 1 on the alternate) | PASS |
| Wrong family, single line | 0 | **1** (q042: trochaic, called iambic) | FAIL |
| Coverage, single line | ≥80/100 definite | **73/100** (72 right, 1 wrong, 27 unclear, 0 none) | FAIL |
| Wrong family, stanza window | 100/100 right | **98/100** (q096 `none`, q099 anapestic) | FAIL |
| Free verse not given a meter, window | ≥18/20 | **12/20** (all 12 `none`; 8 named a meter) | FAIL |

**More numbers (no bars):**
- Beat agreement on the 20 free-verse lines (no template, rule 11): 18/20. The misses are q106 (code) and q109 (unknown word).
- Family calls on the 20 single free-verse lines: 11 without a meter (10 unclear, 1 `none`, q107). 9 named a meter: 7 of 10 Whitman lines (q102 dactylic 4, q103 anapestic 5, q104 trochaic 8, q106 anapestic 4, q108 dactylic 8, q109 trochaic 8, q110 trochaic 8) and 2 of 10 Crane lines (q115 iambic 4, q116 dactylic 4).
- The two free-verse works fail in opposite places. All 10 Whitman windows are `none`, but 7 of his single lines get a meter. 8 of 10 Crane windows get a meter, but only 2 of his single lines do.
- Foot count, single line: 72 of the 72 right definite calls.
- Foot count, window: 96 of the 98 right windows. Off: q040 and q045 (Psalm of Life), 3, not 4. Both gold scans open on an off-beat, and the best trochaic fit of each line alone is 3 feet.
- Alternates: 10 metrical declared. The run matched the main scan on 7, the alternate on 1 (q077, *WELL-worn*) and neither on 2 (q053, q081). The one free-verse alternate line (q110) matched on the main scan.
- Every unknown-word line is right on every other word. With those six words known, beat agreement would be 97/100.
- 95% interval (Wilson) for 91/100: about 84–95%. For coverage, 73/100: about 64–81%.

### Per family
| Family | Beat | Single line: right / wrong / unclear | Feet, line (of right) | Window right | Feet, window (of right) |
|---|---|---|---|---|---|
| Iambic | 24/25 | 21 / 0 / 4 | 21/21 | 25/25 | 25/25 |
| Trochaic | 25/25 | 18 / 1 / 6 | 18/18 | 25/25 | 23/25 |
| Anapestic | 22/25 | 20 / 0 / 5 | 20/20 | 25/25 | 25/25 |
| Dactylic | 20/25 | 13 / 0 / 12 | 13/13 | 23/25 | 23/23 |
| **All metrical** | **91/100** | **72 / 1 / 27** | **72/72** | **98/100** | **96/98** |
| Free verse | 18/20 | 11 of 20 without a meter | — | 12 of 20 without a meter | — |

### Per work
| Work | Beat | Single line: right / wrong / unclear | Window right | Mean ms per line |
|---|---|---|---|---|
| Ulysses | 13/13 | 11 / 0 / 2 | 13/13 | 7.58 |
| John Gilpin | 11/12 | 10 / 0 / 2 | 12/12 | 4.58 |
| Locksley Hall | 13/13 | 13 / 0 / 0 | 13/13 | 7.10 |
| A Psalm of Life | 12/12 | 5 / 1 / 6 | 12/12 | 4.90 |
| The Hunting of the Snark | 10/13 | 11 / 0 / 2 | 13/13 | 7.10 |
| Alexander Selkirk | 12/12 | 9 / 0 / 3 | 12/12 | 5.27 |
| Miles Standish | 9/13 | 11 / 0 / 2 | 13/13 | 11.18 |
| The Bridge of Sighs | 11/12 | 2 / 0 / 10 | 10/12 | 3.58 |

| Free-verse work | Beat | Single line without a meter | Window without a meter | Mean ms per line |
|---|---|---|---|---|
| Crossing Brooklyn Ferry | 8/10 | 3/10 | 10/10 | 10.85 |
| The Black Riders | 10/10 | 8/10 | 2/10 | 4.32 |

### Beat misses (9 metrical, 2 free verse)
Causes: **(a)** code bug against the conventions, **(b)** CMUdict stress or variant, **(c)** a defensible reading the gold didn't declare, **(d)** gold-label error, **(e)** unknown word.
**Tally, metrical: (a) 2, (b) 1, (c) 0, (d) 0, (e) 6. Free verse: (a) 1, (e) 1.** q086 is disputed between (a) and (c). The beat bar passes either way.

| id | Line | Gold (alt) | Got | Cause |
|---|---|---|---|---|
| q022 | The calendrer, amazed to see | `x /xx x/ x /` | `x ??? x/ x /` | **(e)** *calendrer*, an old spelling. CMUdict has *calender*, not *calendrer* or *calenderer*. The other words match. |
| q051 | “Just the place for a Snark!” the Bellman cried, | `/ x / x x / x /x /` | `/ x / x x ? x /x /` | **(e)** *Snark*, as the note predicted. The other words match. The line-opening inversion on *Just* is right. |
| q052 | With an impudent wag of the head: | `x x /xx / x x /` | `x x ??? / x x /` | **(e)** *impudent*, an ordinary word CMUdict lacks (so is *impudence*). The other words match. |
| q053 | Such solemnity, too! One could see he was wise, | `/ x/xx / x x / x x /` (`x x/xx / x x / x x /`) | `/ x/xx / / x / x x /` | **(a)** *One*. The code's word list makes *one* a content word everywhere (`WordClasses.content`). Here it is the generic pronoun, so rule 3 makes it a function word, `x`, as both labellers marked it. As a content word just after the "!" phrase edge, the code keeps it stressed. The open call on *Such* isn't what missed: the code matched the main scan there. |
| q081 | Through the congenial gloom of the forest silent and sombre, | `/ x x/xx / x x /x /x x /x` (`/ x x/x / x x /x /x x /x`) | `/ x x/x / x x /x /x x ??` | **(e)** *sombre*. CMUdict has only *somber*. The code doesn't fold *-re* to *-er*. The other words match the alternate. |
| q082 | Not from the cannon's mouth were the tongues of fire they spake with!" | `/ x x /x / x x / x / x / x` | `/ x x /x / x x / x /x x / x` | **(b)** *fire*. CMUdict's first entry is two syllables (`F AY1 ER0`); the gold reads one (`F AY1 R`, the second). The hexameter takes either (*FIRE they \| SPAKE with* or *FI-re they \| SPAKE with*), so the code kept the first entry, as v2 asks. Its reading is defensible too; the gold declared no alternate. |
| q086 | By and by they shall marry; and there will be plenty of children!" | `/ x / x x /x x / x x /x x /x` | `/ x x / x /x x / x x /x x /x` | **(a), disputed.** *by and by*. The tagger reads both *by* as prepositions. So the code puts the second beat on *they* (promoted) and leaves the second *by* `x`. *By and by* is an adverb ("in time"), and v2-b makes adverbs content words; that gives only the gold's *by and BY*. But the gold's own note says "By, by promoted", that is, function words. Read that way, the code's alignment (a dactyl first, then a trochee) is a second rule-consistent one, which would be (c). The gold's is the natural reading. |
| q088 | Softly the youth and the maiden repeated the words of betrothal, | `/x x / x x /x x/x x / x x/x` | `/x x / x x /x x/x x / x ???` | **(e)** *betrothal*. CMUdict has neither *betrothal* nor *betroth*. The other words match. |
| q090 | Clinging like cerements; | `/x x /x` | `/x x ??` | **(e)** *cerements*. The other words match. |
| q106 (free) | The dark threw its patches down upon me also, | `x / / x /x / x/ x /x` | `x / / x /x x x/ x /x` | **(a)** *down* is an adverb here (*threw … down*), so a content word, `/` (rules 4 and 11). The code leaves *down* to the tagger, which reads it as a preposition before *upon me*. |
| q109 (free) | Stand up, tall masts of Mannahatta! stand up, beautiful hills of Brooklyn! | `/ / / / x xx/x / / /xx / x /x` | `/ / / / x ???? / / /xx / x /x` | **(e)** *Mannahatta*. The other words match. |

**The code bugs are word-class errors,** one hard-coded (*one*) and two from the tagger (*by and by*, *down upon*). research/22's other beat defects don't show here. The code chose no dictionary variant on its own (see "Built words, variants and unknown words"). All 9 words from v2-c's list match the gold: *until*, *behind* twice (once an adverb), *before* twice, *below*, *upon* twice and *among*. The line-opening inversions the reconciler lists are all kept: q003 *Vext*, q010 *Souls*, q051 *Just*, q061 *Let*, q096 *Made*.

### Family misses
| id | Test | Line or window | Expected | Got | Cause |
|---|---|---|---|---|---|
| q042 | Single line | Is our destined end or way; | trochaic | iambic 4 (margin 0.50) | **(a) detector, helped by (b).** CMUdict's first *our* is two syllables (`AW1 ER0`). That makes the line a perfect iambic tetrameter (cost 0.00). The trochaic reading needs *our* as one syllable and a catalectic last foot (cost 0.50). An 8-syllable reading needs a margin of 0.35, so the call was definite. Read alone, the line is the textbook ambiguity: 7-syllable catalectic trochaic or headless iambic. The honest call was unclear. Its window (trochaic 4) is right. |
| q096 | Window | Made her tremble and shiver; … Mad from life's history, | dactylic | `none` (0.190 per syllable) | **(a) detector.** The new window ceiling is 0.15 per syllable. Hood's stanza is irregular here (*But not the dark arch* fits no dactylic template cheaply; its best fit alone is anapestic 2), and the window costs more than the ceiling. The code's comment says the correctly named development windows cost at most 0.135, so the room under the ceiling was thin. |
| q099 | Window | Thro' muddy impurity, … Fix'd on futurity. | dactylic | anapestic 2 | **(a) detector.** Two of the four lines open on an off-beat (*Thro' MUD-dy*, *As WHEN*). Summed over the window, anapestic costs 3.20 and dactylic 3.30 (trochaic 3.30), so anapestic wins by 0.10. A window has no unclear margin (`windowUnclearMargin` is 0). The single line is unclear. |
| q113–q120 | Free-verse windows (8) | Crane, *The Black Riders*, poems XVI–LXV | `none` or `unclear` | q113 anapestic 3, q114 trochaic 3, q115 iambic 4, q116 anapestic 4, q117 anapestic 2, q118 trochaic 4, q119 trochaic 3, q120 trochaic 3 | **(a) detector.** Crane's lines are short, and each fits some template cheaply. These windows cost 0.05–0.15 per syllable, at or under the 0.15 ceiling (q115 sits exactly on it), and the irregularity rule (foot counts 3 apart, 2 lines fitting another family) didn't fire. The code's comment puts the development free-verse windows' median at 0.15. A ceiling there lets through about half of the free-verse windows that the irregularity rule doesn't catch. |

**Coverage (73, bar 80).** 27 single lines are unclear. 16 of them have 7 syllables or fewer. The Bridge of Sighs, whose lines are 4–7 syllables, gets a definite call on only 2 of 12. That is the cost of research/22's short-line fix: a short line needs a margin of at least 0.6, and 1.0 when its iambic reading opens with an inversion. The one wrong call (q042) is 7 syllables in the gold, but the detector read it as 8, so the short-line margin didn't apply. The code's own comment says its settings gave 78.4% coverage on the development lines, already under the bar before the run.

### Cause checks (frozen binary, edited input, not scored)
- q053 with *We* for *One*: the gold scan.
- q081 with *somber*: the gold's alternate.
- q082 with *flame* for *fire*: the gold scan.
- q106 (free verse) with a comma after *down*, or as *threw down its patches*: *down* is `/`.
- `detect` on q042: iambic 4 cost 0.00, trochaic 4 cost 0.50. `lookup our`: `AW1 ER0` first, then `AW1 R` and `AA1 R`.
- `lookup`, and a grep of `cmudict.dict`: *calendrer, calenderer, Snark, impudent, impudence, sombre, betrothal, betroth, cerements, cerement, Mannahatta* aren't in CMUdict. *calender*, *somber* and *fire* (2 entries) are.

### Built words, variants and unknown words
- **Built words: 31 on 25 lines** (22 words on 18 metrical lines, 9 on 7 free-verse lines). Every one is marked as built, in the `built_words` column and in the deviations. All 25 lines are right on beat.
  - Printed *-'d* forms (11): *toil'd, flow'd, widow'd, rain'd, widen'd, match'd, sigh'd, Fashion'd, cross'd, call'd, lower'd*.
  - Other printed elisions (3): *tho', Thro', o'er*.
  - Affixes (9): *braying, returnest, shipwrecked, thimbles, tameness, slenderly, nighest, Eve's*, and *Vext* as archaic *vexed*.
  - Hyphenated compounds (6): *marriage-pillows, well-worn, thumb-marks, mast-hemm'd*, and *flood-tide* twice.
  - Hyphen dropped (2): *to-day, to-night*.
- **No silent builds.** An awk check of every test word against `cmudict.dict` finds 37 words that aren't in it: 30 of the built words and the 7 unknown ones. The 31st built word, *tho'*, is in CMUdict as *tho*. The code marks it built anyway (as an elision of *though*), which is harmless.
- **Variants: none chosen.** No line reports a variant. An awk check of every scanned word against CMUdict's first entry finds no unreported departure. The only syllable-count differences are the 5 reported meter elisions: *every* 2 and *hour* 1 (q006), *dangerous* 2 (q032), *our* 1 (q042), *funeral* 2 (q044). The first entry's primary stress is `/` on every polysyllable. One compound is read against the code's own compound rule, with a deviation note: q077 *WELL-worn*. That matched the gold's alternate.
- **Unknown words: 7 on 7 lines** (6 metrical, 1 free verse): *calendrer* (q022), *Snark* (q051), *impudent* (q052), *sombre* (q081), *betrothal* (q088), *cerements* (q090), *Mannahatta* (q109). Only *Snark* and *Mannahatta* are names. The note predicted the Snark's names and the Native American names in *Miles Standish*. The sample caught one Snark name and none of the others. What it did catch is ordinary words: *impudent*, *betrothal* and *cerements* aren't in CMUdict, and *sombre* is there only as *somber*.

### Labelling
- **Agreement before reconciliation** ([log](probes/scansion2/scan-labelling-log.md)): A and B gave the same whole scan on 117 of 120 lines, and the same word group on 958 of 962. The 3 disagreements (q053, q076, q110) were all stress on a monosyllable. All three took B's scan, with A's as the alternate.
- On those lines the run matched the gold on q076 and q110. On q053 it matched B on *Such* and missed on *One* (above).
- **Alternates:** 10 metrical (cap 15) and 1 free verse (cap 5). The open word-class call (quantifier *all*, exclamative *such*) didn't decide any score: q085 and q110 matched the main scan, and q053 missed on another word.
- **Extraction** ([log](probes/scansion2/extraction-log.md), [test-lines.tsv](probes/scansion2/test-lines.tsv)): every line and window the note names exists. Nothing was substituted. Swift and awk only.
- **Rule 2's overlap check has no record before labelling, so it was run at scoring.** The extraction log leaves it "for the next steps", and no later log mentions it. At scoring, all 452 window lines (the 120 test lines included) were normalised to lower-case letters and spaces and searched with awk in `app/`, `research/probes/` (except `scansion2/`), `pdtext/zim-verse/` and `zim-verse-dev/`. Counts only. **0 hits.** The same search finds known development lines (Sonnet 18's first line is in 5 files). A count-only grep of `app/` for the ten works' titles and the unknown words also finds nothing. So no row would have moved. But the check came after labelling, not before it as rule 2 says.
- **Blindness:** the extractor, labeller A and the reconciler logged what they opened and didn't. **Labeller B left no log,** although rule 4 asks for one. B's file holds only scans and notes. Nothing records what B opened.

### Timings
- 120 lines in 0.81 s wall (`time -p`), process start and index load (5.9 ms) included.
- Per line (scan with the meter, detect the line, detect the window): mean 6.67 ms, median 6.10 ms, range 3.3–18.9 ms. The 18.9 ms is the first line.
- By work: *Miles Standish* (11.18 ms) and *Crossing Brooklyn Ferry* (10.85 ms), the long lines, are slowest. *The Bridge of Sighs* is fastest at 3.58 ms.

### Known limits
- The labels are by Claude, not a human prosodist. A, B and the reconciler are all Claude and can share blind spots.
- 100 lines is a small set. Beat agreement clears the bar by one line, and its 95% interval (84–95%) runs well below the bar.
- The beat pass counts 6 unknown-word lines as misses, as the bar says. Three code bugs are left, all word classes: hard-coded *one*, and the tagger on *by and by* and on *down upon*.
- q086's cause depends on whether *by* in *by and by* is an adverb (the conventions' class, so (a)) or a function word (the gold's own note, so (c)).
- q082: the gold reads *fire* as one syllable and the code as two. The meter takes both, and no alternate was declared.
- Family detection is the weak part. research/22's short-line wrong calls are gone, but coverage paid for it (73, bar 80). The free-verse window ceiling sits at the development free-verse median, and Crane's short lines fall under it. The single-line ceiling (0.25 per syllable) lets 7 of 10 Whitman lines through (no bar on that).
- The run prints a window cost of 0.000 when no family fits every line (q108, q110). That is a missing value, not a perfect fit.
- The window foot count is compared with the test line's own count. q040 and q045 are off (3, not 4) on lines that open on an off-beat.
- Rule 2's overlap check came after labelling (0 hits). Labeller B left no blindness log.
- The gold files are copied into the repo with these results and weren't committed when scored. That they came before the code rests on the fingerprint commit `cff595b`, an ancestor of the freeze.
- The two verifiers that "Rules for the run" call for re-scored the run after this was written; see "Corrections after verification".

## Corrections after verification (2026-12-03)
Two verifiers re-ran the frozen binary, and one compiled the frozen source (`git archive 16d130d`) with swiftc. Both re-scored the raw files with their own awk and re-ran rule 2's overlap check (0 hits). **Every number above reproduces, and the verdict stays FAIL: 1 of 5 bars met.** One verifier also re-checked all 120 gold scans by ear against conventions v2 and found none wrong against the written rules. Corrections:

1. **The code-bug list is incomplete.** "Three code bugs are left, all word classes" leaves out a fourth: **auxiliaries classed as content words.** In q010 *have*, q015 *doth*, q021 *did* and q087 *doth*, the run's deviations say "demoted", and only content monosyllables can be demoted. So the scanner took these auxiliaries for content words, against rule 3, and demotion hid it. The four lines scored as right. Outside the test set the same defect shows: *Generations have trod, have trod, have trod* comes out with *HAVE* on a beat three times. Auxiliary detection depends on the tagger reading the next word as a verb, so it fails on archaic and irregular participles.
2. **q082 is better labelled (c) than (b).** The write-up already calls the code's two-syllable *fire* defensible, with no alternate declared, and that's the definition of (c). Both labellers read one syllable, which looks like a shared blind spot. With an alternate, beat agreement would be 92/100. The tally becomes **(a) 2, (b) 0, (c) 1, (d) 0, (e) 6**, or (a) 1, (c) 2 if q086 goes to (c).
3. **q081 *sombre* is also a builder gap.** It's (e), an unknown word, but the builder already folds accents, archaic *-t*, *-'d* and dropped hyphens, and doesn't fold British *-re* to *-er*.
4. **"With those six words known, beat agreement would be 97/100" overstates it.** *cerements* (q090) has a standard three-syllable pronunciation that wouldn't match the gold's two. One verifier gave the six lines stand-in words with the gold's stress, and all six then matched; that shows the other words are right, not what the code would do with the real word.
5. **"research/22's short-line wrong calls are gone" overstates it.** q042 is the same short-line ambiguity (7-syllable trochaic or headless iambic). It escaped the short-line margin only because CMUdict's first *our* is two syllables.
6. **"The first entry's primary stress is `/` on every polysyllable"** is imprecise. CMUdict's *mankind* has two primary stresses, and the code reads two-primary words as flexible (q037 *x/*, which matches the gold).
7. **Process gap not listed:** rule 3 says the `test-lines.tsv` SHA-256 goes into the note right after extraction. It went into the extraction log and commit b20bbc6 at 16:18, but into the note only at cff595b (16:45), still before any label was used and before the code freeze.
8. **Small:** "37 words that aren't in it" counts tokens (*flood-tide* twice); it's 36 distinct words. The Black Riders has 38 double hyphens on 33 lines.

### What the verifiers found outside the test set
One verifier ran 56 unseen public-domain lines, chosen to be hard (Keats, Shakespeare, Marlowe, Donne, Shelley, Blake, Arnold, Coleridge, Wordsworth, Whitman, Crane, Masters, Dickinson's 1890 editions, two ballads, Hopkins with accents added). With the meter given: **35 match, 3 debatable, 18 miss.** That can't be compared with 91/100, because the set was picked to be hard. The misses:
- **Unknown words (10 lines):** 5 are ordinary English (*darkling, bleared, impudent*-type gaps). Closed compounds aren't split (*whitebeam, straightway*).
- **Spaced contractions (2 lines):** the 1890s Dickinson texts print *'T is*, *They 'd*, *there 's*. *'T* and *'d* come out unknown, and *'s* becomes its own syllable and can even take a beat. 96 lines of those editions have this.
- **Word classes (3 lines):** *where* is always a function word, even as an interrogative adverb (*Ay, where are they?*). Particles are left to the tagger (*Then up an' spake*). Auxiliaries, as above.
- **Alignment (3 lines):** a merged *-ing* gets demoted against rule 2 (*Whát Crying*); a silent *-ed* reading demotes *age* in Keats's *Cool'd a long age*; *I'll tell you how the sun rose* puts *rose* off the beat.
- **The beat view, as Phase D would use it** (detect the meter, then scan with it): 7 of 8 free-verse windows (Whitman, Crane, Masters) were named a meter, and the scan then forced stresses (*a MAN said TO the U-ni-VERSE*). Common-metre lines that open with an anapest get a phantom fourth beat (*And a wealthy wife was she*). *To be, or not to be* alone is called dactylic 4.

**What worked there:** Hopkins's accents read as stresses and marked built; hyphenated compounds (*full-throated, to-morrow*); Dickinson's spaced dashes.

**Also noted:** the tagger decides *by, down, up, over*, and Apple may change NLTagger between macOS versions. These results reproduce on this Mac and OS build, not necessarily on another. Of two equal-cost hexameter alignments for q086, the code picks the unnatural one. A window that no family fits prints cost 0.000 (q108, q110): a missing value, not a perfect fit.

### Gold notes from the by-ear check
No gold scan is wrong against v2. These deserved an alternate or a cleaner note, and only q082 affects the score: q082 (*fire*, two syllables), q090 (*cerements*, three syllables, which gives Hood's full dimeter), q008 (Tennyson's slow *by slow prudence to make mild*, which reads with spondees; q011, q012 and q046 got spondee alternates and q008 didn't), q076 (the natural *in the OLD COL-o-ny* is only the alternate), q086 (above).
