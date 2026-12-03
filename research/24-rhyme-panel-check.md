# Rhyme panel check (P3): common rhymes, junk, regression, speed — 2026-12-03

**Question:** does the rhyme panel show the rhymes a writer expects near the top, keep junk out, and still pass research/21?

**Your go-ahead (2026-12-03):** "Fix, re-test" (DECISIONS.md). The rhyme panel is built at the same time as the scansion retry (research/23), since research/21 passed. Its 8 fixes from research/21 come first. Rules for the app: rules, CMUdict, word lists and Apple's `NLTagger` only. No AI models.

**Status:** bars and the blind expected list written and committed **before** any panel code. Results go below the line.

## Why this check
- research/21 passed. Pair classes were 60/60, syllables 200/200, and the fallback was 50/50 within ±1.
- But research/21 tested the class of a **given pair**. It didn't test which words the panel finds for a word. Its own known limits say so.
- Its list "Found for Phase D (the rhyme panel)" shows that lists built straight from those classes make a poor panel:
  - Surnames fill the top. For *fire*, *tire* is rank 119. For *love*, *move* is rank 64.
  - *tree* gets 3,302 "slant" rhymes, because two vowel-final words count as slant.
  - Junk shows up: *dr*, *'bout*, *'em*, *bright's*.
  - "Near" groups hold 5,900 to 14,000 words.
- So the panel needs its own check, with bars set now, before any code.

## What the panel is
- A lookup the writer opens himself, for one word at a time (DECISIONS 2026-12-02, answer 1).
- It **never inserts text**. Nothing goes in the margin. It's never a flag.
- It shows groups: identical (shown apart, not a true rhyme), perfect, near and slant. Each group is a ranked list.
- It's built from CMUdict, a common-word table, word lists, rules and `NLTagger`. No AI models.
- **No downloads.** The common-word table has to come from data already on this Mac. One option is word counts from the local Gutenberg ZIM, read with `zimprobe`.
- Data files live under `/Volumes/ExtSSD/Claude/marginalia-build/data/`, not in the repo.

## What the 8 fixes change
Only two of the 8 fixes change a definition. The other six change ranking, filtering or display.

**Definitions** (research/21's, with the two changes in bold):
- **Rhyme tail:** unchanged. From the last vowel with stress 1 or 2 to the end of the word. If there's no stressed vowel, from the last vowel. Stress digits are ignored when tails are compared.
- **Identical:** the same word, or a homophone: some pronunciation of each is phone-for-phone the same, **and the stress matches. Each vowel must be stressed (1 or 2) in both words or unstressed (0) in both.** (Fix 2.) *billow / below* and *insight / incite* stop being identical. They fall through to the tail comparison. 1 and 2 count as the same here, because research/21 finding 6 says those marks are uneven in CMUdict.
- **Perfect:** unchanged. The tails are the same and the words aren't identical.
- **Near:** unchanged. Same tail vowel, but what follows it differs.
- **Slant:** what follows the tail vowel is the same, **and it isn't empty,** but the vowel differs. (Fix 1.) *tree / go* is now none.
- **None, several pronunciations, unknown:** unchanged.

**Amendment, 2026-12-03 (after a code review of the panel, before the frozen run; the bars and the expected list are unchanged, and the expected list wasn't opened):**
- **Identical, as built and as scored:** phone-for-phone the same, with the main stress (1) on the same vowels. 2 and 0 aren't told apart. The wording above can't give its own examples. CMUdict has *insight* IH1 N S AY2 T and *incite* IH2 N S AY1 T, so every vowel is stressed (1 or 2) in both, and by that wording the pair would stay identical. The wording would also make *cereal* (IY0) / *serial* (IY2), a true homophone pair, not identical. The code follows the examples: *billow / below* and *insight / incite* aren't identical, and *cereal / serial* is.
- **Panel-only rules.** research/21's pair classes are unchanged, so the regression re-run isn't affected.
  - **Main stress first.** When a word's tail starts on a 2 with a 1 before it (*borrow* B AA1 R OW2, *willow*, *company*), the panel first compares from that last 1 (*borrow / sorrow*, *willow / pillow*). A match found only through the research/21 tail (*borrow / so*, *sea / company*) is marked **weak**. It is listed after every other entry in its group.
  - **AA/AO bridge.** AA and AO count as one vowel when both are followed by F, TH, S, SH, NG or G (*dog / frog*). These matches are marked as bridged.
  - **Reduced forms.** A CMUdict variant that only drops final consonants from an earlier one, like *don't(2)* D OW1 N, isn't matched.
  - **Near tiers.** Near entries are sorted into tiers by coda distance: 1 up to 0.5, 2 up to 0.75, 3 up to 1.25, 4 up to 2, 5 beyond. A non-empty coda that is kept whole, with consonants added, costs 0.5 per added consonant (*star / part*).

**The other six fixes:**
- **Fix 3, ranking:** groups are ranked by a common-word table, not by syllable distance and A–Z. Names are kept out.
- **Fix 4, filter:** abbreviations, leading-apostrophe clitics, possessives and unstressed function words are filtered out.
- **Fix 5, near groups:** near is sorted by how close what follows the vowel is, or shown collapsed.
- **Fix 6, display:** the panel shows the tail it used, so a surprise can be explained.
- **Fix 7, beat view:** words with no vowel (*hmm*, *shh*) are marked, not shown as 0 syllables.
- **Fix 8, estimator:** the *y* + vowel rules get fixed so they can run, and the hyphenation data gets pinned or dropped.

Fixes 7 and 8 touch syllable counts. The regression bar covers them.

**Self-tests the code must have** (from research/21: "Phase D fixes them, with self-tests"): *tree / go* is none; *billow / below* and *insight / incite* aren't identical; a true homophone pair is still identical; one check for each filter in fix 4.

## Re-checking research/21 under the new definitions
- research/21's 60 pairs (`probes/pronounce/rhyme-pairs.tsv`) are run again on the frozen panel code. They're scored against the same hand classes.
- **Expected effect, worked out from the hand labels before any code: no class changes.**
  - The new slant is narrower than the old one. A pair can only move from slant to none, and only when nothing follows its vowels. All 10 slant pairs have something after the vowel (*d, k, mən, d, f, vɚ, tʃ, m, v, nt*). So they stay slant.
  - The new identical is narrower too. A pair can only move out of identical. The set has no homophone pairs (research/21 verification), so nothing was identical.
  - Perfect, near and none pairs can't change. Their definitions didn't change, and the two narrower classes can't pull a pair in.
- If a class does change, it's a miss **unless the new definitions require it**. Each change is explained in the results.
- The 200 syllable words and 50 fallback words are run again too, scored as in research/21.
- **Fallback caveat:** fix 8 came from *cryoprotectant*, a research/21 **test** word. So the fallback re-run is "tuned on the probe set", in research/21's sense. It's a regression check, not new evidence. *cryoprotectant* is reported on its own line.

## The test set (blind)
- [expected.tsv](probes/rhyme-panel/expected.tsv): 40 common query words. Log: [expected-log.md](probes/rhyme-panel/expected-log.md).
- Chosen and labelled 2026-12-03 by Claude, from its own knowledge of everyday English. The labeller didn't read the app source, run any Marginalia binary, or open CMUdict or any frequency table.
- 19 one-syllable words, 15 two-syllable, 6 three-syllable. Nouns, verbs and adjectives.
- 6 hard cases have no common perfect rhyme: *month, silver, orange, purple, window, shadow*.
- Per query: up to 3 common perfect rhymes (96 in all), 2 common near or slant rhymes (80 in all: 56 near, 24 slant, each with a hand class in the log), and 2 junk items (80 in all).
- **These 40 words are a test set.** The panel may not be tuned on them. Any other word is fair for development.

## The bars (set 2026-12-03, before any panel code)
| Test | Set | Bar |
|---|---|---|
| **Common perfect** | 96 `common_perfect` words (34 queries) | **≥90%: at least 87 of 96** appear in the panel's top 15 **perfect** list for their query |
| **Common near and slant** | 80 `common_near_or_slant` words (40 queries) | **≥80%: at least 64 of 80** appear in the top 15 of their matching group |
| **Junk, listed** | 80 `must_not_show` items | **0** appear in the top 20 of **any** group (identical, perfect, near, slant) for their query |
| **Junk, judged** | the top 15 perfect lists of all 40 queries | an independent judge finds **at most 2** names, abbreviations or non-words **in total** |
| **Regression** | research/21's 60 pairs, 200 syllable words and 50 fallback words | research/21's bars still met: **≥59/60** exact class, **≥199/200**, **≥48/50** within ±1. A class may change only where the new definitions require it, and each change is explained |
| **Speed** | the 40 queries | **every** query returns in **under 50 ms** once the index and the common-word table are loaded |

### How each bar is scored
- **Top 15 / top 20:** the first 15 (or 20) entries in the order the panel shows them, with default settings. If near is shown collapsed, its top 15 is the first 15 it shows when opened.
- **Matching:** the exact word, case ignored. An inflection doesn't stand in for the word (*trees* doesn't count for *tree*).
- **Perfect:** only the perfect list counts. An expected word that shows up as identical or near is a miss.
- **Matching group:** the hand class (near or slant) in expected-log.md. A word that turns up in the other group is a miss in the frozen result. The results say which side was wrong: the panel, or the hand class. If the hand class was wrong, a corrected count is given beside the frozen one, marked as such. The number in the top 15 of either near or slant is also reported, with no bar.
- **Junk, listed:** the list in expected.tsv is fixed now. It doesn't change after the run.
- **Junk, judged:** the judge is someone who didn't build the panel and doesn't see its code: a separate Claude agent, or Michael. The judge sees only the 40 query words and their top 15 perfect lists. Each word is marked OK, name, abbreviation or non-word:
  - **Name:** a word whose ordinary use is only as the name of a person, place, company or brand (*maguire*, *rome*). A word that is also an ordinary lower-case word is OK (*rose*, *mark*, *bill*, *hope*, *china*). Months, days of the week, languages and nationalities are OK.
  - **Abbreviation:** initials, short forms and single letters (*nbc*, *fbi*, *dr*, *c*).
  - **Non-word:** possessives (*light's*), leading-apostrophe clitics (*'bout*, *'em*), non-standard spellings (*luv*), and strings not in a standard English dictionary. Standard contractions (*don't*, *I'm*) and dictionary words that are only archaic (*thee*, *yore*, *morrow*) are words.
  - **Unsure counts as junk.** Unsure words are listed apart, so it's clear how many there were.
  - The judge's marks and reasons are saved with the results.
- **Regression:** the same lists and the same awk scoring as research/21. Syllables are scored on CMUdict's first pronunciation, with the alternates declared in research/21.
- **Speed:** timed through the command-line tool, not the app. The clock starts when the query word is passed in and stops when all groups are ranked. All 40 queries, after the index and table are loaded. The bar is on the slowest query. The median and the load time are reported, with no bar.

**How this check runs:** everything runs on the command-line tool, as research/21 did. The check needs no app build, no `bundle.sh`, and no running Marginalia app.

## Rules for the run
- The expected list and these bars are committed before any panel code (this commit).
- The panel code and data are **frozen at a commit before scoring**. That hash is recorded here. The common-word table is recorded by SHA-256 and by where it came from.
- The frozen run is **the** result. If a miss shows a bug and it gets fixed, the re-run is reported separately and marked "tuned on the probe set", as research/12 did and research/21's rules ask.
- Scoring uses awk, join and shell. No Python.
- Michael can change any of this.

## Known limits (stated now)
- The expected list has **one labeller**, Claude. research/21's lists had two. "Common" and "obvious" are Claude's judgement of everyday English. They aren't measured.
- Some expectations may clash with CMUdict's marks. Examples: *again* (perfect only with the *ə-ˈgān* form), and *-ow* endings that may carry a secondary-stress mark (*tomorrow, window, shadow*). They stay in. The panel is judged by what writers expect. Any miss they cause is explained, not excused.
- *december* and *september* are capitalised words. A name filter that drops capitalised words would lose them.
- 40 queries is a small set. A pass still leaves real room for error on words outside it.

---

## Results

(Filled in after the check.)
