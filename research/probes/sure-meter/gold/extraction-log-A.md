# research/27 extraction log — labeller A, who also picked the passages — 2026-12-04

**Blind material. Keep out of the repo until the freeze.**
**Labeller B: this file names which candidate slot each passage came from. Don't open it. Label from `passages.txt`.**

## Read this first: four things the reconciler and verifier must decide on
1. **One agent did both jobs.** The workflow told labeller A to pick the passages and then label them. The plan (research/27, "Steps and roles") gives these to two different roles and says labellers may not open `candidates.md` or `books/`. So **labeller A is not blind** in the plan's sense: I read `candidates.md` (including its "planner expects" column), the books around each poem, and the works' names. My labels are from my own ear (see `label-log-A.md`), but they can't count as a blind label. Labeller B's label is the only blind one.
2. **The workflow's two limits disagree with the plan. I followed the plan.** The workflow said "one stanza each, 4–40 lines; at most 4 passages per work". The plan and `candidates.md` (both fingerprinted in research/27) say a passage is a stanza of **2–40 lines**, and give 5 works **5 to 7 passages** (Sigurd 7, The Bothie 7, Amours de Voyage 6, The Children of the Lord's Supper 5, Horatius 5). Following the workflow's limits would have broken the committed picking rule, which the verifier checks. Under the workflow's limits:
   - **12 passages have 2–3 lines:** p004, p028, p032, p036, p041, p049, p058, p064, p070, p071, p080, p115.
   - **5 works give more than 4 passages:** Sigurd 7, The Bothie 8 (7 + 1 reserve), Amours 6, Children of the Lord's Supper 5, Horatius 5.
   - If you want the workflow's limits, these 12 + 16 passages need re-picking. Say so and I'll redo it.
3. **Three line numbers in `candidates.md` were wrong.** The book files' fingerprints match, so the files are right and the line numbers are mistakes. I used each poem's real start, as the "Where" text says:
   - **C3 Horatius:** says "from its first line (line 378)". Line 378 is inside stanza XXIV ("Lars Porsena of Clusium / Sat in his ivory car"). The poem starts at line 113 (stanza I, "Lars Porsena of Closium / By the Nine Gods he swore"). Used 113–911.
   - **F4 Some Imagist Poets:** says "the poems, from line 63". Line 63 is "H. D." in the contents list. The poems start at line 137. Used 137–1684 (to "THE END").
   - **F5 Drum-Taps:** says "the poems, from line 9". Line 9 is in the contents list, and lines 99–238 are a prose Introduction that quotes Whitman's poems. The poems start at line 240. Used 240–1791. (Starting at 9 would have put the Introduction's quotations in the pool.)
   - **A5 The Bucket:** says lines 20332–20363, but the poem's third stanza ends at 20365. I took the whole stanza (20356–20365); cutting its last 2 lines would make a broken stanza.
4. **Two books have a blank line after every line**, so blank lines can't show where stanzas break. The planner didn't flag this (it did reject Sidney for the same layout). Books: `campbell-works.txt` (A1, A2) and `clough-poems.txt` (D1, and reserve R-I1). In these two books only, I treated blank lines as spacing, so stanzas end only at headings, numerals, speaker names, epigraphs and notes:
   - **A1 Lochiel's Warning:** each speech is a stanza (6 speeches), as `candidates.md` says ("speaker names end stanzas").
   - **A2 Exile of Erin:** the whole poem is one 40-line stanza (S = 1). k = 3 can't come from 1 stanza, so 1 passage is taken and the other 2 go to the reserve (rule 4): **R-A1 The Cataract of Lodore**.
   - **D1 The Bothie:** each canto is one stanza (9 cantos); each passage is a canto's first 40 lines. The Latin epigraph under each canto heading is not verse and was skipped (1 line, or 2 for cantos V and VII).
   - If the reconciler or verifier rejects this, A2's and D1's passages (8 + 1 reserve) and the 2 Lodore passages need another rule.

## Checks before picking
- **Book fingerprints:** all 40 books in `books/` match `overlap/books.sha256` (40 OK, 0 failed).
- **Planning files:** `candidates.md`, `overlap/overlap.awk`, `overlap/build-corpus.sh`, `overlap/corpus.txt` and `overlap/hits.tsv` match the SHA-256 values in research/27.

## How stanzas were found (scripts in `recheck-A/`, awk and shell only)
- `stz.awk` splits a line range into stanzas. A stanza ends at a blank line, a heading or numeral (Roman or Arabic), a line with no lower-case letters (all-caps titles, speaker names like "WIZARD."), a line with no letters at all (rules like "* * *"), a right-set dateline ("Pisa."), or a listed speaker name or epigraph.
- **Eligible stanza:** 2+ verse lines, not a footnote, not prose, no line marked as a whole-line hit in `overlap/hits.tsv` (or the 94b8f45 addendum).
- **Positions:** `floor((i − 0.5) × S / k) + 1`, i = 1 … k, counted among eligible stanzas in printed order (`gen.sh`, `pick.awk`).
- **Exclusions by hand, each logged:**
  - I2: section CVI (lines 3024–3062, numbered CIV in this edition) removed before counting, as `candidates.md` says. Its 8 stanzas all also had hits.
  - C5: the prose letter and its signature ("I am, Sir, yours, &c. / Oliver Goldsmith.]") before the poem aren't verse. Removed before counting (S = 40, not 41).
  - D2: two footnote stanzas (the Latin quotations starting "* Hic avidus stetit" and "* — domus Albuneae resonantis") aren't the poem's verse. Removed before counting.
  - F5: speaker names inside "Song of the Banner at Daybreak" and "The Centenarian's Story" (Poet., Pennant., Child., Father., Banner., Banner and Pennant., The Centenarian., Terminus.) end stanzas, by the plan's own rule.

## What was picked (slot → passages; S = eligible stanzas; st = stanza number in printed order)
| Slot | S | k | Taken | Passages |
|---|---|---|---|---|
| I1 | 44 | 4 | 4 | p043(st6), p092(st17), p082(st28), p057(st39) |
| I2 | 709 | 4 | 4 | p045(st89), p021(st266), p106(st444), p016(st629) |
| I3 | 12 | 4 | 4 | p044(st4), p026(st12), p090(st18), p117(st30) |
| I4 | 40 | 4 | 4 | p047(st6), p054(st16), p029(st27), p010(st37) |
| I5 | 274 | 4 | 4 | p120(st35), p100(st106), p061(st175), p035(st244) |
| T1 | 18 | 4 | 4 | p109(st3), p093(st7), p006(st12), p004(st16) |
| T2 | 1,440 | 4 | 4 | p068(st184), p065(st547), p011(st910), p112(st1272) |
| T3 | 103 | 4 | 4 | p073(st14), p099(st40), p056(st66), p063(st92) |
| T4 | 15 | 4 | 4 | p049(st2), p032(st6), p071(st10), p080(st14) |
| T5 | 19 | 4 | 4 | p113(st3), p050(st8), p062(st12), p086(st17) |
| A1 | 6 | 3 | 3 | p116(st2), p078(st4), p096(st6) |
| A2 | 1 | 3 | 1 | p009(st1); the other 2 went to R-A1 |
| A3 | 9 | 4 | 4 | p001(st3), p055(st5), p015(st7), p084(st9) |
| A4 | 1,220 | 7 | 7 | p060(st95), p064(st300), p058(st496), p119(st700), p104(st884), p089(st1070), p075(st1263) |
| A5 | 3 | 3 | 3 | p097(st1), p025(st2), p081(st3) |
| D1 | 9 | 7 | 7 | p066(st1), p095(st2), p022(st4), p040(st5), p034(st6), p118(st8), p053(st9) |
| D2 | 86 | 6 | 6 | p102(st15), p098(st42), p076(st70), p014(st99), p074(st122), p027(st143) |
| D3 | 8 | 5 | 5 | p103(st1), p069(st3), p051(st5), p018(st6), p052(st8) |
| D4 | 1 | 2 | 1 | p002(st1); this edition prints "The Lost Leader" as one 32-line stanza. The other passage went to R-D1 |
| C1 | 22 | 4 | 4 | p079(st3), p033(st9), p048(st14), p091(st20) |
| C2 | 15 | 4 | 4 | p007(st2), p039(st6), p108(st11), p067(st15) |
| C3 | 70 | 5 | 5 | p072(st8), p020(st22), p077(st36), p012(st50), p017(st64) |
| C4 | 4 | 3 | 3 | p003(st1), p023(st3), p094(st4) |
| C5 | 40 | 4 | 4 | p031(st9), p088(st19), p030(st29), p087(st39) |
| F1 | 177 | 4 | 4 | p024(st25), p005(st79), p105(st127), p037(st180) |
| F2 | 245 | 4 | 4 | p101(st34), p107(st95), p110(st161), p038(st228) |
| F3 | 180 | 4 | 4 | p042(st28), p036(st86), p059(st143), p041(st194) |
| F4 | 209 | 4 | 4 | p115(st30), p114(st94), p019(st154), p085(st221) |
| F5 | 131 | 4 | 4 | p028(st17), p083(st53), p046(st88), p070(st123) |
| R-A1 | 7 | 3 | 2 | positions 2 and 4 (i = 1, 2 of k = 3). Stanza 2 was ruled out by the overlap re-check and replaced by stanza 3: p013(st3), p111(st4) |
| R-D1 | 9 | — | 1 | R-A1 had been used, so R-D1 is "The Bothie continued": the next canto after the last one taken, wrapping to the start: canto 3, p008 |

**Totals:** 100 from metrical slots (I 20, T 20, A 18 + 2 reserve, D 19 + 1 reserve, C 20) and 20 from free-verse slots.
**Order matters for the reserves:** the A slots were filled before the D slots (the order of `candidates.md`), so R-A1 took the Lodore poem and R-D1 fell through to The Bothie.

## Line clean-up (every change is in `recheck-A/cleanup.log`)
- **Fused margin line numbers removed** (`browning-selections.txt` only): 18 lines in T4 (3), T5 (9) and D4 (6) (for example `kings,5` → `kings,`).
- **Note marks removed:** 1 line in I4 (`The CLIPPING TREE, [10] a name` → `The CLIPPING TREE, a name`).
- **Run-over lines joined (F5 only, flagged):** in this Drum-Taps edition, a verse line too long for the page carries on to the next printed line, set 12 spaces in. That carried-on part is the printer's wrap, not a half-line the poet dropped, so I joined it to its line (8 joins, in p083 and p046). The writer would type it as one line. This is a clean-up the plan doesn't list, so the reconciler should accept or undo it.
- **Long stanzas:** 12 passages are the first 40 lines of a longer stanza (I3 ×3, D1 ×7, R-D1 ×1, D3 ×1). A2 is exactly 40 lines.
- Nothing else was changed. Spelling, capitals ("MARY sat", "WE chanced"), punctuation and dashes are as printed.

## Ids and files
- Ids p001–p120 follow each passage's SHA-256 (of its text with lines joined by " / "), sorted, so slots are mixed.
- `passages.tsv`: id, work, source (book file, line range, stanza number and position), lines, text joined by " / ".
- `passages.txt`: what a blind labeller should get: each id, then its lines, then a blank line. No work, no source.
- SHA-256 when written: `passages.tsv` `a513282277ea3e08650bf6c7fb5c3595fba4cdc70be4bf289bb8be6fc98871a4`, `passages.txt` `5728be461400420d686c45bea679b8902ba9f0f7e8c4f01061e85f638450e40b`.

## What I opened and what I didn't
- **Opened:** research/27 (in the repo, read only); `candidates.md`; `overlap/` (scripts, hits, summary, addendum, books.sha256); the candidate books in `books/` around each candidate poem; the workflow script's text, to see what labeller B is told to read.
- **Ran:** `overlap/build-corpus.sh` (it reads the repo's git objects and the other worktrees' files, read only, and writes only into `r27-gold/recheck-A/`); awk and shell scripts of my own in `recheck-A/`.
- **Didn't open or run:** anything under `app/`, any scanner binary or scanner output, CMUdict, any published scansion or description of a work's meter. Nothing was built. Nothing was committed. Nothing in the repo was changed.
