# Rhyme panel check 2 (P3, second try): near and slant ranking, junk, regression, speed — 2026-12-03

**Question:** after the fixes research/24 asked for, does the rhyme panel put the near and slant rhymes a writer expects near the top, keep junk and non-rhymes out of the top, and still pass research/21 and research/24's perfect bar?

**Your go-ahead (2026-12-03):** "Fix first, then build" (DECISIONS.md). No rhyme panel window until near and slant rhymes pass this check, on 40 new query words, labelled by two blind labellers and reconciled, with the bars set first. Rules for the app: rules, CMUdict, word lists and Apple's `NLTagger` only. No AI models.

**Status:** the bars and the 40 query words are written and committed **before** any panel code change. The expected list comes next. Its SHA-256 goes into "Gold fingerprint" before the code is frozen. Results go below the line.

## Why this check
- research/24 failed 2 of its 6 bars:
  - common near and slant: 47 of 80 in the top 15 of their group. The bar was 64.
  - listed junk: 1 (*holden*, a labelling error). The bar was 0.
- The other four passed: common perfect 89/96, judged junk 2 (at the limit), the research/21 regression, and speed.
- Michael chose "Fix first, then build" (DECISIONS 2026-12-03).
- research/24's "What the next attempt has to fix" lists 8 things: near ranking, slant ranking, compounds, pooled pronunciations, junk thresholds, old-book frequencies, the expected list, and one cosmetic sort. This check judges those fixes.
- research/24 counted whether the expected words were in the top 15. It didn't count what sat above them. Its slant list for *fire* began *for, or, are, their, there*. Long words such as *television* filled near with words that share only the stressed vowel. So this check adds one bar: the top of each near and slant list has to be mostly rhymes.

## What is spent
- **research/24's 40 query words and its whole expected list** are development words now. So are the **20 queries its verifier ran**. The panel may be tuned on them.
- research/21's 60 pairs, 200 syllable words and 50 fallback words stay regression sets, as before.
- None of these is in the new set. The overlap check below shows it.
- research/24's 40 words come back once, in the regression bar, for the perfect list. That's a regression check on seen words. It isn't new evidence.

## The test set
- [queries.tsv](probes/rhyme-panel2/queries.tsv): 40 query words, ids w01–w40. They aren't listed in this note.
- Picked 2026-12-03 by Claude, from its own knowledge of everyday English: common words a poet looks up. The picker didn't read the app source, run any Marginalia binary, or open any frequency table or panel output.
- **The mix** (syllables counted on CMUdict's first pronunciation):
  - 17 one-syllable, 15 two-syllable and 8 three-syllable words;
  - nouns, verbs and adjectives;
  - 8 end in a vowel sound;
  - 12 test compounds. For 8, many common rhymes are compounds with a stressed second part (the *-light* and *-day* type). 4 are themselves stressed first and last, like *holiday*;
  - 8 have more than one CMUdict pronunciation, with different rhyme tails;
  - 4 are hard cases, with few or no common perfect rhymes.
- **Overlap check** ([overlap-log.md](probes/rhyme-panel2/overlap-log.md)):
  - A candidate was spent if it appeared as a whole word, case ignored, in research/24's `expected.tsv` or `expected-log.md`, research/21's `rhyme-pairs.tsv`, the first column of research/24's verifier output, research/24's note, or `app/Sources` (a count-only grep).
  - 70 candidates were checked, in a fixed order. 30 were spent, 23 of them because they're in the app source.
  - The 10 planned reserves weren't enough. So a second fixed list of 20 was written, before it was checked.
  - Every one of the 40 has 0 hits in every source.
- **These 40 words are a test set.** Until the freeze, whoever changes the panel:
  - doesn't run the panel on any of them;
  - doesn't put them in code, self-tests, comments or hand-made word lists, as a query, an example or a rhyme;
  - doesn't open the expected list or the labellers' files.
- research/24's verifier found test words in its self-tests and comments. So at the freeze, the overlap grep is run again on `app/Sources` for all 40 words. It was 0 for all 40 when they were picked. Any hit is reported and explained.

## Definitions
- research/21's definitions, with research/24's two changes and its amendment:
  - **identical** needs the main stress (1) on the same vowels;
  - **slant** needs something after the vowel, and it can't be empty.
- research/24's panel-only rules (main stress first, the AA/AO bridge, reduced forms, near tiers) are code, not definitions. The labels don't use them.
- If a fix changes a definition, the change is written here before the freeze. The labels aren't redone to suit it. Any miss it causes is explained.

## How the expected list is made
- **Two blind labellers, A and B,** each make a list on their own. Then a **reconciler** merges the two.
- **What each one gets:** `queries.tsv`, the definitions above, and this section.
- **Blind:** A, B and the reconciler:
  - don't read any Swift source under either app folder;
  - don't run any Marginalia binary;
  - don't open the common-word table, `data/wordfreq`, or any panel output (`run-panel.tsv`, `score/`, `regression/`, the verifier's output);
  - aren't the person who changes the panel.
  - A and B don't see each other's lists.
- **What they may look up:**
  - the CMUdict pronunciation of each word they list (grep `cmudict.dict` by word), to get classes right;
  - `/usr/share/dict/words`, to check whether a junk item is a lower-case dictionary word.
  - They don't search CMUdict for rhymes. The words come from their own knowledge of what a writer expects.
- **Each labeller writes, per query,** in research/24's format (`word`, `common_perfect`, `common_near_or_slant`, `must_not_show`; comma lists; `-` for none; lower case):
  - up to 5 common perfect rhymes, or `-` if there are none;
  - up to 4 common near or slant rhymes, each with its hand class (near or slant) in the labeller's log;
  - up to 3 junk items: names, abbreviations or non-words (the judge rules below) that rhyme or nearly rhyme with the query, and that a big pronouncing dictionary may well contain.
- **The reconciler** builds `expected.tsv` in the same format.
  - **Checks first:**
    - Every expected word must be in CMUdict. One that isn't is dropped, since the panel can't list it.
    - Every class is checked against CMUdict and the definitions, over all pronunciations.
    - A perfect item that isn't perfect is dropped.
    - A near or slant item that is really perfect, identical or none is dropped (research/24's *walk / rock* error). One that is really the other class gets its CMUdict class.
    - A junk item that is a lower-case word in `/usr/share/dict/words`, or a standard contraction, is dropped (research/24's *holden* error).
  - **Then picks,** per query: up to 3 common perfect, 2 common near or slant, and 2 junk items. Items both labellers listed come first. Then items one labeller listed, if the reconciler agrees they're common (or, for junk, clearly junk).
  - **Logs** every item: who listed it, the class each gave, the CMUdict class, and whether it was kept.
    - A near or slant item whose class changes when only the first pronunciation of each word is used is marked **variant-dependent**. It still counts.
  - **Reports agreement:** how many items A and B both listed, and how many class disagreements there were.
- **Where the files are kept until the freeze:** outside the repo, under `/Volumes/ExtSSD/Claude/marginalia-build/data/`, in a folder named in "Gold fingerprint".
  - The reconciled list's SHA-256 is committed in "Gold fingerprint" **before** the code freeze.
  - After the freeze, the files are copied to `research/probes/rhyme-panel2/` and committed. The hash is checked again.

## The bars (set 2026-12-03, before any panel code change)
| Test | Set | Bar |
|---|---|---|
| **Common perfect** | the reconciled `common_perfect` words | **≥90%** are in their query's top 15 **perfect** list |
| **Common near and slant** | the reconciled `common_near_or_slant` words | **≥80%** are in the top 15 of their hand-class group |
| **Junk, listed** | the reconciled `must_not_show` items | **0** appear in the top 20 of **any** group (identical, perfect, near, slant) for their query |
| **Junk, judged** | the top 15 perfect lists of all 40 queries | an independent judge finds **at most 2** names, abbreviations or non-words **in total** |
| **Near and slant quality (new)** | the top 10 near list and the top 10 slant list of every query | two independent judges mark the entries no writer would take as a near or slant rhyme for that word. An entry is bad only if **both** mark it. **At most 10%** of all judged entries are bad. The count marked by **either** judge is reported, with no bar |
| **Regression** | research/21's 60 pairs, 200 syllable words and 50 fallback words; research/24's 40 query words | research/21's bars still met: **≥59/60** exact class, **≥199/200**, **≥48/50** within ±1. A class may change only where the definitions require it, and each change is explained. research/24's own perfect bar still met on its (now development) 40 words: **≥87/96** in the top 15 perfect |
| **Speed** | the 40 queries | **every** query returns in **under 50 ms** once the index and the common-word table are loaded. The load time is reported |

The counts go in "Gold fingerprint" once the list is reconciled. With N items, the perfect bar is at least ⌈0.9 × N⌉ and the near and slant bar is at least ⌈0.8 × N⌉.

### How each bar is scored
- **Top 10 / top 15 / top 20:** the first 10, 15 or 20 entries in the order the panel shows them, with default settings. If a group is shown collapsed, its top entries are the first ones it shows when opened. Weak entries count where they sit.
- **Matching:** the exact word, case ignored. An inflection doesn't stand in for the word.
- **Perfect:** only the perfect list counts. An expected word that shows up as identical or near is a miss.
- **Matching group:** the reconciled hand class.
  - A word that turns up in the other group is a miss in the frozen result. The results say which side was wrong: the panel, or the hand class.
  - If the hand class was wrong, a corrected count is given beside the frozen one, marked as such.
  - The number in the top 15 of either near or slant is also reported, with no bar. So is the result for the variant-dependent items.
- **Junk, listed:** the reconciled list is fixed by its fingerprint. It doesn't change after the run.
- **Junk, judged** (research/24's rules, unchanged):
  - The judge didn't build the panel and doesn't see its code: a separate Claude agent, or Michael. The judge sees only the 40 query words and their top 15 perfect lists. Each word is marked OK, name, abbreviation or non-word.
  - **Name:** a word whose ordinary use is only as the name of a person, place, company or brand (*maguire*, *rome*). A word that is also an ordinary lower-case word is OK (*rose*, *mark*, *bill*, *hope*, *china*). Months, days of the week, languages and nationalities are OK.
  - **Abbreviation:** initials, short forms and single letters (*nbc*, *fbi*, *dr*, *c*).
  - **Non-word:** possessives (*light's*), leading-apostrophe clitics (*'bout*, *'em*), non-standard spellings (*luv*), and strings not in a standard English dictionary. Standard contractions (*don't*, *I'm*) and dictionary words that are only archaic (*thee*, *yore*, *morrow*) are words.
  - **Unsure counts as junk.** Unsure words are listed apart.
  - **Every mark is saved**, OK marks included. (research/24's file held only the junk marks.)
- **Near and slant quality (new):**
  - Two judges, J1 and J2. Neither built the panel or sees its code. Neither is labeller A, labeller B or the reconciler. Each is a separate Claude agent, or Michael. They work apart and don't see each other's marks.
  - Each judge sees only the query words and, for each query, its top 10 near list and top 10 slant list, named by group, in the panel's order. They don't see the perfect list, the expected list or the tails the panel shows.
  - For each entry the question is: would a writer looking for a near rhyme (or a slant rhyme) for this word take this one? Mark it OK or bad. Judge by sound, in General American, not by spelling.
  - Examples of bad entries: *for, or, are* as slant rhymes for *fire*; *very, any* as near rhymes for *television*.
  - A name or a non-word is judged on its sound alone. Junk is the junk bars' business.
  - Unsure counts as bad for that judge. Unsure marks are listed apart.
  - An entry is **bad** only if both judges mark it bad.
  - **Judged entries** are all the entries in the top 10 near and top 10 slant lists of the 40 queries. A list with fewer than 10 entries adds what it has. A group the panel doesn't show adds nothing. The number of judged entries is reported.
  - The bar: bad entries are **at most 10%** of judged entries.
  - Reported with no bar: the count marked bad by either judge, split by near and slant and by query, and how often the two judges agreed.
  - Both judges' marks, for every entry, are saved with the results.
- **Regression:**
  - research/21's sets: the same lists and the same awk scoring as research/21. Syllables are scored on CMUdict's first pronunciation, with the alternates declared in research/21.
  - research/24's 40 words: its `expected.tsv` `common_perfect` column (96 words), scored as research/24 scored it.
  - Reported with no bar: research/21's 60 pairs run through the panel in both directions, with where each lands (as research/24's verifier did), and research/24's near and slant count (of 80) on its 40 words.
- **Speed:** timed through the command-line tool, not the app. The clock starts when the query word is passed in and stops when all groups are ranked. All 40 queries, after the index and table are loaded. The bar is on the slowest query. The median is reported. The load time is reported for the **whole** load, index and table, from process start to ready. (research/24's timer missed part of it.)

**How this check runs:** everything runs on the command-line tool, as research/21 and research/24 did. The check needs no app build, no `bundle.sh`, and no running Marginalia app.

## Rules for the run
- The bars and the 40 query words are committed before any panel code change (this commit).
- The expected list is reconciled and fingerprinted before the freeze. Whoever changes the panel doesn't see it.
- The panel code and data are **frozen at a commit before scoring**. That hash is recorded here. The common-word table is recorded by SHA-256 and by where it came from.
- At the freeze, the overlap grep of `app/Sources` is run again for the 40 words. The result is recorded.
- The frozen run is **the** result. If a miss shows a bug and it gets fixed, the re-run is reported separately and marked "tuned on the probe set".
- Scoring uses awk, join and shell. No Python.
- Michael can change any of this.

## Known limits (stated now)
- The labellers, the reconciler and the judges are Claude agents, unless Michael does a part. They can share blind spots. Two labellers make the list stronger than research/24's one, but agreement doesn't prove a label right (research/21).
- "Common" and "what a writer would take" are judgement. They aren't measured.
- The new quality bar counts an entry as bad only when both judges agree. That makes it lenient on purpose. The either-judge count shows how lenient.
- The 40 query words are in the repo before the code changes. Keeping them out of development rests on the rules above, not on hiding them. The expected list is hidden until the freeze.
- One person picked the words, after reading research/24. The first 50 candidates weren't enough, so a second reserve list was written (see the overlap log).
- Old-book frequencies may still rank modern words low, unless a fix deals with it.
- The regression on research/24's 40 words is on seen words. It shows that nothing that worked broke. It isn't new evidence.
- 40 queries is a small set. A pass still leaves real room for error on words outside it.

## Gold fingerprint
Reconciled 2026-12-03, before the panel code freeze. The reconciler is a Claude agent: not labeller A or B, and not the one who changes the panel. Full log: [reconcile-log.md](probes/rhyme-panel2/reconcile-log.md).

| File | SHA-256 (`shasum -a 256`) |
|---|---|
| `research/probes/rhyme-panel2/expected.tsv` | `6fec0bad5e026f902f1c8d71121c4b3f65cfccb7f8730d9d7c94a76a0e253489` |
| `research/probes/rhyme-panel2/queries.tsv` | `159e1dbc663c26253166126d5d1c66b2432be50e866cd42407f716363c600b53` |
| `label-A.tsv` (input) | `b4cf5ba5ab80d88fa5f0443a4f5863d420f8bcc81215ffb21c6af2334d868a2f` |
| `label-B.tsv` (input) | `26d0825b0339861735148d276dd5b54473a7379458d7cfed5ae13e64c7ebe67d` |

**Counts and bars:**
| Column | Items | Bar |
|---|---|---|
| common_perfect | **83**, over 33 queries (7 are `-`: *pilgrim, angel, warmth, beautiful, entrance, spirit, minute*) | ≥90% → **at least 75 of 83** in the top 15 perfect |
| common_near_or_slant | **90** (56 near, 34 slant), over all 40 queries | ≥80% → **at least 72 of 90** in the top 15 of their hand-class group |
| must_not_show | **128** | **0** in the top 20 of any group |

- 3 near items are **variant-dependent**: *wound / moon*, *desert / heard*, *desert / earth*.
- 11 near or slant items were added from one labeller (4 from A, 7 from B), where agreement left a query with fewer than 2. *lady* and *mystery* have 1 perfect item each; neither labeller listed a second.

**Agreement between A and B** (same word for the same query; Jaccard = both ÷ union):
| Column | Both | A only | B only | Jaccard | Dice |
|---|---|---|---|---|---|
| common_perfect | 83 | 11 | 10 | 79.8% | 88.8% |
| common_near_or_slant | 79 | 40 | 41 | 49.4% | 66.1% |
| must_not_show | 31 | 49 | 49 | 24.0% | 38.8% |

- Class disagreements on shared near or slant items: **0 of 79**. CMUdict confirms every listed class (393 of 393 items in CMUdict, 0 mismatches).
- Both labellers marked the same 7 queries `-` for perfect.

**Where this differs from "How the expected list is made":**
- **Caps.** The workflow's reconcile rules keep every agreed item and the whole junk union, not "up to 3 perfect, 2 near or slant, 2 junk" per query. So 10 queries have 3 near or slant items, and 33 have 3 or 4 junk items.
- **Junk dropped:** only *thai* (for *butterfly*). It passes the lower-case check, but the judge rules call nationalities and languages OK, so keeping it would repeat the *holden* error.
- **Where the files are.** This section planned to keep the files outside the repo until the freeze. Instead the expected list, both label files, their logs and the reconcile log are committed in `research/probes/rhyme-panel2/` with this section. Keeping them out of development rests on the rule above: whoever changes the panel doesn't open the expected list or the labellers' files. At the freeze, `shasum -a 256` of `expected.tsv` must still give the hash above.

## Blindness breach (found 2026-12-03, before the freeze)
**What happened.**
- The reconciler wrote "Gold fingerprint" above with test words in it, and committed it at `8104927` (20:30).
- The panel changer is told to read this note. It ran `git show HEAD -- research/26-rhyme-panel-check-2.md` at 20:33, and `cat` of the note later. So it saw that section.

**What it saw.**
- **12 of the 40 query words:** *pilgrim, angel, warmth, beautiful, entrance, spirit, minute, wound, desert, lady, mystery, butterfly*.
- **3 expected near items:** *wound / moon*, *desert / heard*, *desert / earth*.
- That *thai* was dropped as junk for *butterfly*.
- That 7 queries have no common perfect rhyme, and that *lady* and *mystery* have one each.

**What it didn't see.** Its transcript was checked.
- It never opened `expected.tsv`, `queries.tsv`, the label files, their logs or the reconcile log.
- After the leak it ran no command that named any of those 12 words. It ran one CMUdict heteronym lookup that included *wound*, as it had before the leak.
- That lowers the risk but doesn't remove it: it had the words in front of it while tuning.

**What changes (set now, before the freeze and before any result exists).**
- Every bar except Regression and Speed is also scored on the **unseen 28**: the 40 queries minus the 12 above.
- The verdict is **PASS only if every bar is met on all 40 and on the unseen 28.** Both numbers are reported side by side.
  - Common perfect: at least ⌈0.9 × N⌉ of the unseen 28's `common_perfect` items.
  - Common near and slant: at least ⌈0.8 × N⌉ of the unseen 28's `common_near_or_slant` items.
  - Junk, listed: 0.
  - Junk, judged: at most 2. That holds for the 28 if it holds for all 40.
  - Near and slant quality: bad entries at most 10% of the unseen 28's judged entries.
- This only makes the check stricter. Michael can change it.

**For next time:** a fingerprint section gives hashes and counts only, never words. Whoever writes it is told the panel changer reads this note.

---

## Results

**Verdict: FAIL.** PASS needed every bar met on all 40 queries and on the unseen 28. Two bars are missed:
- **Junk, listed:** 1 item is shown, and the bar is 0. It's *sharif*, at rank 20 in *grief*'s perfect list. *grief* is one of the unseen 28, so this bar fails on both sets.
- **Common near and slant, unseen 28:** 50 of 64 are in the top 15 of their hand-class group. The bar is 52, so it's missed by 2. On all 40 it's 74 of 90 against a bar of 72, which is met.

The other bars are met on both sets: common perfect, judged junk, near and slant quality, the regression and speed.

**Frozen commit:** `7295cf0a892ec8dd3bf0690a31cbea466e27fc27` ("Phase D (rhyme): near/slant ranking, compounds, first-pronunciation preference, junk margins, rare words ranked last — frozen for research/26").
- HEAD was this commit when scored. `git diff 7295cf0… -- app/` is empty, and nothing under `app/` is untracked.
- **The fingerprint commit** `8104927` is an ancestor of the frozen commit.
- **The hashes still match.** `expected.tsv` and `queries.tsv` give the "Gold fingerprint" SHA-256 now, at `8104927` and at `7295cf0`.
- **The binaries are current.** `marginalia-pronounce` was built at 22:27:53. The newest source file, `RhymePanel.swift`, was saved at 22:27:26. No source file is newer than the binary.
- **Self-tests:** `marginalia-selftest` (built 22:33:52) ran 542 checks: ALL PASS.

**Data:**
- **CMUdict index:** source SHA-256 `81917843c7f44ce2b094ac63873c2c7a4cf802040792c455ba3ca406891c3d22`, which matches `cmudict.dict`.
- **Common-word table:** `/Volumes/ExtSSD/Claude/marginalia-build/data/wordfreq/wordfreq.tsv`, SHA-256 `5098f601490c9b1df44e70411e6adfc310ded6b9cb6fbb0a4036cb6163cda873`.
  - That's the hash in its README, and the same table research/24 used.
  - It was built by `tools/build-wordfreq.swift` from the local Gutenberg ZIM (1,965 books, 121,349,100 tokens) and `/usr/share/dict/words`.

**Overlap grep at the freeze** ([score/overlap-at-freeze.tsv](probes/rhyme-panel2/score/overlap-at-freeze.tsv)):
- 6 of the 40 query words are in `app/Sources`. All 6 were 0 at `332a634` and at `8104927`, so all 6 came in with the frozen commit.
- **4 are seen words** (one of the 12 leaked words):
  - **wound** (7 lines): the heteronym list and the past-tense map, plus a self-test that runs the panel on *wound* (`firstN("wound", 4)` contains *found, tuned*).
  - **minute** (5 lines): the heteronym list, a comment, and a self-test that runs the panel on *minute* (*minute / fine* not in the top 20 near).
  - **desert** (1 line): the heteronym list.
  - **angel** (1 line): a self-test pair, *angel / archangel*.
  - The test-set rule bans this. These 4 words are outside the unseen 28, so the unseen-28 scores don't use them.
- **2 are unseen words:**
  - **danger** (2 lines). A self-test runs the panel on *danger* and checks that *endanger* comes last in its perfect list. A doc comment names the same pair. This breaks the test-set rule for an unseen word.
  - **wake** (1 line). It's in the irregular-verb table (*wake woke woken*), as a verb form, not as a query or a rhyme example.
- **The verdict doesn't depend on them.** With *danger* and *wake* also taken out (26 queries, no bar):
  - common perfect: 67/68;
  - near and slant: 47/60, under the 48 that 80% would need;
  - quality: 20 bad of 498.

**Run:**
- **The panel run:** [run-panel.tsv](probes/rhyme-panel2/run-panel.tsv) is the default panel (`batch-panel`) for the 40 queries. Three re-runs of the frozen binary during scoring gave byte-identical output.
- **The judges' files:**
  - [junk-judged-all.tsv](probes/rhyme-panel2/junk-judged-all.tsv) holds the junk judge's marks for **every** top 15 perfect entry: 429 entries over 34 queries, OK marks included. [junk-judged.tsv](probes/rhyme-panel2/junk-judged.tsv) holds the non-OK marks only.
  - [judge-ns-A.tsv](probes/rhyme-panel2/judge-ns-A.tsv) and [judge-ns-B.tsv](probes/rhyme-panel2/judge-ns-B.tsv) hold both quality judges' marks for every entry, with reasons.
  - The script checks that each judge file covers exactly the lists it should, in the panel's order. All three do.
- **Scoring:** by [score-panel.sh](probes/rhyme-panel2/score-panel.sh), in shell and awk with no Python. Its outputs are in [score/](probes/rhyme-panel2/score/) and [regression/](probes/rhyme-panel2/regression/); the summary is [score/summary.txt](probes/rhyme-panel2/score/summary.txt). [score/misses.tsv](probes/rhyme-panel2/score/misses.tsv) shows where each miss sits in the full panel (`panel --all`).
- **No fixes were made,** so there is no tuned re-run.

| Test | Bar | All 40 | Unseen 28 | |
|---|---|---|---|---|
| Common perfect | ≥90% in the top 15 perfect | **82/83** (bar 75) | **73/74** (bar 67) | PASS |
| Common near and slant | ≥80% in the top 15 of the hand-class group | **74/90** (bar 72): near 44/56, slant 30/34 | **50/64** (bar 52): near 27/37, slant 23/27 | **FAIL** (unseen 28) |
| Junk, listed | 0 in the top 20 of any group | **1 of 128**: *sharif* | **1 of 90**: *sharif* | **FAIL** |
| Junk, judged | ≤2 in the top 15 perfect lists | **1** of 429 entries: *pollo* | **1** of 367 | PASS |
| Near and slant quality | bad (both judges) ≤10% of judged entries | **29 of 706 = 4.1%** | **21 of 533 = 3.9%** | PASS |
| Regression | research/21: ≥59/60, ≥199/200, ≥48/50; research/24 perfect ≥87/96 | **60/60, 200/200, 50/50; 95/96** | (not split) | PASS |
| Speed | every query <50 ms after load | slowest **20.8 ms** (*hurricane*), median 11.9 ms | (not split) | PASS |

**More numbers (no bars):**
- **Near or slant, top 15 of either group:** 74/90 on all 40 and 50/64 on the unseen 28, the same as the hand-class count. No expected near or slant word turned up in the other group, or in perfect.
- **The hand classes hold up.** research/21's classifier, over all pronunciations, agrees with the hand class for all 90 items ([score/near-slant-definitions.tsv](probes/rhyme-panel2/score/near-slant-definitions.tsv)). So there is no corrected count: every miss below is a ranking miss.
- **Variant-dependent items:** 2 of 3 hit. *wound / moon* is at near 8 and *desert / heard* at near 2. *desert / earth* is at near 34. All three are seen words.
- **Where the 16 near and slant misses sit:** 2 are in the default list just past 15 (*tune / true* at near 17, *mourn / storm* at near 20). 13 are past the default cap of 20, at ranks 21 to 78. One is hidden (*weary / fear*).
- **Against research/24:** common near and slant went from 47/80 (58.8%) to 74/90 (82.2%) on new words, and to 72/80 on research/24's own 40 words. The research/24 words are development words now, so that last figure is tuned, not evidence.

### Misses: common perfect (1)
| Query | Set | Expected | Where it is | Cause |
|---|---|---|---|---|
| lullaby | unseen | goodbye | perfect rank 81 | **Frequency data, and code.** *goodbye* has only 217 uses in the sample (weighted 79), so it's "uncommon". The old books mostly write *good-bye*, and the table counts *goodby* apart (13). The code also marks it with a stress-pattern penalty (*goodbye*'s AY1 against *lullaby*'s AY2), and it sorts behind 80 common one-syllable *-y* words (*I, by, my, why, high …*). |

### Misses: common near and slant (16; 14 in the unseen 28)
Every one is in its hand-class group in the full panel, except *weary / fear*, which is hidden. **Every one is a code (ranking) miss.** None comes from a wrong hand class or a missing CMUdict entry. Two lean on CMUdict variants (*minute*, *desert*).

**Near (12):**
| Query | Set | Expected | Near rank | Coda distance (tier) | What ranks ahead, and why (code) |
|---|---|---|---|---|---|
| tune | unseen | true | 17 | 1.15 (3) | A vowel-final expected word against a consonant-final query costs a full tier 3. Ahead: *room, school, use, rule, food, news, cool …* (tier 2) |
| mourn | unseen | storm | 20 | 0.60 (2) | Dropping the final consonant costs 0.50 (tier 1), less than changing it, so *more, four, door, war, before, floor …* rank ahead |
| crown | unseen | proud | 21 | 0.70 (2) | Adding a D costs 0.50 (tier 1): *found, round, ground, around, sound …*, then the tier 3 *house, out, about* |
| danger | unseen | angel | 26 | 1.35 (4) | ER0 against AH0 L counts as two phones. Ahead: *nature, major, later, remainder, strangers …* |
| storm | unseen | torn | 27 | 0.60 (2) | The same as *mourn*: *more, four, door, war, before …* (tier 1) |
| desert | seen | earth | 34 | 0.85 (3) | Variant-dependent, through *desert(2)* D IH0 Z ER1 T. The list mixes both pronunciations: *entered, heard, effort, word, present …* |
| tide | unseen | time | 39 | 1.05 (3) | M for D costs more than a full step. Tier 1 and 2 (*right, night, light, white, quite …, find, mind, child*) come first |
| surrender | unseen | forever | 42 | 0.95 (3) | V for N D. Ahead: *better, enter, letter, centre, remember …* |
| pray | unseen | grace | 56 | 1.35 (4) | A vowel-final query: every near entry adds a coda, so the order is by frequency. Ahead: *came, same, name, made, gave …* |
| minute | seen | finish | 63 | 1.10 (3) | The list pools *minute(2)* M AY0 N UW1 T: *use, food, pursued, used, produced, renewed* sit in the top 15 beside *printed, business, visit* |
| pray | unseen | praise | 78 | 1.25 (3) | The same as *pray / grace* |
| weary | unseen | fear | hidden: distant | 3.50 (5) | *fear* lacks *weary*'s unstressed final IY0. The code scores a dropped final syllable as 3.50 and hides it. Ahead: *history, series, city, really, pretty, nearer, hero …* |

**Slant (4):**
| Query | Set | Expected | Slant rank | What ranks ahead, and why (code) |
|---|---|---|---|---|
| noon | unseen | sun | 21 | The slant score mixes vowel closeness with frequency. *sun* is 2 vowel steps away (score 6.47). Common words 1 step away score higher: *own, seen, known, between, mean, alone, stone, green …* (8.00 to 7.2) |
| tune | unseen | sun | 21 | The same list as *noon* |
| crown | unseen | throne | 30 | *throne* is only 1 vowel step away, but it is "familiar" (5,947 uses). Very common words 2 steps away score higher: *own, known, alone, stone* (1 step), then *one, man, done, soon* (2 steps, 7.00 against 5.64) |
| paradise | unseen | kiss | 57 | *paradise* ends in a secondary-stressed AY2 S, so every slant entry carries the stress-2 compound mark. *kiss* is 3 vowel steps away, and the far vowel costs it most. Ahead: *place, face, case, voice* (1 step), *house, thus, across* (2 steps) |

### Junk, listed (1)
*sharif* for *grief* is at perfect rank 20, the last slot of the default list.
- **Cause: code.** *sharif* never occurs in the sample (0 uses). The panel still shows it as a "rare" word: the list had room, and Apple's English lexicon knows the word (`RhymePanelModel.rareOnly` and the rare-fill rule, new in this freeze). Ranks 15–20 are all rare fills: *fief, massif, debrief, aperitif, leitmotif, sharif*.
- Other 0-use words in the same list (*keef, keefe, keeffe*) are hidden as unattested, because Apple's lexicon doesn't know them.
- **The list wasn't wrong by its own rules.** *sharif* isn't in `/usr/share/dict/words`, so the reconciler's check kept it. Some dictionaries carry it as a title, so a writer could argue it's a word. The rules fix the list by its fingerprint, so the frozen count stays at 1. The fault is the code's: it shows a word with 0 uses whenever a list is short.

### Junk, judged (1)
The judge marked 1 of the 429 entries, and marked none as unsure:
- *pollo* (for *hollow*, perfect rank 4): "non-word: Spanish for 'chicken'; not in a standard English dictionary".
- **Cause: code.** It's the same rare-fill rule as *sharif*. *pollo* has 14 uses (weighted 4) and is tagged "rare: shown because the list has room". *hollow* has only 3 other perfect rhymes shown (*follow, swallow, wallow*). CMUdict carries *pollo*, and Apple's lexicon accepts it.
- The bar allows 2, so it's met with a margin of 1.

### Near and slant quality
- **Coverage:** 706 entries judged: 400 near and 306 slant, over the 40 queries. 15 queries have no slant list, or a short one.
- **Both judges' files** match the panel's top 10 lists exactly. Neither judge marked anything as unsure.

| Set | Judged | Bad (both judges) | Either judge | Judge A | Judge B | Agreement | Cohen's κ |
|---|---|---|---|---|---|---|---|
| All 40 | 706 | **29 (4.1%)** | 116 (16.4%) | 114 | 31 | 619/706 (87.7%) | 0.36 |
| All 40, near | 400 | 25 (6.2%) | 95 (23.8%) | 93 | 27 | 82.5% | 0.35 |
| All 40, slant | 306 | 4 (1.3%) | 21 (6.9%) | 21 | 4 | 94.4% | 0.30 |
| Unseen 28 | 533 | **21 (3.9%)** | 85 (15.9%) | 84 | 22 | 469/533 (88.0%) | 0.35 |
| Unseen 28, near | 280 | 18 (6.4%) | 68 (24.3%) | 67 | 19 | 82.1% | 0.35 |
| Unseen 28, slant | 253 | 3 (1.2%) | 17 (6.7%) | 17 | 3 | 94.5% | 0.29 |

**The 29 entries both judges marked bad** (query: group rank entry):
- *glory*: near 4 *course*, 6 *lord*, 7 *order*, 8 *form*, 10 *short*
- *hollow*: near 2 *body*, 6 *honour*, 8 *probably*, 9 *father*, 10 *knowledge*
- *bloom*: near 3 *use*, 10 *through*
- *lady* (seen): near 6 *later*, 9 *greater*
- *grief*: slant 7 *off*, 9 *if*
- *crown*: near 9 *out*, 10 *house*
- one each: *thunder* near 9 *money*; *paradise* slant 6 *thus*; *pilgrim* (seen) near 8 *single*; *angel* (seen) near 5 *ancient*; *dust* near 5 *somewhat*; *mystery* (seen) near 7 *really*; *weary* near 10 *spirit*; *desert* (seen) slant 2 *somewhat*; *entrance* (seen) near 2 *general*; *spirit* (seen) near 10 *children*; *danger* near 8 *changed*

**Patterns:**
- Most bad entries share only the stressed vowel with a quite different ending (*glory / course, order*; *hollow / body, father*).
- Another group are function words (*if, off, thus, through, out*).
- **Judge A is much stricter than judge B** (114 marks against 31), and κ is low (0.36). The both-judges count is lenient on purpose, as Known limits said.
- **The either-judge count is 16.4%.** It's highest for *noon* and *tune*, 12 of 20 each, all from judge A.
- Per query: [score/ns-quality-by-query.tsv](probes/rhyme-panel2/score/ns-quality-by-query.tsv). Every mark: [score/ns-quality.tsv](probes/rhyme-panel2/score/ns-quality.tsv).

### Regression
| Set | Bar | research/21 (2321ecc) | research/24 (039540f) | Now (7295cf0) | Lines changed vs research/21 / vs research/24 |
|---|---|---|---|---|---|
| Rhyme, 60 pairs | ≥59/60 exact class | 60/60 | 60/60 | **60/60**: perfect 20/20, near 10/10, slant 10/10, none 20/20 | 0 / 0 |
| Syllables, 200 words | ≥199/200 | 200/200 (188 on main counts) | 200/200 (188) | **200/200** (188 on main counts) | 0 / 0 |
| Fallback, 50 words | ≥48/50 within ±1 | 50/50; 48/50 exact | 50/50; 49/50 exact | **50/50; 49/50 exact** | 2 / 0 |
| research/24's 40 words (development) | ≥87/96 in the top 15 perfect | — | 89/96 | **95/96** | — |

- **No class changed,** so the definitions needed no amendment.
- **The 2 lines changed from research/21** are *cryoprotectant* going from 4 to 5, the hand count. That's research/24's fix 8, unchanged here. *yclept* still comes back 1 against a hand count of 2, which is within ±1.
- **research/24's one perfect miss** is *alone / phone*, at perfect rank 29. **Cause: frequency data:** it has 690 uses in the old-book sample, and older words outrank it.
- **No bars on these:**
  - research/24's near and slant: 72/80, up from 47/80. These are development words, so the number is tuned.
  - research/24's listed junk: 1 shown, *holden* (*golden*, perfect 2). That's research/24's known labelling error, and it's unchanged.
  - research/21's 60 pairs through the panel, both directions: 120/120 land in their hand class (for "none", in no group).
    - Of the 80 directions that aren't "none", 66 are in the default panel.
    - 14 sit past the default cap: *snow → rainbow* (perfect 44), *cold → coal* (near 31), *map ↔ mat* (near 93, 66), *fate → fade* (near 70), *river → driver* (slant 31), *go ↔ goat* (near 128, 53), *touch → couch* (slant 27), *bomb ↔ comb* (slant 88, 55), *hint ↔ pint* (slant 89, 55), *hidden → kitten* (near 34).
- Details: [regression/score.txt](probes/rhyme-panel2/regression/score.txt), [regression/r24-perfect.tsv](probes/rhyme-panel2/regression/r24-perfect.tsv), [regression/pairs-through-panel.tsv](probes/rhyme-panel2/regression/pairs-through-panel.tsv).

### Speed and load
| Measure | Result |
|---|---|
| Each query in its own process, query word in → all groups ranked | slowest **20.8 ms** (*hurricane*), median 11.9 ms. None at 50 ms or over |
| All 40 queries in one process (`batch-panel`, 3 runs) | slowest 15.9–16.3 ms (*minute*), median 9.8–10.1 ms |
| Load (no bar), each own process | index 4.6–5.0 ms; common-word table, with its per-word facts, 428–475 ms (median 438 ms) |
| Whole load, process start to ready (no bar) | 484–530 ms, median 493 ms. That's the whole process minus the panel time, so it also includes printing and exit |
| Whole batch process, 40 queries (no bar) | 909–927 ms |

- The table load grew from research/24's 354–366 ms, as measured then, to about 438 ms. Part of that is the per-word facts the new rules work out at load, and part is that the timer now starts earlier.
- Per query: [score/speed-per-query.tsv](probes/rhyme-panel2/score/speed-per-query.tsv), [score/speed-batch.txt](probes/rhyme-panel2/score/speed-batch.txt).

### Known limits
- **Test words in the frozen code.**
  - 4 seen words and 1 unseen word, *danger*, are used in self-tests or comments, against the test-set rule.
  - The unseen-28 scoring removes the seen ones. *danger* still counts in the unseen 28: its perfect items all hit, and its near item (*angel*) misses.
  - Taking *danger* and *wake* out too doesn't change the verdict.
- **The junk rule that failed is new.** The rare-fill rule ("rare words ranked last" in the freeze message) fixed research/24's hidden *bummer / commuter* problem. It also let in *sharif* and *pollo*. Both junk results come from it.
- **The near and slant pass on all 40 is thin.** 74 against a bar of 72. The unseen 28 miss by 2.
- **The quality judges disagree a lot** (κ ≈ 0.36). The bar counts only entries both mark, so the 4.1% is lenient. Judge A alone would mark 16%.
- **Judge independence rests on the workflow.** That the judges and labellers didn't build the panel, see its code, or see each other's marks rests on the workflow that ran them. This scorer didn't check it.
- **The labellers, reconciler and judges are all Claude agents.** They can share blind spots.
- **Old books.** The table is still from old public-domain books. *goodbye* (spelled *good-bye* then) and *phone* rank low because of it.
- **Small set and one machine.** 40 queries (28 unseen) is a small set. Speed was measured warm, on this Mac.
