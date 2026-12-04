# Labeller A log: rhyme panel check 2 (research/26), 2026-12-03

Output: `label-A.tsv`, 40 rows plus a header (ids and words match `queries.tsv`). Nothing committed.

## What I opened
- `research/probes/rhyme-panel2/queries.tsv`, all 40 words.
- `research/21-pronunciation-probe.md`: only the "Definitions" section (lines 15–24).
- `research/24-rhyme-panel-check.md`: only "What the panel is", "What the 8 fixes change" (with the 2026-12-03 amendment), "Known limits (stated now)" and the Results "Known limits" (walk(2), holden, 'nother/nother, thyme). I didn't read the rest of Results, the miss lists or the corrections.
- `/Volumes/ExtSSD/Claude/marginalia-build/data/cmudict/cmudict.dict`, with grep only. I looked up the query words, every word I list, and some tail patterns (for example `" EY1 N JH AH0 L$"`), to check classes and find junk candidates.
- `/usr/share/dict/words`, with exact lower-case grep only, to check each junk item.
- `ls` of `research/probes/rhyme-panel2/`. It showed `overlap-log.md`, `queries.tsv` and nothing else. I didn't open `overlap-log.md`.

## What I did not open
- Any Swift source under `/Volumes/ExtSSD/Claude/marginalia-rhyme/app` or `/Users/home/Claude/marginalia/app`.
- Any marginalia binary. I didn't run one.
- The frequency table or anything under `/Volumes/ExtSSD/Claude/marginalia-build/data/wordfreq`.
- Any `run-panel.tsv` or panel output, any `expected*.tsv`, the other labeller's `label-*.tsv`, and anything a reconciler wrote. None of those were in the folder when I listed it.
- Nothing in `/Users/home/Claude/marginalia`. No Python was used.

## How I chose
1. **Drafted from my own sense of everyday English first.** For each query I picked the rhymes a writer reaches for first (*bloom → room, doom, tomb*; *storm → warm, form, swarm*). I listed common words only and left out rare, archaic and technical ones. Where no common single-word perfect rhyme exists I wrote "-". That's *pilgrim, angel, warmth, beautiful, entrance, spirit, minute*.
2. **Checked every listed word against CMUdict under the definitions.** That's research/21's, with research/24's two changes: slant needs a non-empty coda, and identical needs the main stress on the same vowels. The class is the closest one over every pair of pronunciations. I wrote a small awk checker in the session scratchpad, outside the repo, and ran it on the finished TSV. All 213 listed rhymes get the class I gave them. All 80 junk items are in CMUdict and fall in perfect (64), near (15) or slant (1) for their query. None is in the identical group, and none is none or unknown.
3. **Decisions forced by CMUdict (the walk(2) lesson):**
   - *wound*: CMUdict has W AW1 N D first and W UW1 N D second. Under the closest-class rule, *ground, found, round* are perfect, so I listed them. *moon* is near through the UW form and *town* through the AW form.
   - *desert*: desert(2) is D IH0 Z ER1 T, so *hurt, dirt, alert* are perfect. *heard, earth, word* are near.
   - *entrance*: CMUdict has only the noun EH1 N T R AH0 N S. So *trance, dance, chance* are **none**, and I didn't list them. Perfect is "-". *sentence, presence, repentance* are near.
   - *minute*: minute(2) M AY0 N UW1 T makes *cute, suit, fruit* perfect, but a writer looking up the time word wouldn't expect those. Perfect is "-". *sonnet* was dropped: it's S AA1 N IH0 T, and IH0 vs AH0 in the coda breaks slant. *planet* stays as slant.
   - *hurricane*: *again* is perfect through again(2) AH0 G EY1 N, so it isn't listed as slant. The near entries are *came, name, day*.
   - *beautiful*: *dutiful* is D UW1 T IY0 F AH0 L. The IY0 vs AH0 makes it near, not perfect. CMUdict has no perfect rhyme with that tail except *beautiful*'s own forms.
   - *weary*: *here* is IY1 R, not IH1 R, so it's none and isn't listed. *near* and *fear* (IH1 R) are near.
   - *prayer*: P R EH1 R is the closest form, so *there, air, care* are perfect. *here, fear, more* are slant: R follows, and the vowel differs.
   - *angel*: the only CMUdict perfect rhymes are *archangel* and the name *angell*. Writers don't expect *archangel*, so perfect is "-".
   - *butterfly, lullaby*: the tail is the final AY2. Perfect rhymes are AY words. The coda is empty, so slant is impossible, and the extra entries are near only.
4. **Junk (must_not_show).** Each item is a name, an abbreviation, a leading-apostrophe clitic, a possessive or a non-word. Each is in CMUdict and rhymes with its query, so a careless panel could really show it. Examples: *lb* (CMUdict says "pound") for *wound*, *'round*, *'kay*, *fbi*, *dui*, *fda*, *misunder*, *ustrust*, *credithrift*, and the possessives *pilgrim's, angel's, history's, minute's*.
   - Checked against `/usr/share/dict/words` (exact lower-case match) and dropped because they're listed lower case there: *nye, blair, blake, rory, granger, naik, lori, mae*. This is the holden lesson.
   - Capitalised-only entries (*Hume, Boone, Clyde, Duane, Bruce …*) pass. They aren't lower-case entries.
   - Dropped because they don't rhyme with the query, so they aren't plausible junk: *centrust* for entrance (tail AH2 S T) and *milgram* for pilgrim (tail AE2 M).
   - Swapped out because they fall in the identical group: *pilgram, angell, mynatt*. I kept only junk that would land in perfect, near or slant.
   - Matching is exact, as in research/24. Spellings are written as CMUdict has them (*o'keefe*, *o'leary*, *'round*).
5. **Format:** tab-separated, 5 columns, comma-separated lists, lower case, no spaces. Near and slant entries are written `word:near` or `word:slant`. *mourn* has only two near entries; no slant I'd call obvious passes CMUdict (*burn, turn* are ER1 N, so they're none).

## Known limits
- "Common" and "obvious" are my judgement, not measured. The other labeller's choices will differ in places.
- *wound* and *desert*: the perfect lists rest on CMUdict's second pronunciations. A writer who means the other sense may not call them rhymes.
- A few near entries rhyme only loosely by ear (*pilgrim / wisdom*, *entrance / presence*). They're there because the definitions put them in near and no closer common rhyme exists.
