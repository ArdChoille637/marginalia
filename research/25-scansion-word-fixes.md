# Scansion word fixes before the beat view (P2c): scope, baselines, regression bars — 2026-12-03

**Question:** do the word fixes that research/23's verifiers asked for break anything the scanner got right?

**Your go-ahead (2026-12-03):** "You pick the meter" (DECISIONS.md). The beat view shows beats only after the writer chooses a meter for the passage. The app never names a meter on its own. The word bugs the verifiers found are fixed first, and every spent and development line is re-run to show nothing that was right goes wrong. Rules for the app: rules, CMUdict and Apple's `NLTagger` only. No AI models.

**Status:** scope, baselines and bars written and committed **before** any change to `Scansion.swift`, to the scan commands of `marginalia-pronounce` or to the Scansion section of `marginalia-selftest`. The tree was clean at `c639b38`. Results go below the line.

## Why
- research/23 (second scansion probe) met 1 of its 5 bars. Beat agreement **with the meter given** passed by one line: 91/100 (bar 90). Naming the meter on its own failed all four of its bars, and a verifier found that a detected meter forces false beats onto free verse.
- Michael chose **"You pick the meter"** (DECISIONS.md, 2026-12-03). The writer picks iambic, trochaic, anapestic or dactylic with a foot count, or common metre. Free verse keeps the plain-stress display (decision 5, 2026-12-02). Family detection stays in the command-line tool for research and is not in the app.
- The same entry asks for the word bugs to be fixed first, with a re-run of every seen line. This note is that re-run's plan.

## What ships on what evidence
- **The beat view ships on research/23's result:** 91/100 lines with the meter given, at the frozen commit `16d130d`. That is the evidence. Nothing in this note replaces it.
- **This note adds no new evidence.** Every set below is **seen**. research/23's test lines were scored and their misses read. research/22's lines and the development lines were tuned on. The verifier wrote its lines to find exactly these bugs. So every check here is a **regression check**: it shows the fixes break nothing that was right.
- A line that goes from wrong to right here doesn't show the scanner is better on new verse. Gains are reported, never claimed.
- `HEAD` (`c639b38`, after the merge `388021f`) gives the same scans as `16d130d` in every scored column (scan, unknown words, deviations). *Corrected after verification:* not in every column. In set e, row m01's research-only `cost_window` is 0.104 at `16d130d` and 0.107 at `c639b38`, because the rhyme merge changed `Pronounce.swift`'s syllable estimate for *Dryad* (1 → 2). So the baselines are `c639b38`'s behaviour, and `Pronounce.swift` changes do reach the scanner (see Verification). `git diff 16d130d HEAD -- app/` touches only the rhyme work (`Pronounce.swift`, `RhymePanel.swift`, `WordFrequency.swift`, the rhyme commands and the rhyme self-tests); `Scansion.swift` and the Scansion self-tests are unchanged. The baseline run below reproduces research/23's run on all 120 lines.

## The fix list
From research/23's "Corrections after verification" and "What the verifiers found outside the test set". Row ids are from the sets below.

**Where the code goes:** `Scansion.swift`, the scan commands of `marginalia-pronounce` and the Scansion section of `marginalia-selftest`. `Pronounce.swift`, `RhymePanel.swift` and `WordFrequency.swift` belong to the rhyme work and aren't touched. A fix that seems to need `Pronounce.swift` is done inside `Scansion.swift`.

**No convention changes.** Each fix brings the code in line with conventions v2 as written (research/23). No gold scan, development label or verifier label is changed.

1. **Auxiliaries taken for content words.** *have*, *doth* and *did* before a verb are auxiliaries, so function words (rule 3). Today the code calls one an auxiliary only when the tagger tags the next word as a verb (skipping *not*, *never*, subject pronouns and a few others). So it fails whenever the tagger misreads that word: archaic and irregular forms (*trod*, *fallen*, *spake*), plain verbs after an archaic auxiliary, and a participle with another word in between. The auxiliary then counts as a content word and can take a beat:
   - *Generations HAVE trod, HAVE trod, HAVE trod* (h04, `iambic:5`).
   - *HAVE fáir fállen* (h03, free verse): *fáir* sits between. The verifier didn't name this line; its cause is the same.
   - In research/23's test lines, q010 *have toil'd*, q015 *doth know*, q021 *did ride* and q087 *doth safely trust* scored right only because the auxiliary was demoted as a content word. The run says "demoted: have" and so on.
   - **Fix:** detection must not depend only on the tagger reading the next word as a verb. A list of archaic and irregular verb forms (*trod*, *trodden*, *fallen*, *spake*, *wrought* …) counts as a verb, *-'d* and *-ed* forms count, and an adverb or adjective between the auxiliary and its verb is skipped. A main-verb *have* or *do* (*have a care*) stays a content word.
2. **Hard-coded *one* and *where*.** The code's word lists make *one* a content word everywhere and *where* a function word everywhere.
   - Generic *one* is a pronoun, so a function word: *One could see he was wise* (q053, a research/23 beat miss).
   - Interrogative *where* is an adverb, so a content word (v2-b): *Where are the songs of Spring? Ay, where are they?* (n01).
   - **Fix:** generic-pronoun *one* is a function word; numeral and noun *one* stay content (*one by one*, q038; *One more Unfortunate*, q089). Interrogative *where* is a content word; relative and conjunctive *where* stays a function word (*where the mountains*, c087; *Where ignorant armies clash*, n03).
3. **Particles and adverbs left to the tagger.** The tagger decides *by*, *down*, *up* and *over*, and it reads adverb particles as prepositions:
   - *The dark threw its patches DOWN upon me* (q106) comes out with *down* `x`.
   - *Then UP an' spake* (b05) comes out with *up* `x`, and then *Then* takes the beat.
   - *By and by they shall marry* (q086): both *by* are read as prepositions.
   - Apple may also change `NLTagger` between macOS versions, so these results hold on this Mac and OS build only.
   - **Fix:** rules decide these before the tagger. A particle right before another preposition (*down upon*), or opening a clause before its verb (*up an' spake*), is an adverb, so a content word. *By and by* is one adverb: both *by* are content words.
4. **Spaced contractions.** Dickinson's 1890s texts print *'T is*, *They 'd*, *there 's*. *'T* and *'d* come out unknown. *'s* becomes a syllable of its own and can even take a beat (d07, d04).
   - **Fix:** a clitic printed as its own word (*'T*, *'s*, *'d*, *'ll*, *'re*, *'ve*, *'m*) is joined to its neighbour before lookup: *'T is* = *'tis*, *there 's* = *there's*. The pair is marked built.
   - **Output:** rule 8 needs one group per printed word. The joined syllable's mark goes on the word that has the vowel (*is*, *there*, *They*). The bare clitic gets **`-`**, meaning "no syllable of its own". This is the only new mark.
   - The verifier wrote `?` for the bare clitic (d04 `/ x ? x / x / x /`, d07 `? ? / x/xx`), which no scan can match. So d04 and d07 are checked against their gold with `?` read as `-` and, in d07, *is* read as `x`: the verifier promotes *the*, and rule 3 promotes only between two `x`. That reading is mine, made after seeing the baseline run. It changes no stress the verifier marked.
5. **Builder gaps** (decision 2026-12-03, "Show, marked as built").
   - British *-re* isn't folded to *-er*. *sombre* is unknown (q081), though CMUdict has *somber*. *centre* is the same.
   - Closed compounds aren't split. *whitebeam* (h06) and *straightway* (d06) are unknown, though *white*, *beam*, *straight* and *way* are all in CMUdict.
   - **Fix:** a word that isn't in CMUdict as spelled is read as its *-er* form, or as two CMUdict words with the hyphenated-compound stress rule. Both are **marked built**, with the parts named (*sombre = somber*, *whitebeam = white + beam*).
   - A split must not invent a reading for a name. *Mannahatta* must not become *manna + hatta*. Every word that is built after the fixes and wasn't before is listed in Results and checked by ear. A wrong build is a bug even where no score changes.
6. **A merged syllable demoted against rule 2.** Rule 2 says a polysyllable's primary-stressed syllable is always `/`. When the meter merges *-ing* (*Crying* as one syllable), the code treats the merged word like a content monosyllable and can demote it.
   - h01 scanned as `iambic:5` (the meter the detector names for it, which the verifier ran) gives *Crying* `x`, with "demoted: Crying".
   - With its own meter (free verse) h01 doesn't show this. Its miss there is demonstrative *that*, which isn't on this list.
   - **Fix:** a merged *-ing*, or any polysyllable shortened by elision, keeps its primary stress as `/`. It is never demoted.
7. **Ties between alignments.** In q086 two hexameter alignments cost the same, and the code picks the unnatural one: a dactyl, then a trochee, with *they* promoted and the second *by* left `x`.
   - **Fix:** a written tie-break that prefers the natural reading. The order (for example: fewer promoted function words first, then fewer content words off the beat) is written in the code's comments and in Results. q086 may also change through fix 3.
8. **Common metre.** Given "common metre", the code allows 4 or 3 feet on every line and takes the cheaper. A line that opens with an anapest then gets a phantom fourth beat. *And a wealthy wife was she* (b04) comes out `/ x /x / x /`, with *And* on a beat. With `iambic:3` it's right: `x x /x / x /`.
   - **Fix:** when the writer gives common metre for a passage, odd lines of each stanza are iambic 4 and even lines iambic 3, counting from 1 in each stanza. A blank line starts a new stanza.
   - A single line given as "common metre" with no stanza around it (`batch-scan`, `scan`) keeps today's 4-or-3.
9. **The beat-view call (the API the app uses).** One call scans a passage, given as an array of lines, with the writer's choice:
   - a meter: a family (iambic, trochaic, anapestic, dactylic) and a foot count;
   - common metre (fix 8);
   - plain stress, for free verse (rule 11).

   It returns, for each line:
   - the words: text, place in the line, the reading used;
   - the syllables and their marks: `/`, `x`, `?` for a syllable of an unknown word, `-` on a bare clitic (fix 4); and beat or off-beat where a meter was chosen;
   - built words with their parts, and unknown words;
   - the deviations **in plain words**, each tied to its syllables. Plain words means no term the writer has to look up: "*us* takes a beat between two light syllables", not "promoted: us".

   A blank line returns an empty result and marks a stanza break.
   - **The call never runs meter detection.** The app calls nothing else in `Scansion.swift` for the beat view. Detection stays in `marginalia-pronounce` (`detect`, `batch-scan`) for research.
   - `marginalia-pronounce` gets a `passage` command that runs the call on a text file and prints each line's scan and the time the call took (for bar g).
   - `batch-scan` keeps its columns and its deviation labels, so the scorers below still read them. Its only change is fix 4's `-`.

## Sets and baselines
Five sets (a–e), plus two small additions (e2 and the named checks), run on 2026-12-03 at 19:37 with the release build of `HEAD` `c639b38`:

`cd app && DEVELOPER_DIR=/Library/Developer/CommandLineTools swift build -c release --scratch-path /Volumes/ExtSSD/Claude/marginalia-build/c2-build --disable-automatic-resolution --product marginalia-pronounce` (then the same with `--product marginalia-selftest`). The app target was not built.

**Scorer:** [probes/scansion-fixes/score-regression.sh](probes/scansion-fixes/score-regression.sh) (shell and awk; no Python). It runs `marginalia-pronounce batch-scan` on a set and marks each row **right** or **wrong** on beat. The matching is research/23's ([score-scan.sh](probes/scansion2/score-scan.sh)): right means no unknown word, and the scan equals the gold scan or its declared alternate, group for group. Anything else is wrong, a syllable-count difference included. Each set's meter is read from its own `meter_given` column by `batch-scan`, as when it was scored. Per-row files: `id right got gold alternate`, in [probes/scansion-fixes/baseline/](probes/scansion-fixes/baseline/), with the raw `batch-scan` output beside each as `<set>-run.tsv`.

`sh score-regression.sh all <dir>` runs everything. `sh score-regression.sh compare baseline <dir>` lists, per set, the count, the rows that went right→wrong and those that went wrong→right, and the named checks that fail.

| Set | File | Rows | Meter | Gold | **Right at baseline** |
|---|---|---|---|---|---|
| **a** | research/23 metrical, [scansion2/scans.tsv](probes/scansion2/scans.tsv) q001–q100 | 100 | given | v2 gold or alternate | **91** |
| **b** | research/23 free verse, same file, q101–q120 | 20 | `free`: plain beats | v2 gold or alternate | **18** |
| **c** | research/22's 100 lines, [scansion/scans.tsv](probes/scansion/scans.tsv) | 100 | given | **v1** gold or alternate | **84** |
| **d** | [scansion-dev/dev-v2.tsv](probes/scansion-dev/dev-v2.tsv) (v2 dev labels: 257 dev lines and research/22's 100 relabelled) | 357 | given | v2 label or alternate | **336** |
| **e** | [scansion-dev/verifier-hard-r23.tsv](probes/scansion-dev/verifier-hard-r23.tsv) | 54 | given (15 `free`) | `myscan` | **34** |
| e2 | [scansion-dev/verifier-hard-r23-extra.tsv](probes/scansion-dev/verifier-hard-r23-extra.tsv), the verifier's 4 extra rows | 4 | given | `myscan` | 1 |
| named | [scansion-fixes/named-checks.tsv](probes/scansion-fixes/named-checks.tsv), 14 checks tied to fixes (below) | 14 | given | a pattern per row | 1 |

Notes:
- **a and b reproduce research/23.** The `batch-scan` output on the 120 lines is identical to research/23's [run-scan.tsv](probes/scansion2/run-scan.tsv) in every column but `ms`. Each row's right/wrong is identical to `beat_ok` in its [score-scan.tsv](probes/scansion2/score-scan.tsv).
- **c is scored against research/22's v1 gold.** Some of its 16 misses are convention changes since v1 (the *into* split, v2-a inversions, v2-b word classes), not bugs. That's fine: the bar is only that nothing right goes wrong. Set d holds the same 100 lines under v2 labels (`source` = `r22`).
- **e2 is an addition.** The verifier's 4 extra rows hold n01, the *where* line the verifier names, so they get the same bars as e.
- **Repeatable:** a second full run gave identical output on every set apart from `ms`.
- **Self-test:** `marginalia-selftest` ALL PASS, 477 checks, 141 of them under Scansion.

**Wrong at baseline:**
- a (9): q022, q051, q052, q053, q081, q082, q086, q088, q090. Six have an unknown word (q022, q051, q052, q081, q088, q090). Same as research/23.
- b (2): q106, q109 (q109 has an unknown word).
- c (16): c007, c008, c018, c035, c037, c043, c044, c047, c056, c060, c070, c072, c075, c078, c079, c085. Five have an unknown word.
- d (21): s029-03, r14-01, r15-03, r15-05, r16-03, wb-03, wb-08, ti-02, bw-12, ev-05, ev-06, ev-09, ev-12, ev-16, cl-07, c008, c035, c047, c075, c078, c079. Twelve have an unknown word.
- e (20): m04, m05, m06, m10, f05, d01, d03, d04, d06, d07, b01, b02, b05, b07, h01, h03, h04, h05, h06, h08. Eleven have an unknown word (d07's is *'T*).
- e2 (3): n01, n02, n03.

**Fix-list rows wrong at baseline, by set:** a: q053 (fix 2), q081 (5), q086 (3, 7). b: q106 (3). e: d04, d07 (4), d06, h06 (5), h03, h04 (1), b05 (3, plus an unknown word). e2: n01 (2). Gains on a and b are reported, never counted as evidence: they are research/23's test lines, and fixing their named misses is tuning on the test set.

**Baseline file hashes (SHA-256).** The per-row files are repeatable; the `-run.tsv` files aren't, because of `ms`.

| File | SHA-256 |
|---|---|
| `baseline/a.tsv` | `35e918ac6174ba122c30f6137b4eb56451d27a33c7a2706e7e27790c320fb317` |
| `baseline/b.tsv` | `b08a574d48e7fe308fc1a0423e05f59f2bed3ec443842c8234ece0672fead2da` |
| `baseline/c.tsv` | `9978d3d2b25ad351c1903bcf64ca020f713517f9c92daec3c9962ce2427c18c7` |
| `baseline/d.tsv` | `99cc417902d44216c9ae48e3695a9ac45e35814b0d21861898fb41af98664986` |
| `baseline/e.tsv` | `e98647cc7227b266b0bfa686dc3bed5aa4d9fdb4c0ee992554631471e27b4c3d` |
| `baseline/e2.tsv` | `01c91a66bd28fd5354e5b4960e5f85959c5fa6bc0398eb66cd3e20c9bf4e6715` |
| `baseline/named.tsv` | `6238348ce2ad0ed7416a135d895141641e42158f2f27d235fd2775c6d0eeeadf` |
| `named-checks.tsv` | `940f09d8bf7db64d9e91fbf207b4f0e9de759b4365fa0cd1d4e95b1215407371` |

### The verifier's rows, matched to the fix list
research/23's verifier names words, not row ids. I matched each word to its row in `verifier-hard-r23.tsv` and `-extra.tsv`.

| Verifier's finding | Fix | Row | Baseline | Checked by |
|---|---|---|---|---|
| Auxiliaries (*Generations have trod*) | 1 | h04 | wrong | the row, exact (e), and named h04 |
| (not named; same cause: *Have fáir fállen*) | 1 | h03 | wrong | the row, exact (e), and named h03 |
| Interrogative *where* (*Ay, where are they?*) | 2 | n01 | wrong | the row, exact (e2), and named n01 |
| Particles (*Then up an' spake*) | 3 | b05 | wrong | named b05x: *eldern* is also unknown and isn't on the list, so the check swaps in *elder* (the gold's `/x`) |
| Spaced contractions (*there 's*, *'T is*) | 4 | d04, d07 | wrong | named d04x, d07x: the gold with `?` read as `-` (fix 4) |
| Spaced contraction *They 'd* | 4 | — | — | not among the 58 rows; I can't tell which line it was. Self-test only |
| Closed compounds (*whitebeam*, *straightway*) | 5 | h06, d06 | wrong | the rows, exact (e), and named h06, d06 |
| Merged *-ing* demoted (*Whát Crying*) | 6 | h01 | wrong, on *that* | named h01x: h01 as `iambic:5`, *Crying* must start with `/`. h01 itself isn't required right (its miss is off the list) |
| Phantom fourth beat (*And a wealthy wife was she*) | 8 | b04 | right as `iambic:3` | the passage check: b03 + b04 as one stanza, common metre |

**Off the fix list, so no bar beyond "nothing right goes wrong":** m05 (a silent *-ed* reading demotes *age*), d01 (*rose* off the beat), and the unknown words other than *whitebeam* and *straightway* (m04 *Darkling*, m06 *Provençal*, m10 *Ilium*, f05 *Chandlerville*, b01 *Dunfermline* and *toun*, b02 *blude-red*, b05 *eldern*, h05 *bleared*). Also the detector findings (free verse named a meter, *To be, or not to be* called dactylic 4): the app never detects.

**Can't tell:** the verifier reports 56 lines (35 match, 3 debatable, 18 miss). The files hold 58 rows; 35 are right at baseline and 23 wrong. The verifier's categories don't map one-to-one onto rows: b05 has both an unknown word and a particle, and "auxiliaries, as above" may mean h04 or h03. The 3 "debatable" lines aren't named. Six rows wrong at baseline are named nowhere in the verifier's notes: d03, b07, h08, n02, n03 and h03. h03 has a fix-list cause (fix 1) and is in the bars. The other five may be the debatable ones; they aren't on the fix list.

### The named checks
[named-checks.tsv](probes/scansion-fixes/named-checks.tsv): each row gives a line, its meter, a pattern the whole scan must match (an awk regex), and, for four rows, a deviation that must **not** appear. Lines are copied byte for byte from their sets; only b05x is edited (*eldern* → *elder*). 1 of 14 passes at baseline (n03w).

| Check | Line (meter) | Must give | Fix |
|---|---|---|---|
| h04 | *Generations have trod, …* (`iambic:5`) | its gold `/x/x x / x / x /` | 1 |
| h03 | *Have fáir fállen, …* (free) | its gold `x / /x x / / x /x / /` | 1 |
| q010a, q015a, q021a, q087a | research/23's q010, q015, q021, q087 (their meters) | their gold (right today), **and no "demoted: have / doth / did / doth"** | 1 |
| n01 | *Where are the songs of Spring? …* (`iambic:5`) | its gold `/ x x / x / / / x /` | 2 |
| n03w | *Where ignorant armies clash by night.* (`iambic:4`) | first word `x` (relative *where* stays a function word) | 2, guard |
| b05x | *Then up an' spake an elder knight,* (`iambic:4`) | b05's gold `x / x / x /x /` | 3 |
| d04x | *Then there 's a pair of us — don't tell!* (`iambic:4`) | `/ x - x / x / x /` | 4 |
| d07x | *'T is the majority* (`iambic:3`) | `- x / x/xx` | 4 |
| h06, d06 | *whitebeam*, *straightway* lines | their gold | 5 |
| h01x | *Crying Whát I dó is me: for that I came.* (`iambic:5`) | first syllable `/` | 6 |

### Timing inputs
Two 40-line passages from development works, copied with awk (title, section numbers and blank lines dropped, leading spaces trimmed, Whitman's wrapped lines joined as in research/23):

| Passage | Source (research/23's development table) | Choice | SHA-256 |
|---|---|---|---|
| [andromeda-40.txt](probes/scansion-fixes/passages/andromeda-40.txt): Kingsley, "Andromeda", first 40 verse lines | `zim-verse-dev/kingsley-andromeda.txt` (`00132eec…`, matches research/23) | dactylic 6 | `c943d67572b781a37de6ead8cbfa4a3f8c76237e359a01753bba73204b95f250` |
| [whitman-40.txt](probes/scansion-fixes/passages/whitman-40.txt): Whitman, "Song of Myself", first 40 verse lines | `zim-verse-dev/whitman-song-of-myself.txt` (`c8a01293…`, matches) | plain stress | `a00f9c974e5ffd38f21df939783b8e5a7ce1adba5237e63665e474ba886344f9` |

The single-line timing uses each passage's longest line: Andromeda line 17 and Whitman line 35 (*You shall no longer take things at second or third hand …*).

**For comparison only (no passage call exists yet):** `batch-scan`, which also detects each line and its window, takes about 250 ms in all for the 40 Andromeda lines and 200 ms for Whitman, 22 ms at most for one line. Scanning one Andromeda line per process, cold, takes 12.8 ms on average and 16.5 ms at most. Apple M1 Pro, 16 GB, macOS 27.3 (26C5056a). Index load: about 5 ms.

## The bars (set 2026-12-03, before any code change)
Regression bars. **All must hold at one frozen commit.**

| | Test | Bar |
|---|---|---|
| **a** | research/23 metrical, meter given | **≥ 91/100**, and **zero** rows right at baseline go wrong. Also q010, q015, q021, q087 no longer report the auxiliary as demoted (named q010a–q087a) |
| **b** | research/23 free verse, plain beats | **≥ 18/20**, and zero right→wrong |
| **c** | research/22's 100 lines (v1 gold) | **≥ 84/100**, and zero right→wrong |
| **d** | dev-v2 | **≥ 336/357**, and zero right→wrong |
| **e** | verifier-hard-r23 (and e2) | **≥ 34/54** (e2 ≥ 1/4), zero right→wrong, and every row blamed on a fix-list bug is right: **h04, h03, h06, d06** exactly in e, **n01** in e2, the named checks **b05x, d04x, d07x, h01x, n03w**, and b04 in common metre (its test under f) |
| **f** | Self-tests | **Every fix (1–9) has at least one self-test.** `marginalia-selftest` **ALL PASS**: the 336 checks outside Scansion unchanged and passing, and the Scansion section more than its 141 checks today. An existing Scansion check that has to change is listed in Results with the written rule that requires it. Fix 8's test is b03 + b04 as one stanza in common metre, giving b03 `x / x / x /x /` and b04 `x x /x / x /` |
| **g** | Speed of the passage call | A 40-line passage in **under 200 ms** and one line in **under 50 ms**, on this Mac |

**A right→wrong change fails the bar even if the new reading seems better.** A fix that needs one is reworked or dropped. No gold, dev label or verifier label is changed to make a row right.

**How g is timed:** in-process with `marginalia-pronounce passage`, after the CMUdict index is loaded (the load is reported apart; the app does it once). The first call after the load counts, so the tagger's warm-up is included. Five runs, each a fresh process, on each passage and on each longest line. Every run must be under the bar.

**Reported without a bar:** rows that go wrong→right in each set (a and b as tuning on the test set); every new built word, with its parts, checked by ear (fix 5); the tie-break order (fix 7); the plain-word deviation labels (fix 9); timings per passage.

## Rules for the run
- Code changes only in `Scansion.swift`, the scan commands of `marginalia-pronounce` and the Scansion section of `marginalia-selftest`, on `master` in `/Users/home/Claude/marginalia`. Only the products `marginalia-pronounce` and `marginalia-selftest` are built, in `c2-build`. Never the app target, never `bundle.sh`.
- No Python anywhere, scratch included. Swift, awk and plain shell only. No downloads and no new dependencies.
- The code is **frozen at a commit**, and that hash is recorded here. The run is `sh score-regression.sh all <dir>` with the frozen binary, then `compare baseline <dir>`, the self-test and the timings.
- Because none of this is evidence, a failed bar may be fixed and the run repeated at a new frozen commit. Every run is listed in Results, and the last one counts.
- The files in `baseline/` and `named-checks.tsv` don't change after this commit.
- The results are re-scored from the raw files with a second awk pass before they're written up.

**Pre-run record** (filled in at the run):
- Frozen commit: `4158bed5b2900ae510503418fe0f69630d4bc23f`
- Self-test count: 557 checks, ALL PASS (336 outside Scansion, 221 in Scansion)

## Known limits (stated now)
- **Every set is seen.** These are regression checks, not evidence. The beat view's evidence is research/23's 91/100, and that interval (Wilson 95%, about 84–95%) runs below the bar.
- Set e is one labeller (Claude), not reconciled, picked to be hard. Set c's gold is under conventions v1.
- d04 and d07 are checked against my reading of the verifier's `?`, made after seeing the baseline run.
- A, B, the reconciler, the dev relabeller and the verifier are all Claude and can share blind spots.
- The tagger decides less after fix 3, but it still decides some word classes, and Apple can change it between macOS versions.
- The timing bar is for this Mac (M1 Pro, macOS 27.3).

---

## Results

**Verdict: PASS.** All seven bars (a–g) hold at one frozen commit. No row that was right at baseline went wrong, in any set. This is a regression check on seen lines. It is **not** new evidence: the beat view still ships on research/23's 91/100 at `16d130d`.

| Bar | Needed | Got | Holds |
|---|---|---|---|
| a | ≥ 91/100, 0 right→wrong, q010a–q087a pass | 94/100, 0 right→wrong, 4/4 pass | yes |
| b | ≥ 18/20, 0 right→wrong | 19/20, 0 right→wrong | yes |
| c | ≥ 84/100, 0 right→wrong | 84/100, 0 right→wrong | yes |
| d | ≥ 336/357, 0 right→wrong | 337/357, 0 right→wrong | yes |
| e | ≥ 34/54 (e2 ≥ 1/4), 0 right→wrong, the listed rows right | 38/54 (e2 2/4), 0 right→wrong, every listed row right | yes |
| f | every fix self-tested, ALL PASS, 336 outside Scansion unchanged, Scansion > 141 | ALL PASS, 557 checks: 336 outside Scansion (no source line changed), 221 in Scansion; every fix 1–9 has its own tests | yes |
| g | 40 lines < 200 ms, one line < 50 ms, every run | 40 lines: 70.6 ms at most; one line: 13.4 ms at most | yes |

**Frozen commit:** `4158bed5b2900ae510503418fe0f69630d4bc23f` ("Phase D (beats): Scansion word fixes … + scanPassage API for the beat view — frozen for research/25"), committed 22:23:43.
- `HEAD` was this commit when scored. `git diff 4158bed… -- app/` is empty, and nothing under `app/` is untracked.
- The commit changes only `Scansion.swift`, `marginalia-pronounce/main.swift` (the new `scan-passage` command; `batch-scan` untouched) and `marginalia-selftest/main.swift` (lines added at the end of the Scansion section, none removed).
- The binaries in `c2-build/release` were built at 22:23:01 (`marginalia-pronounce`) and 22:23:16 (`marginalia-selftest`). The newest source is `Scansion.swift` at 22:22:23. No file under `app/` is newer than either binary. SHA-256: pronounce `bde01931…`, selftest `311ca400…`.
- The app target wasn't built, and `bundle.sh` wasn't run.

**Runs:** one run, at 22:24 on 2026-12-03, with `sh score-regression.sh all frozen` and then `compare baseline frozen`. This is the run that counts.
- Per-row files and raw `batch-scan` output: [probes/scansion-fixes/frozen/](probes/scansion-fixes/frozen/). The comparison is saved as `frozen/compare.txt`.
- **Second awk pass:** a separate awk script re-scored every set from the raw `-run.tsv` files and the gold files, and re-checked the 14 named checks. It gave the same counts: 94, 19, 84, 337, 38, 2 and 14/14.
- **Repeatable:** a second full run gave byte-identical per-row files on every set. The `-run.tsv` files were identical apart from `ms`.
- The baseline files still match the hashes above.
- Frozen per-row SHA-256: `a.tsv` `569cd67a…`, `b.tsv` `35e51ee7…`, `c.tsv` `9978d3d2…` (identical to the baseline: no scan in set c changed), `d.tsv` `61a2fb9d…`, `e.tsv` `dc6070f0…`, `e2.tsv` `2cabec39…`, `named.tsv` `d3487b1b…`.

### Each set, baseline → now

| Set | Baseline | Now | Right→wrong | Wrong→right |
|---|---|---|---|---|
| **a** research/23 metrical | 91/100 | **94/100** | 0 | q053, q081, q086 |
| **b** research/23 free verse | 18/20 | **19/20** | 0 | q106 |
| **c** research/22 (v1 gold) | 84/100 | **84/100** | 0 | — |
| **d** dev-v2 | 336/357 | **337/357** | 0 | wb-08 |
| **e** verifier-hard-r23 | 34/54 | **38/54** | 0 | d06, h03, h04, h06 |
| e2 verifier's extra rows | 1/4 | **2/4** | 0 | n01 |
| named checks | 1/14 | **14/14** | 0 | all 13 that failed |

Gains on a and b are research/23's test lines. Fixing their named misses is tuning on the test set, so they are reported here and not counted as evidence.

### Every row that changed

**Right → wrong:** none, in any set.

**Wrong → right (10 rows):**

| Set | Row | Line (meter) | Baseline → now | Cause |
|---|---|---|---|---|
| a | q053 | *Such solemnity, too! One could see he was wise,* (`anapestic:4`) | `/ x/xx / / x / x x /` → `/ x/xx / x x / x x /` (gold) | fix 2: generic *One* is a pronoun, so a function word |
| a | q081 | *Through the congenial gloom … silent and sombre,* (`dactylic:6`) | `… /x x ??`, *sombre* unknown → `… /x x /x` (alternate) | fix 5: *sombre* = *somber*, marked built |
| a | q086 | *By and by they shall marry; and there will be plenty of children!"* (`dactylic:6`) | `/ x x / x /x …`, "promoted: By; promoted: they" → `/ x / x x /x …` (gold) | fix 3: *by and by* is one adverb, so both *by* are content words. Fix 7's tie-break is written around this line. The run can't show whether the tie-break still decides it once fix 3 has changed the word classes |
| b | q106 | *The dark threw its patches down upon me also,* (free) | *down* `x` → `/` (gold) | fix 3: a particle right before another preposition (*down upon*) is an adverb |
| d | wb-08 | *Live on in thy faith—but in mine I will die.* (`anapestic tetrameter`) | `/ x x x / …` → `x / x x / …` (dev label) | fix 3: *on* right before the preposition *in* is an adverb particle. The first beat moves to *on*, and *Live* goes off the beat ("demoted: Live"), as the label has it. This line isn't on the fix list. It's a side gain of fix 3 on a development line |
| e | d06 | *Demur, — you're straightway dangerous,* (`iambic:4`) | *straightway* unknown → `x/ x /x /xx` (gold) | fix 5: *straightway* = *straight* + *way*, marked built |
| e | h03 | *Have fáir fállen, O fáir, fáir have fállen, so dear* (free) | `/ / /x …` → `x / /x …` (gold) | fix 1: *Have* before *fáir fállen* is an auxiliary (the adjective is skipped, *fallen* is a participle) |
| e | h04 | *Generations have trod, have trod, have trod;* (`iambic:5`) | `/x/x / x / x / x`, "demoted: trod" → `/x/x x / x / x /` (gold) | fix 1: *trod* is on the irregular-participle list, so *have* is an auxiliary |
| e | h06 | *Wind-beat whitebeam! airy abeles set on a flare!* (free) | *whitebeam* unknown → `/x /x /x x/ / x x /` (gold) | fix 5: *whitebeam* = *white* + *beam*, marked built |
| e2 | n01 | *Where are the songs of Spring? Ay, where are they?* (`iambic:5`) | `x / x / x / / x x /` → `/ x x / x / / / x /` (gold) | fix 2: interrogative *where* is a content word |

**Scan changed, still wrong (3 rows, all in e):**
- **d04** *Then there 's a pair of us — don't tell!*: `/ x x x / x / x /` → `/ x - x / x / x /` (fix 4: *there 's* joined, *'s* gets `-`). It's still wrong against the verifier's literal `?`. Named check d04x passes.
- **d07** *'T is the majority*: `? x x x/xx` with *'T* unknown → `- x / x/xx` (fix 4: *'T is* = *'tis*, marked built). It's still wrong against the literal `? ? / x/xx`. Named check d07x passes.
- **b05** *Then up an' spake an eldern knight,*: `/ x x / x ?? /` → `x / x / x ?? /` (fix 3: *up* opens its clause before its verb, so it's an adverb). It's wrong now only because *eldern* is unknown, which isn't on the fix list. Named check b05x (*elder*) passes.

**Deviation text changed, scan and score the same (all right before and after, except c085):**
- **fix 1** (the auxiliary is no longer reported as demoted): a q010 (*have*), q015 (*doth*), q021 (*did*) and q087 (*doth*); d m2-22 (*did*) and wb-10 (*doth*); c003 (*do*), c004 (*have*) and c022 (*had*), in both c and d.
- **fix 3** (a particle is a content word, so it's no longer "promoted"): d s073-07 (*by and by*: "promoted: by" gone), ev-19 (*out of*: "promoted: out" gone), and c053 in c and d (*out on*: "promoted: out" gone).
- **c085** (c and d; wrong before and after): *IT was the month of May. Far down the Beautiful River,*. The scan is identical, but the feet are labelled differently: "trochee at foot 3; trochee at foot 4" became "foot 3 has one syllable", with *Far* on a beat and *down* off it. This fits fix 7's tie-break (fewer stressed syllables off the beat). *Confirmed in verification:* rebuilt from `git archive`, `c639b38` and `4158bed` give both alignments the same cost (2.20), and the tie-break picks the one with *Far* on the beat. The scan, and so the score, doesn't change.
- **named h01x** (*Crying Whát I dó is me: for that I came.* as `iambic:5`): *Crying* goes from `x` ("demoted: Crying") to `/` (fix 6). The check passes. h01 itself is still wrong in e, on demonstrative *that*, which isn't on the fix list.
- **New "built:" notes** go with fixes 4 and 5 in d04, d06, d07, h06 and q081. The `batch-scan` columns are unchanged in every set.

**Cost columns** (`cost_line`, `cost_window`; research-only, never scored) changed on about 75 rows (a 15, b 2, c 13, d 31, e 12, e2 2). *Added after verification:* the first version of this list left them out. No bar covers them.

**Detection columns** (`family_*`, `feet_*`; research-only, never in the app, never scored) changed on 14 rows: a q081 and q086; b q106; c052 (in c and d); e d03, d04, d07, b05, h03, h04, h06 and h07; e2 n01. No bar covers them.

**Still wrong now:** a (6): q022, q051, q052, q088, q090 with an unknown word, and q082. b (1): q109 (*Mannahatta*, which stays unknown as required). c (16): the same 16 as at baseline. d (20): the baseline's 21 less wb-08. e (16): m04, m05, m06, m10, f05, d01, d03, d04, d07, b01, b02, b05, b07, h01, h05, h08. e2 (2): n02, n03. None of the remaining e and e2 rows is blamed on a fix-list bug, apart from d04, d07 and b05 (above), which are covered by their named checks.

### Bar e: the listed rows
- h04, h03, h06 and d06 are right exactly in e. n01 is right exactly in e2.
- Named checks b05x, d04x, d07x, h01x and n03w pass. So do all 14 named checks.
- **b04 in common metre:** `scan-passage --common` on b03 + b04 as one stanza gives b03 `x / x / x /x /` (iambic 4) and b04 `x x /x / x /` (iambic 3), both equal to their gold, with *And* off the beat. The self-test "fix 8: b03 + b04 as one stanza in common metre" checks the same and passes.

### Bar f: self-tests
`marginalia-selftest` (frozen binary): **ALL PASS, 557 checks.** The output is saved as `frozen/selftest.txt`.
- **Outside Scansion: 336**, the same count as at baseline. `git diff 2ce55d5 4158bed -- app/Sources/marginalia-selftest/main.swift` is one hunk at the end of the Scansion section, with 322 lines added and none removed, so no check outside Scansion changed.
- **Scansion: 221**, against 141 before: the 141 existing checks (unchanged in source, all passing), plus 46 tagged with a fix number and 34 tagged "review fix" (added in the pre-freeze review).
- **No existing Scansion check had to change**, so there are no rules to cite.

| Fix | Self-tests ("fix N" + "review fix N") | Examples |
|---|---|---|
| 1 auxiliaries | 8 + 5 | *have trod*; *did the little Maid reply*; main-verb *did his duty* stays content |
| 2 *one* / *where* | 6 + 4 | generic *One could*; *one by one*; *Where are the roses now?*; relative *Where the mountains rise* stays `x` |
| 3 particles | 5 + 7 | *down upon*; *up* before *and* + verb; *by and by*; *sat on his horse* stays a preposition |
| 4 spaced contractions | 2 + 3 | *'T is* = *'tis*, `-`; *there 's*, *They 'd*; *'T* typed with U+2018 |
| 5 built words | 8 + 10 | *sombre*, *valour*, *whitebeam*; *Mannahatta*, *Bennevis*, *silvan*, *darkling* not split |
| 6 merged syllable keeps stress | 2 + 0 | *Flying* as one syllable; *Ev'n* |
| 7 tie-break | 1 + 1 | *the* before *basalt* off the beat; *a LONG fareWELL* |
| 8 common metre | 4 + 0 | b03 + b04 as one stanza; a blank line restarts the count; a single line keeps 4-or-3 |
| 9 passage call | 10 + 4 | one result per line; no detection; plain words with no terms to look up; `\r\n` |

### Bar g: speed of the passage call
`marginalia-pronounce scan-passage` with the frozen binary. Each run is a fresh process, and the time is the first `scanPassage` call after the index loads, so the tagger's warm-up is included. Five runs each. Apple M1 Pro, 16 GB, macOS 27.3 (26C5056a). Log: `frozen/timing.txt`.

| Input | Choice | Five runs (ms) | Slowest | Bar |
|---|---|---|---|---|
| andromeda-40.txt, 40 lines | dactylic 6 | 68.1, 70.6, 67.1, 67.3, 67.1 | **70.6** | < 200 |
| whitman-40.txt, 40 lines | plain stress | 42.2, 40.4, 41.5, 40.4, 42.0 | **42.2** | < 200 |
| Andromeda line 17 alone | dactylic 6 | 12.8, 12.1, 12.0, 12.1, 12.2 | **12.8** | < 50 |
| Whitman line 35 alone | plain stress | 12.8, 12.0, 13.4, 12.4, 12.4 | **13.4** | < 50 |

- **Per line within a passage:** about 1.7 ms (Andromeda) and 1.0 ms (Whitman) on average. One line alone costs about 12 ms, which is mostly the tagger's first-call warm-up.
- **Index load:** 5.5–5.9 ms, timed apart.
- Two more runs, saved with their output as `frozen/passage-andromeda-40.txt` (69.7 ms) and `frozen/passage-whitman-40.txt` (40.2 ms), were also under the bar.

### Reported without a bar
**New built words (fix 5, and fix 4's joins), checked by ear.** These are all the built words the sets gained. None was lost.

| Word | Read as | Row | By ear |
|---|---|---|---|
| *sombre* | *somber* (British -re as -er) | a q081 | SOM-bre `/x`: right |
| *straightway* | *straight* + *way* (closed compound) | e d06 | STRAIGHT-way `/x`, as the gold: right |
| *whitebeam* | *white* + *beam* (closed compound) | e h06 | WHITE-beam `/x`, as the gold: right |
| *'T is* | *'tis* (*'T* printed apart, joined) | e d07 | one syllable on *is*, *'T* `-`: right |
| *there 's* | *there's* (*'s* printed apart, joined) | e d04 | one syllable on *there*, *'s* `-`: right |
| *sackcloth* | *sack* + *cloth* (closed compound) | Andromeda line 21 (timing passage, no baseline) | SACK-cloth `/x`: right |

- No name was split. *Mannahatta* (q109) stays unknown, and its self-test checks this, along with *Bennevis*, *silvan* and *darkling*.
- The timing passages show no other fix-4 or fix-5 builds. Their other built words (*hill-sides*, *form'd*, *beholders* …) come from rules that were there before.

**Tie-break order (fix 7)**, as written in `Scansion.swift` (`Tie`, `keepOld`). Two alignments tie when their costs differ by at most 1e-9. The tie is then broken by:
1. fewer function words on a beat;
2. then fewer stressed syllables off the beat (a content monosyllable, or a polysyllable's primary stress);
3. then, still equal, the first found, in the fixed order of `Key.rank` (repeatable).

**Plain-word deviation labels (fix 9)**, as the passage call prints them. Counts are over both timing passages (saved in `frozen/passage-*.txt`):
- *The last beat has one light syllable after it, not two.* (39)
- *Only one light syllable follows beat 4 instead of two.* (37 across beats 1–5)
- *salt is said lightly, beside a stronger stress.* (17 of this kind)
- *form'd is said shorter, in 1 syllable.*
- *slow-footed is stressed on its first part here; such words usually stress the last.*
- *perfect takes its noun stress (/x), as the sentence uses it.*
- *sackcloth isn't in the dictionary as spelled, so it is read as sack + cloth (two words written as one).*
- *loafe isn't in the pronouncing dictionary, so its stress isn't shown (?).*

From the b03 + b04 common-metre run:
- *Two light syllables come before beat 1 instead of one.*
- *she takes a beat between two light syllables.*

None of them uses a metrical term. The self-test "fix 9: no deviation's plain wording uses a term to look up" checks this.

### Known limits
- **Seen sets only.** Every line here was scored, tuned on, or written to find these bugs. This shows the fixes break nothing that was right. It shows nothing about new verse. The gains on a and b (q053, q081, q086, q106) are research/23's named test misses, so they are tuning on the test set. The beat view's evidence stays research/23's 91/100 (Wilson 95%, about 84–95%), and that range runs below the bar of 90.
- **NLTagger version dependence.** Fix 3 moves *by*, *down*, *up*, *out*, *on* and others to rules, but the tagger still decides other word classes, and it decides when fix 1 skips an adverb or adjective. Fix 5's closed-compound split cuts at a macOS hyphenation point, and it uses the tagger to tell a capitalised name from a common word. Apple can change either between macOS versions. These results hold on macOS 27.3 (26C5056a) only.
- d04 and d07 count as fixed only by my reading of the verifier's `?` as `-`, made after seeing the baseline. Against the literal gold they stay wrong.
- **c085's** label change: first put down to the tie-break by inference; verification later confirmed it (equal costs, 2.20).
- **q086:** the run can't separate fix 3 from fix 7. Both act on this line.
- **The by-ear check** of built words is one listener (Claude). It covers only the words these sets and passages reach. The guard against splitting names is tested on four words.
- **One labeller.** Set e is a single labeller, picked to be hard. Set c is v1 gold. All the labellers, verifiers and this scorer are Claude, and can share blind spots.
- **Common metre** is checked on one stanza pair (b03 + b04) and the self-tests, not on a full ballad.
- **Speed** is timed on this Mac only (M1 Pro, macOS 27.3), with five runs per input.
- **Detection** changed on 14 rows. It isn't in the app and isn't checked here.

## Verification (independent, 2026-12-03)

A separate verifier, who didn't trust the write-up, rebuilt `16d130d`, `c639b38` and the frozen `4158bed` from `git archive` with `swiftc` (outside the repo) and re-ran every set with its own awk scorer. That scorer finds columns by header name and doesn't use `score-regression.sh`.

**The result reproduces.**
- Every count matches: a 91 → 94, b 18 → 19, c 84 → 84, d 336 → 337, e 34 → 38, e2 1 → 2, named 1 → 14, with 0 right → wrong anywhere.
- Raw output is byte-identical to `frozen/*-run.tsv` and `baseline/*-run.tsv` on all 7 files.
- The per-row verdicts agree on all 735 rows, and every hash matches.
- The bars commit (`2ce55d5`) comes before the freeze and touched nothing under `app/`.
- The self-test gives ALL PASS, 557 checks. Bar g re-timed: 66–68 ms for 40 Andromeda lines, 40–41 ms for 40 Whitman lines, 11–12 ms for one line.

**Write-up errors, corrected above** (each marked *Corrected* or *Added*):
1. "scans exactly as `16d130d`" was true of every scored column, not of `cost_window` on m01.
2. The changed-row list left out the research-only cost columns (about 75 rows).
3. c085 wasn't beyond confirmation: a rebuild reads the costs, and they confirm the tie-break.

**The app path on 30 new lines (no bar; a look, not evidence).** The verifier picked 30 public-domain lines no one had used, and checked them against the repo, every branch and the build kit's text. It hand-scanned them under conventions v2 before any run (`handscan.tsv`, SHA-256 `cb9f72d1…`), then ran them through `MeterScanner.scanPassage`, the way the beat view calls it. The lines:
- Goldsmith, *The Deserted Village* 1–4 (iambic 5);
- Hardy, "Channel Firing" 1–4 (iambic 4) and "The Voice" 1–3 (dactylic 4);
- Wordsworth, "A slumber did my spirit seal" (common metre, 2 stanzas) and "The Reverie of Poor Susan" st. 1 (anapestic 4);
- Blake, "Introduction" to *Songs of Innocence* st. 1 (trochaic 4);
- Amy Lowell, "The Taxi" 4–6 (plain stress).

**29 of 30 match its hand scans.** The miss is *chancel* ("And broke the chancel window-squares"): it isn't in CMUdict, so it is shown as `??`, as convention 10 says. Common-metre counting restarted correctly at the second stanza.

**What the verifier found in the code** (none changes a scan; each is a follow-up):
1. **A stress off the beat gets no plain-word note when the beat next to it is also stressed.** Examples: *Hangs* in "Hangs a Thrush…" (anapestic) and *how* in "Woman much missed, how you call to me" (dactylic). The marks are right; only the note under the line is missing.
2. **Built words lose their elision note.** *loveliest* (= *lovely* + *-est*) and *labouring* are said in fewer syllables than written. The plain note says only "read as lovely + -est", not that the word is said in 2 syllables.
3. **"Said shorter" misleads on ordinary forms.** *cheer'd*, *delay'd* and *our* get "…is said shorter, in 1 syllable". That is their normal length; it is shorter only than a sounded *-ed* or CMUdict's first variant of *our*.
4. **The scanner depends on `Pronounce.swift`,** which the rhyme work owns and is still changing. After every rhyme merge into master, sets a–e2 and the named checks must be re-run (`sh probes/scansion-fixes/score-regression.sh all <dir>` then `compare frozen <dir>`). Any right → wrong must be explained before the beat view relies on it.
5. **Two named checks are weak.** h01x (`^/`) and n03w (`^x `) test only the first mark. h01x would pass even with *Crying* merged into one syllable.

Items 1–3 are in what the beat view shows the writer, so they are fixed before the beat view ships: research/25a below. Item 4 is now a standing rule. Item 5 is noted for the next probe.
