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
(Filled in after the run.)
