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
- `HEAD` (`c639b38`, after the merge `388021f`) scans exactly as `16d130d` does. `git diff 16d130d HEAD -- app/` touches only the rhyme work (`Pronounce.swift`, `RhymePanel.swift`, `WordFrequency.swift`, the rhyme commands and the rhyme self-tests); `Scansion.swift` and the Scansion self-tests are unchanged. The baseline run below reproduces research/23's run on all 120 lines.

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
- Frozen commit: —
- Self-test count: —

## Known limits (stated now)
- **Every set is seen.** These are regression checks, not evidence. The beat view's evidence is research/23's 91/100, and that interval (Wilson 95%, about 84–95%) runs below the bar.
- Set e is one labeller (Claude), not reconciled, picked to be hard. Set c's gold is under conventions v1.
- d04 and d07 are checked against my reading of the verifier's `?`, made after seeing the baseline run.
- A, B, the reconciler, the dev relabeller and the verifier are all Claude and can share blind spots.
- The tagger decides less after fix 3, but it still decides some word classes, and Apple can change it between macOS versions.
- The timing bar is for this Mac (M1 Pro, macOS 27.3).

---

## Results
(Filled in after the run.)
