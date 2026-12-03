# Rhyme gold list: settling the two labellings (research/21) — 2026-12-02

**Final list:** `rhyme-pairs.tsv` (60 pairs: 20 perfect, 20 near or slant (10 near, 10 slant), 20 none).
**Inputs:** `rhyme-pick.tsv` (labeller A, who also picked the pairs) and `rhyme-blind.tsv` (labeller B, who labelled `rhyme-blind-input.tsv` without seeing A's classes).
**Definitions used:** the fixed ones in `research/21-pronunciation-probe.md`.

## Blindness
The person settling the lists (Claude) did not read any Swift source under `marginalia/app`, did not run any Marginalia binary, and did not look at any CMUdict phone strings. CMUdict was used only to check that each word is in it, with a command that prints only the words (`awk '{print $1}' cmudict.dict`).

## Checks
- **The word pairs match.** `rhyme-pick.tsv`, `rhyme-blind.tsv` and `rhyme-blind-input.tsv` have the same 60 ids and the same word pairs in the same order (`diff` of columns 1–3 is empty).
- **Every word is in CMUdict.** All 120 words (no word appears twice) were found, so no pair is "unknown". The new words `breakfast` and `fast` are in it too.
- **Class totals:** each labeller gave 20 perfect, 10 near, 10 slant and 20 none.

## Disagreements: none (0 of 60)
The two labellers gave the same class to all 60 pairs. Their reasons differ only in wording (A writes ɚ, B writes ər) and never in the tails they name.

## Second check for unclear pairs
Agreement doesn't prove a label is right, because both labellers are Claude and could share a blind spot. So every pair was checked again against the definitions. The check asked whether any **listed dictionary pronunciation** (Merriam-Webster, General American) could move the pair to a closer class under the "closest class over all pronunciations" rule, and whether the class depends on accent.

| id | pair | A | B | decision | reason |
|---|---|---|---|---|---|
| r23 | laughter / daughter | none | none | **replaced** with *breakfast / fast* (none) | Merriam-Webster lists *laughter* as ˈlaf-tər **also ˈläf-**, and *daughter* as ˈdȯ-tər, **ˈdä-**. With the first pronunciations the class is none (æftɚ / ɔtɚ). The closest-pronunciation rule can also pair the two second-listed forms, ɑftɚ / ɑtɚ: the tail vowel is the same and what follows differs (ft vs t), which makes it **near**. The answer depends on whether a regional "also" variant counts. That is an unclear pronunciation, so the pair was replaced rather than guessed. |

### The other pairs that were checked closely (all kept)
- **r08 rainbow / snow, r55 sunshine / mine** (perfect): the second part of each compound has secondary stress in Merriam-Webster (ˈrān-ˌbō, ˈsən-ˌshīn) and in American Heritage. The definitions give *daylight / night* as perfect, so this is the intended reading. Kept.
- **r22 laugh / stuff** (slant): with either listed vowel for *laugh* (æ or ɑ), the vowel differs from ʌ and f = f follows it. Slant either way. Kept.
- **r21 food / good** (slant): General American keeps u and ʊ apart, and neither word has a listed variant that would close the gap. Kept.
- **r49 pretty / city** (perfect): *pretty* has other listed forms (ˈpu̇r-tē, ˈprə-tē), but the closest one, ˈpri-tē, gives perfect. Kept.
- **r56 cough / bough, r58 foreign / reign, r04 doctor / teacher** (none): the ɔ / ɑ (cot–caught) variants don't change the class. Kept.
- **r35 basket / pocket** (none): Merriam-Webster lists only ˈbas-kət. The broad-a form ˈbäs- from eastern New England isn't General American and isn't listed. Kept.
- **r12 winter / splinter** (perfect), **r28 country / county** (none): their variants without a t (ˈwi-nər, ˈkau̇-nē) can't lower a perfect pair or raise a none pair here. Kept.
- **r57 nation / national** (none): *national* is listed only with æ (ˈnash-nəl, ˈna-shə-nᵊl). Kept.
- **r16 cold / coal, r33 go / goat** (near): the same tail vowel, and what follows it differs (ld vs l, and nothing vs t), which matches the *free / freed* example. Kept.
- **r59 hidden / kitten** (near): the t in *kitten* is a glottal stop in speech but is still /t/ in the dictionary, so it is d vs t. Kept.

## The replacement
| id | old pair | new pair | class | why |
|---|---|---|---|---|
| r23 | laughter / daughter | **breakfast / fast** | none | The tails are ɛkfəst / æst. *-fast* has no stress in *breakfast* (MW ˈbrek-fəst, the only listed form), so both the vowel and what follows it differ. It's still a "looks like it rhymes, doesn't" pair, like the one it replaces. No listed variant of either word changes the class. Both words are in CMUdict. |

**Limit:** the new pair was labelled **once**, by the person settling the lists, not twice independently like the other 59. The rules in research/21 ask for two labellings. A second blind label for r23 before the frozen run would fix this.

## Final count (command run on `rhyme-pairs.tsv`)
```
$ tail -n +2 rhyme-pairs.tsv | cut -f4 | sort | uniq -c
  10 near
  20 none
  20 perfect
  10 slant
```
That's 60 rows: 20 perfect, 20 near or slant, 20 none.

**Known limit (from research/21):** all the labels are by Claude, not by a human linguist.
