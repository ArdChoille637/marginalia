# Rhyme panel check 2: the 40 query words and the overlap check (research/26) — 2026-12-03

**File:** [queries.tsv](queries.tsv): 40 query words, ids w01–w40. Header: `id`, `word`.
**Written:** 2026-12-03, before any panel code change. It's committed in the same commit as research/26.
**Picked by:** Claude, from its own knowledge of everyday English. Not a human linguist.
**This file is not the expected list.** The expected list comes later, from two blind labellers and a reconciler (research/26, "How the expected list is made").

## Blindness
- I didn't read any Swift source under `marginalia-rhyme/app` or `marginalia/app`. For `app/Sources` I ran only count-only greps (`grep -rciw`), one per candidate word, summed with awk. No line of code was printed.
- I didn't run any Marginalia binary.
- I didn't open the common-word table, `data/wordfreq`, any `run-panel.tsv`, `score/`, `regression/` or other panel output.
- From `verifier-20-queries-output.tsv` I read only the first column (`cut -f1`).
- I read: the top entry of DECISIONS.md; research/24 in full; research/21's Definitions, Verification and "Found for Phase D"; the top of research/21's rhyme labelling log; research/24's `expected-log.md`; the first lines of `expected.tsv`; and the lines of `expected.tsv` and `rhyme-pairs.tsv` that a candidate hit.
- I looked up the CMUdict pronunciations of the 70 candidate words, one word at a time. I used them only to count syllables and to see which words have more than one pronunciation. I didn't search CMUdict for rhymes.
- **Words were picked after reading research/24.** Its note and its log name research/24's 40 words. So I steered clear of words I knew were spent. The check below is still mechanical, and it caught 30 of the 70 candidates.

## The rule
A candidate is **spent** if it appears as a whole word, case ignored, in any of these:

| Source | How it was checked |
|---|---|
| `research/probes/rhyme-panel/expected.tsv` | `grep -ciw`, whole file |
| `research/probes/pronounce/rhyme-pairs.tsv` | `grep -ciw`, whole file |
| `research/probes/rhyme-panel/verifier-20-queries-output.tsv` | first column only: `cut -f1 \| grep -cix` |
| `research/24-rhyme-panel-check.md` | `grep -ciw`, whole file |
| `app/Sources` (this worktree) | `grep -rciw`, counts per file summed with awk |
| `research/probes/rhyme-panel/expected-log.md` | `grep -ciw`, whole file. **Added by me, not in the brief.** It holds research/24's labelling notes. It spent no word that `expected.tsv` didn't spend already. |

- The numbers are **matching lines**, not occurrences.
- **Stricter than the brief.** The brief says "as a query or an expected word". I counted any whole-word hit, so no hit needed a judgement call. It made a difference once: *bow* hits `rhyme-pairs.tsv` only in r08's reason column ("secondary stress on -bow", the end of *rainbow*). It's spent anyway.
- `grep -w` treats an apostrophe or a hyphen as a word break. So *love's* would count as a hit for *love*. That's stricter too.
- A spent word is replaced by the **next unused reserve**, in list order. The replacement takes the spent word's id.

The command, for each word `w`:
```
e=$(grep -ciw -- "$w" expected.tsv); p=$(grep -ciw -- "$w" rhyme-pairs.tsv)
v=$(cut -f1 verifier-20-queries-output.tsv | grep -cix -- "$w"); n=$(grep -ciw -- "$w" 24-rhyme-panel-check.md)
s=$(grep -rciw -- "$w" app/Sources | awk -F: '{s+=$NF} END{print s+0}'); l=$(grep -ciw -- "$w" expected-log.md)
```

## The candidates, in order
- **Candidates 1–40** are the first pick. **41–50** are the 10 reserves the brief asked for.
- **15 of the first 40 were spent.** Only 4 of the 10 reserves were clean, so the list was 11 words short.
- So I wrote a **second reserve list, 51–70**, in a fixed order, **before** checking it.
  - Hard cases come first (51–53), because 2 of the 5 hard cases (*wolf, circle*) were spent.
  - The rest mix verbs, adjectives, vowel-final words and words with more than one pronunciation, to replace what was lost.
  - The same rule was applied. 11 of the 20 were clean, which was just enough. The last one, *wedding*, wasn't needed (and is spent).
- Every word in the final 40 has **0 hits in every source**.

## Every candidate: hit counts and decision
Counts are matching lines. Any count above 0 spends the word.

| # | word | expected.tsv | rhyme-pairs.tsv | verifier col 1 | research/24 note | app/Sources | expected-log.md | decision |
|---|---|---|---|---|---|---|---|---|
| 1 | bloom | 0 | 0 | 0 | 0 | 0 | 0 | kept as w01 |
| 2 | honey | 0 | 1 | 0 | 0 | 0 | 0 | spent; replaced by noon |
| 3 | wolf | 0 | 0 | 0 | 0 | 1 | 0 | spent; replaced by lady |
| 4 | tide | 0 | 0 | 0 | 0 | 0 | 0 | kept as w04 |
| 5 | butterfly | 0 | 0 | 0 | 0 | 0 | 0 | kept as w05 |
| 6 | feather | 0 | 0 | 0 | 0 | 0 | 0 | kept as w06 |
| 7 | sky | 0 | 0 | 0 | 0 | 4 | 0 | spent; replaced by grief |
| 8 | wound | 0 | 0 | 0 | 0 | 0 | 0 | kept as w08 |
| 9 | thunder | 0 | 0 | 0 | 0 | 0 | 0 | kept as w09 |
| 10 | grace | 0 | 0 | 0 | 0 | 1 | 0 | spent; replaced by hurricane |
| 11 | paradise | 0 | 0 | 0 | 0 | 0 | 0 | kept as w11 |
| 12 | lonely | 0 | 0 | 0 | 0 | 2 | 0 | spent; replaced by pilgrim |
| 13 | storm | 0 | 0 | 0 | 0 | 0 | 0 | kept as w13 |
| 14 | flower | 0 | 0 | 0 | 0 | 2 | 0 | spent; replaced by prayer |
| 15 | wake | 0 | 0 | 0 | 0 | 0 | 0 | kept as w15 |
| 16 | angel | 0 | 0 | 0 | 0 | 0 | 0 | kept as w16 |
| 17 | dust | 0 | 0 | 0 | 0 | 0 | 0 | kept as w17 |
| 18 | mystery | 0 | 0 | 0 | 0 | 0 | 0 | kept as w18 |
| 19 | candle | 0 | 0 | 0 | 0 | 1 | 0 | spent; replaced by gentle |
| 20 | bow | 0 | 1 | 0 | 0 | 0 | 0 | spent; replaced by ghost |
| 21 | warmth | 0 | 0 | 0 | 0 | 0 | 0 | kept as w21 |
| 22 | hollow | 0 | 0 | 0 | 0 | 0 | 0 | kept as w22 |
| 23 | pray | 0 | 0 | 0 | 0 | 0 | 0 | kept as w23 |
| 24 | beautiful | 0 | 0 | 0 | 0 | 0 | 0 | kept as w24 |
| 25 | winter | 0 | 1 | 0 | 0 | 1 | 0 | spent; replaced by glory |
| 26 | truth | 0 | 0 | 0 | 0 | 1 | 0 | spent; replaced by weary |
| 27 | desert | 0 | 0 | 0 | 0 | 0 | 0 | kept as w27 |
| 28 | glow | 0 | 0 | 0 | 0 | 3 | 0 | spent; replaced by entrance |
| 29 | surrender | 0 | 0 | 0 | 0 | 0 | 0 | kept as w29 |
| 30 | spirit | 0 | 0 | 0 | 0 | 0 | 0 | kept as w30 |
| 31 | flame | 0 | 0 | 0 | 0 | 0 | 0 | kept as w31 |
| 32 | broken | 0 | 1 | 0 | 0 | 4 | 0 | spent; replaced by crown |
| 33 | tune | 0 | 0 | 0 | 0 | 0 | 0 | kept as w33 |
| 34 | forgotten | 1 | 0 | 0 | 0 | 0 | 3 | spent; replaced by tremble |
| 35 | shiver | 2 | 0 | 0 | 0 | 0 | 1 | spent; replaced by mourn |
| 36 | circle | 1 | 0 | 0 | 0 | 0 | 1 | spent; replaced by drift |
| 37 | beginning | 0 | 0 | 0 | 0 | 0 | 0 | kept as w37 |
| 38 | danger | 0 | 0 | 0 | 0 | 0 | 0 | kept as w38 |
| 39 | lullaby | 0 | 0 | 0 | 0 | 0 | 0 | kept as w39 |
| 40 | minute | 0 | 0 | 0 | 0 | 0 | 0 | kept as w40 |
| 41 | noon | 0 | 0 | 0 | 0 | 0 | 0 | used as w02 (for honey) |
| 42 | lady | 0 | 0 | 0 | 0 | 0 | 0 | used as w03 (for wolf) |
| 43 | grief | 0 | 0 | 0 | 0 | 0 | 0 | used as w07 (for sky) |
| 44 | hurricane | 0 | 0 | 0 | 0 | 0 | 0 | used as w10 (for grace) |
| 45 | bitter | 0 | 0 | 0 | 0 | 2 | 0 | spent (reserve) |
| 46 | town | 0 | 0 | 0 | 0 | 1 | 0 | spent (reserve) |
| 47 | memory | 0 | 0 | 0 | 0 | 13 | 0 | spent (reserve) |
| 48 | friend | 0 | 0 | 0 | 0 | 1 | 0 | spent (reserve) |
| 49 | garden | 1 | 1 | 0 | 0 | 0 | 5 | spent (reserve) |
| 50 | fear | 0 | 0 | 0 | 0 | 3 | 0 | spent (reserve) |
| 51 | depth | 0 | 0 | 0 | 0 | 6 | 0 | spent (reserve) |
| 52 | pilgrim | 0 | 0 | 0 | 0 | 0 | 0 | used as w12 (for lonely) |
| 53 | virtue | 0 | 0 | 0 | 0 | 5 | 0 | spent (reserve) |
| 54 | prayer | 0 | 0 | 0 | 0 | 0 | 0 | used as w14 (for flower) |
| 55 | wander | 0 | 0 | 0 | 0 | 2 | 0 | spent (reserve) |
| 56 | gentle | 0 | 0 | 0 | 0 | 0 | 0 | used as w19 (for candle) |
| 57 | valley | 0 | 0 | 0 | 0 | 5 | 0 | spent (reserve) |
| 58 | proud | 0 | 0 | 0 | 0 | 2 | 0 | spent (reserve) |
| 59 | fade | 0 | 1 | 0 | 0 | 0 | 0 | spent (reserve) |
| 60 | ghost | 0 | 0 | 0 | 0 | 0 | 0 | used as w20 (for bow) |
| 61 | glory | 0 | 0 | 0 | 0 | 0 | 0 | used as w25 (for winter) |
| 62 | weary | 0 | 0 | 0 | 0 | 0 | 0 | used as w26 (for truth) |
| 63 | entrance | 0 | 0 | 0 | 0 | 0 | 0 | used as w28 (for glow) |
| 64 | crown | 0 | 0 | 0 | 0 | 0 | 0 | used as w32 (for broken) |
| 65 | season | 0 | 0 | 0 | 0 | 2 | 0 | spent (reserve) |
| 66 | tremble | 0 | 0 | 0 | 0 | 0 | 0 | used as w34 (for forgotten) |
| 67 | mourn | 0 | 0 | 0 | 0 | 0 | 0 | used as w35 (for shiver) |
| 68 | holy | 0 | 0 | 0 | 0 | 1 | 0 | spent (reserve) |
| 69 | drift | 0 | 0 | 0 | 0 | 0 | 0 | used as w36 (for circle) |
| 70 | wedding | 0 | 0 | 0 | 0 | 9 | 0 | spent (reserve; not needed) |

## Totals
- **70 candidates checked; 30 spent; 40 kept.**
- Hits by source (a word can hit more than one):
  - `app/Sources`: 23 words. For 21 of them it was the only hit.
  - `rhyme-pairs.tsv`: 6 (*honey, bow, winter, broken, garden, fade*).
  - `expected.tsv`: 4 (*forgotten, shiver, circle, garden*).
  - `expected-log.md`: 4, the same 4 as `expected.tsv`.
  - research/24's note: 0. The verifier's 20 queries: 0.
- **For information, not a spent source:** *butterfly* is one of research/21's 200 syllable-count words (`probes/pronounce/syllables-dict.tsv`). It was a syllable test, not a rhyme query or rhyme. It stays. No other final word is in research/21's two syllable lists.

## The final 40
Syllables are counted on CMUdict's first pronunciation.

- **One syllable (17):** bloom, noon, tide, grief, wound, storm, prayer, wake, dust, ghost, warmth, pray, flame, crown, tune, mourn, drift.
- **Two syllables (15):** lady, feather, thunder, pilgrim, angel, gentle, hollow, glory, weary, desert, entrance, spirit, tremble, danger, minute.
- **Three syllables (8):** butterfly, hurricane, paradise, mystery, beautiful, surrender, beginning, lullaby.
- **Parts of speech:** mostly nouns. Verbs: bloom, wound, wake, pray, mourn, drift, tremble, surrender (and desert, dust, storm, thunder as verbs too). Adjectives: gentle, hollow, weary, beautiful (and minute, as *my-NOOT*).
- **Vowel-final (8):** lady, butterfly, pray, mystery, hollow, glory, weary, lullaby.
- **Rhymes that are mostly compounds, or a query that is one:**
  - Queries whose common rhymes include many compounds with a stressed second part: bloom (*bedroom, mushroom*), noon (*afternoon, honeymoon*), tide (*seaside, countryside*), wake (*snowflake, heartache*), pray (*holiday, yesterday*), storm (*snowstorm, thunderstorm*), drift (*snowdrift*), ghost (*almost*). These are the *-light* and *-day* type from research/24's "What the next attempt has to fix", item 3.
  - Queries that are themselves main stress first, then a stressed last part (*BUT-ter-FLY*): butterfly, lullaby, paradise, hurricane.
- **More than one CMUdict pronunciation, with different rhyme tails (8):**
  - wound (W AW1 N D, W UW1 N D), desert (D EH1 Z ER0 T, D IH0 Z ER1 T), minute (M IH1 N AH0 T, M AY0 N UW1 T, M AY0 N Y UW1 T), prayer (P R EH1 R, P R EY1 ER0), gentle (JH EH1 N T AH0 L, JH EH1 N AH0 L), hurricane (HH ER1 AH0 K EY2 N, HH AH1 R AH0 K EY2 N Z).
  - spirit and pilgrim differ only in an unstressed vowel (AH0 or IH0). That still changes the tail.
- **Hard cases, with few or no common perfect rhymes (4):** warmth, angel, spirit, pilgrim. This is my own judgement. I didn't search CMUdict for their rhymes.
- **Two queries are related:** pray and prayer. They came in through the fixed order (prayer is reserve 54, used for *flower*), so they stay. They aren't identical. Under the definitions they're near (prayer's second form, EY ER0 against EY).

## Known limits
- One person picked the words. "Common" and "a word a poet looks up" are my judgement.
- The first 50 didn't give 40 clean words, so a second reserve list was written. It was written in a fixed order before it was checked, and the choice of what to put in it was made knowing which kinds of word had been lost. That steers the mix, not the result.
- `app/Sources` is checked by whole word only. A test word used in code inside a longer token, such as a camel-case identifier, wouldn't be counted.
- The final 40 are visible to whoever changes the panel code. Keeping them out of development rests on research/26's rules, not on hiding them.
