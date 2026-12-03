# Pronunciation probe (P1): rhyme classes and syllable counts — 2026-12-02

**Question:** does `MarginaliaKit/Pronounce.swift` (CMUdict plus our own Swift rules) agree with hand labels well enough to drive the rhyme panel and the beat view?

**Your go-ahead (2026-12-02):** "Accept all 15", including the CMUdict download, and "Stricter bars".

**Status:** bars and method written and committed **before** any code or run. Results are filled in below the line after the run.

## Data
- **CMUdict**, downloaded 2026-12-02 from `github.com/cmusphinx/cmudict` (master at commit `74790861f652`, 2025-10-24) to `/Volumes/ExtSSD/Claude/marginalia-build/data/cmudict/`.
  - `cmudict.dict`: 135,166 lines, SHA-256 `81917843c7f44ce2b094ac63873c2c7a4cf802040792c455ba3ca406891c3d22`.
  - Licence: BSD-style, © 1993–2015 Carnegie Mellon University. The notice is kept (`docs/licences/`, and the app bundle in Phase D).
- **Moby Pronunciator II** (cross-check, approved): **not fetched yet.** Project Gutenberg returned HTTP 503 on 2026-12-02. It isn't needed for these bars.

## Definitions (fixed before the run; the code and the hand labels both use these words)
- **Rhyme tail:** from the last vowel with stress 1 or 2 to the end of the word. If a word has no stressed vowel, from its last vowel. Stress digits are ignored when tails are compared.
- **Identical:** the same word, or a homophone (some pronunciation of each is phone-for-phone the same). Shown apart; not a true rhyme.
- **Perfect:** the tails are the same and the words aren't identical (*night / light*, *table / able*).
- **Near:** the same tail vowel, but what follows it differs (*time / mine*, *free / freed*).
- **Slant:** what follows the tail vowel is the same, but the vowel differs (*love / move*).
- **None:** anything else.
- **Several pronunciations:** the closest class over every pair of pronunciations counts (identical, then perfect, near, slant, none).
- **Unknown:** a word not in CMUdict is "unknown". Its rhyme is never guessed.

## The bars (stricter, Michael 2026-12-02)
| Test | Set | Bar |
|---|---|---|
| **Rhyme** | 60 hand-labelled pairs: 20 perfect, 20 near or slant (each labelled with its exact class), 20 non-rhymes. Common English words, chosen and labelled without running the code | **≥98% exact class agreement (at most 1 miss in 60).** Every miss explained |
| **Syllables** | 200 words that are in CMUdict, hand-counted in General American. Scored on CMUdict's **first** pronunciation. Words where speakers really differ (*fire*, *every*) may list alternate counts, **declared before the run** | **≥99.5% (at most 1 miss in 200)** |
| **Fallback estimate** | 50 held-out words **not** in CMUdict, hand-counted. The estimator is built and frozen on separate development words first | **within ±1 on ≥95% (at least 48 of 50).** Exact rate reported |

**Rules for the run:**
- The hand lists are written by labellers who don't see the code or its output. Each list is labelled twice, independently, and disagreements are settled before the run, with the reason written down.
- The code is **frozen at a commit before scoring**, and that hash is recorded here.
- The frozen run is **the** result. If a miss shows a bug and it gets fixed, the re-run is reported separately and marked "tuned on the probe set", as research/12 did.
- Labels are by Claude, not by a human linguist. That's a known limit and it's stated with the verdict.

---

## Results

**Verdict: PASS.** All three bars are met on the frozen code. One caveat on the fallback test: 6 of the 50 "held-out" words are also in the estimator's development list, so only 44 were truly held out. On those 44 the estimator is still 44/44 within ±1.

**Frozen commit:** `2321eccc4b9892c6452e03dd1be0351872054e00` ("Phase B: Pronounce.swift …"). HEAD was this commit when scored, and `app/Sources` had no changes against it. The binary `marginalia-pronounce` was built at 15:42:58, after the last source edit (15:42:40). The index matches `cmudict.dict` (same SHA-256 as above): 126,052 words, 135,164 pronunciations. The file has 135,166 lines; two pronunciations are listed twice, under a `(2)` variant (*mormonism*, *tribalism*), and the index keeps each once.

**Run:** 2026-12-02. Raw output: [run-rhyme.tsv](probes/pronounce/run-rhyme.tsv), [run-syll-dict.tsv](probes/pronounce/run-syll-dict.tsv), [run-syll-unknown.tsv](probes/pronounce/run-syll-unknown.tsv). Scored with awk and join, no Python. No fixes were made, so there is no tuned re-run.

| Test | Set | Bar | Result | |
|---|---|---|---|---|
| Rhyme | 60 pairs | ≥59/60 exact class | **60/60** | PASS |
| Syllables | 200 dictionary words, first pronunciation | ≥199/200 | **200/200** | PASS |
| Fallback estimate | 50 words not in CMUdict | ≥48/50 within ±1 | **50/50** within ±1; 48/50 exact | PASS |

**More numbers:**
- Rhyme by class: perfect 20/20, near 10/10, slant 10/10, none 20/20. No pair came back unknown.
- Syllables, if any CMUdict pronunciation may count: 200/200.
- Syllables on the main hand count only, with no alternates: 188/200 on the first pronunciation, 197/200 on any pronunciation. The 12 words that needed their alternate are listed below.
- Fallback: all 50 words came back `estimate`. None came back `dictionary`, so the unknown list is clean.
- Fallback on the 44 words not in the dev list: 44/44 within ±1, 42/44 exact.
- The estimator on its own dev list (`check-estimates`, for reference): 108/110 exact, 110/110 within ±1.

### Misses
No test had a miss against its bar. These are the closest calls.

**Fallback: not exact, but within ±1 (2)**

| Word | Hand | Got | CMUdict | Cause |
|---|---|---|---|---|
| yclept | 2 (i-klept) | 1 | not in it (grep finds no line) | **(d) the estimator.** It reads a *y* at the start of a word as a consonant, so it counts *clept*. That's right for *yes* and *yellow*, wrong for the archaic *y-* prefix. |
| cryoprotectant | 5 (krī-ō-prə-tek-tənt) | 4 | not in it | **(d) the estimator.** A *y* before *a*, *e* or *o* is always read as a glide, so *cryo* counts as one syllable. The rules do have hiatus entries for *y+a*, *y+o* and *y+e*, but they can never run, because *y* is never a vowel there. That's dead code in the estimator, not a bug against the definitions above (they don't cover the estimator). Not fixed: the code is frozen. |

**Syllables: matched only through a declared alternate (12)**

All 12 alternates were in the gold list before the code was frozen. In each case CMUdict's first pronunciation keeps a syllable the General American main label drops (for *theory*, the reverse). Cause **(b)** for all 12: CMUdict's first pronunciation differs from the GA hand label.

| Word | Hand (alt) | CMUdict first line | Other CMUdict lines |
|---|---|---|---|
| fire | 1 (2) | `fire F AY1 ER0` | `fire(2) F AY1 R` |
| hour | 1 (2) | `hour AW1 ER0` | `hour(2) AW1 R` |
| our | 1 (2) | `our AW1 ER0` | `our(2) AW1 R`, `our(3) AA1 R` |
| tired | 1 (2) | `tired T AY1 ER0 D` | none |
| choir | 1 (2) | `choir K W AY1 ER0` | none |
| theory | 3 (2) | `theory TH IH1 R IY0` | `theory(2) TH IY1 ER0 IY0` |
| every | 2 (3) | `every EH1 V ER0 IY0` | `every(2) EH1 V R IY0` |
| family | 2 (3) | `family F AE1 M AH0 L IY0` | `family(2) F AE1 M L IY0` |
| camera | 2 (3) | `camera K AE1 M ER0 AH0` | `camera(2) K AE1 M R AH0` |
| different | 2 (3) | `different D IH1 F ER0 AH0 N T` | `different(2) D IH1 F R AH0 N T` |
| general | 2 (3) | `general JH EH1 N ER0 AH0 L` | `general(2) JH EH1 N R AH0 L` |
| comfortable | 3 (4) | `comfortable K AH1 M F ER0 T AH0 B AH0 L` | none |

For the beat view this means *fire*, *every* and *family* show their fuller forms by default. For verse that's a real choice, not an error. CMUdict has a second line with the hand count for 9 of the 12.

The reconciler flagged three words to check. *supposedly* came back 4, the hand count (`supposedly S AH0 P OW1 Z AH0 D L IY0`). *poem* came back 2 (`poem P OW1 AH0 M`), so its weak alternate wasn't needed. *foyer* came back 2 (`foyer F OY1 ER0`).

### Development words in the held-out list
Six of the 50 fallback words are also in [estimator-dev.tsv](probes/pronounce-dev/estimator-dev.tsv), the list the estimator was tuned on: *doomscrolling, glamping, hangry, rewilding, staycation, upcycled*. *upcycled* is also a fixed check in `marginalia-selftest` (line 496). The rules ask for 50 held-out words; only 44 were.

The estimator got all six exactly right. They lift the exact rate a little (96% on 50, 95.5% on the 44). The ±1 result doesn't change: 44/44 on the clean words. The dev list was written at 15:16, after the unknown list was settled at 15:06. But these six are the stock examples of new English words, so picking them twice may be coincidence. The files can't tell which.

### Labelling
- **Rhyme** ([log](probes/pronounce/rhyme-labelling-log.md)): 0 disagreements in 60. One pair was replaced before the run: *laughter / daughter* (its class depends on a regional variant) became *breakfast / fast*. The new pair was labelled once, not twice.
- **Syllables, dictionary list** ([log](probes/pronounce/syllable-labelling-log.md)): 0 count disagreements in 200. 6 alternate disagreements: *magnolia*'s alternate 4 was added; *foyer, realism, dahlia, nostalgia, dual* were refused. CMUdict's first pronunciation gave the main count for all six, so no refusal cost a point.
- **Syllables, unknown list** (same log): 0 disagreements in 50.
- The logs say the labellers saw no Swift code, no binary output and no CMUdict phones.

### Timings
Index load: 4–5 ms warm, 68.5 ms the first (cold) time. Each batch run, load included, took about 0.01 s.

### Known limits
- Labels are by Claude, not by a human linguist. Both labellers are Claude and can share blind spots, so 0 count disagreements doesn't prove the labels right.
- CMUdict is one American dictionary. Its first pronunciation isn't always the most common General American form (the 12 words above). Other accents will differ more.
- The syllable bar passes partly because alternates were allowed (25 declared, 12 used). On main counts alone it would be 188/200.
- Only 44 of the 50 fallback words were truly held out (see above).
- *breakfast / fast* (r23) was labelled once, not twice as the rules ask.
- The gold lists and logs aren't committed. That they came before the code rests on file times (lists 14:58–15:07, code commit 15:45), not on a commit.
- The sets are small and mostly common words. A perfect score still allows a real error rate of up to about 5% on rhyme (60 pairs), 1.5% on syllables (200 words) and 6% on the fallback (50 words), at 95% confidence.
- The rhyme test checks the class of a given pair. It doesn't test which words the rhyme panel finds for a word.

## Verification (2026-12-02, two independent checkers)
Both checkers worked from the raw files and the frozen binary, not from this write-up.

- **Numbers:** every figure above was recomputed with awk and join and matches. Re-running all 60 pairs and all 250 words through the frozen binary gave output byte-identical to the raw files. `git diff 2321ecc -- app/` is empty; the binary is newer than every source file; the index reports the same dict SHA-256.
- **Labels:** neither checker found a wrong label. Concerns, none of which change the verdict:
  - *rainbow / snow* (r08) and *sunshine / mine* (r55) pass only because CMUdict marks their second part with stress 2. The same-shaped *window / snow* is none. The rhyme log justified keeping them with a "daylight / night" example the definitions don't contain.
  - The r-diphthong main counts are inconsistent (*fire, hour, our* main 1; *flower, power* main 2). Alternates cover both, so nothing can fail; the main-only figure would be 193/200 if all were main 2.
  - The set has no homophone pairs and no unknown words, and the several-pronunciations rule never decided a pair.
  - Held-out *frenemy* is an inflection of dev word *frenemies*. Without it: 43/43 within ±1, 41/43 exact.
  - *poem*'s alternate broke the reconciler's own rule against "also" forms. It cost nothing.

### Found for Phase D (the rhyme panel), not probe misses
These follow the definitions as written, but would make a poor panel. Phase D fixes them, with self-tests:
1. **Slant with no coda:** two vowel-final words with different vowels count as slant (*tree / go*), so *tree* gets 3,302 "slant" rhymes. Slant needs a non-empty coda.
2. **"Identical" ignores stress:** *billow / below* and *insight / incite* show as homophones. Identical should require matching stress.
3. **Ranking:** groups sort by syllable distance, then A–Z, so CMUdict surnames fill the 60-word cap. For *fire*, *tire* is rank 119; for *love*, *move* is rank 64. The panel needs a common-word ranking (a public word-frequency list or a common-word flag), and it must keep names out.
4. **Junk entries:** *dr*, leading-apostrophe clitics (*'bout, 'em*), possessives (*bright's*) and unstressed function words show as rhymes. Filter them.
5. **"Near" groups are huge** (5,900–14,000 words, since near means same vowel, any coda). Sort near by coda closeness, or show it collapsed.
6. **Stress-2 marks are uneven in CMUdict** (*ability* ends IY2, *agility* IY0), so some tails are arbitrary. Show the tail used, so a surprise is explainable.
7. **No-vowel entries** (*hmm, shh*) count 0 syllables. The beat view should mark them, not show 0.
8. **Estimator:** the *y* + vowel hiatus rules can never run (it's why *cryoprotectant* counts 4), and macOS hyphenation data isn't pinned across OS versions.
