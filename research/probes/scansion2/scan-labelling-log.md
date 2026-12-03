# Second scansion probe (research/23): how the two hand scans were reconciled (2026-12-03)

Role: reconciler. Rules and conventions: [research/23](/Users/home/Claude/marginalia/research/23-scansion-probe-2.md), "Hand-scan conventions v2" (rules 1–11, amendments v2-a to v2-h), "Rules for the run" and rule 9 (alternates: at most 15 on the 100 metrical lines, up to 5 more on the 20 free-verse lines).

| File | Role | SHA-256 |
|---|---|---|
| `test-lines.tsv` | input (matches research/23's extraction log) | `af2ea184b7a629098d6677efb0fe9765af6df973ddc54f22fd2dd7eb67566902` |
| `scan-A.tsv` | input, labeller A | `262a29e540a25da812baf0a51e17b0653678cf0c5f63c76602230058ea75e534` |
| `scan-B.tsv` | input, labeller B | `23eb0fa21e52eac514841bfaba6ebefb9194bee940dee9d27b32e064827a4795` |
| **`scans.tsv`** | **output, the final gold**: 121 lines (header + 120 rows), 9 columns `id family work meter_given line window scan alternate notes` | **`d8d59f52669e8a3cb23a3a9c256e8c6edecd423459396ed7f5c524d80f8c2090`** |
| `check-gold.awk` | the awk checks below | — |

**Where these files are.** All of them are in `/Volumes/ExtSSD/Claude/marginalia-build/scansion2-test/`. The task named `research/probes/scansion2/` in the repo for the inputs and the outputs. The inputs aren't there, and research/23 rule 3 keeps test lines, A, B, the gold and the logs here, out of the repo until the run, "so the build track can't see it". The extractor and labeller A did the same thing. So the gold and this log (which quotes test lines) were written here. Only the gold's SHA-256 goes into the repo, in research/23's "Gold fingerprint" section.

## Blindness
- **Opened:** research/23 (whole note); `test-lines.tsv`, `scan-A.tsv`, `scan-B.tsv`, `scan-A-log.txt` (this folder); `research/probes/scansion2/extraction-log.md` (a grep for paths only); research/22's reconciliation log `research/probes/scansion/scan-labelling-log.md` (lines 1–80: method and conventions readings, no scanner output); `research/probes/scansion-dev/dev-v2-log.md` and an awk listing of the marks on determiners and quantifiers in `dev-v2.tsv`, to see how the development labels treat *all*, *such*, *this*, *that* and *no*. These are hand labels made blind to the scanner, not scanner output. Directory listings of `research/probes/scansion/`, `scansion2/` and `scansion-dev/` (file names only).
- **Not opened:** no Swift source under `app/`; no marginalia binary was run; no CMUdict; `research/probes/scansion/run-scan.tsv`, `score-scan.tsv` and any other scanner output weren't opened; research/22's Results section wasn't read. No published scansion was looked up, and no ZIM entry or saved test text was opened.
- **Method:** every line was read aloud by ear and re-derived from the written rules. First marks come from rules 2–4 (polysyllables by rule 2, content monosyllables `/`, function words `x`). Then rule 4 demotion is applied on those first marks, then rule 3 promotion (v2-a order), against the template positions set by `meter_given` (rule 6 for extra syllables). Checks were done in awk only. No Python was used anywhere.

## Agreement before reconciliation
| Measure | A vs B |
|---|---|
| **Whole lines identical** | **117 of 120** (metrical 98 of 100, free verse 19 of 20) |
| **Word groups identical** | **958 of 962** (99.6%): metrical 784 of 787, free verse 174 of 175 |
| Same syllable count | 120 of 120 lines |
| Alternates declared | A: 9 (q011 q012 q032 q044 q076 q077 q081 q085 q110). B: 6 (q011 q032 q044 q046 q076 q077). The same alternate on 4 lines (q011, q032, q044, q077) |
| One labeller's scan is the other's scan or alternate | 119 of 120 (all but q053) |

All three disagreements were about stress, and all four differing groups are monosyllables. None was about syllable count.

## The 3 disagreements
| # | id | Line | A scan (A alt) | B scan (B alt) | Decision | Reason |
|---|---|---|---|---|---|---|
| D1 | q053 (`anapestic:4`) | Such solemnity, too! One could see he was wise, | `x x/xx / x x / x x /` (none) | `/ x/xx / x x / x x /` (none) | **scan = B; alt = A** | The only difference is *Such*. A reads it as a determiner, so a function word, `x`. B reads it as a content word, which keeps its stress because it is off the beat with the line edge and the `x` of *so-* beside it (rule 4, v2-a). **The conventions don't settle this.** Rule 3 lists articles, prepositions, conjunctions, pronouns and auxiliaries; rule 4 lists nouns, main verbs, adjectives and adverbs. Exclamative *such* ("Such a carriage, such ease and such grace! / Such solemnity, too!") is in none of these by name. B's reading is the scan because it is how the line is performed: the stanza's repeated exclamative *such* is emphatic. It is also the nearest written analogue: v2-b makes exclamative *how* and *what* content words. A's reading is standard too, so it is the alternate (rule 9). The rest of the line is agreed: *too* is an adverb on a beat, and *One* is the generic pronoun (`x`). |
| D2 | q076 (`dactylic:6`) | In the Old Colony days, in Plymouth the land of the Pilgrims, | `x x / /xx / x /x x / x x /x` (`/ x x /xx / x /x x / x x /x`) | `/ x x /xx / x /x x / x x /x` (`x x / /xx / x /x x / x x /x`) | **scan = B; alt = A** | Each labeller had already given the other's reading as its alternate. The line has 16 syllables, so it fits the hexameter with one disyllabic foot and *In* on the first beat (*IN the old \| COL-o-ny \| DAYS, in \| PLYM-outh the \| LAND of the \| PIL-grims*). Then the rules decide. *Old* is a content monosyllable off the beat, directly before the stressed *Col-* in the same phrase, so rule 4 demotes it. *In* is a function word on the line's first beat with `x` after it, so v2-a promotes it. Both labellers applied the same rules on q079 (*the old Puritan*, *old* demoted) and on every line-initial function word of a trochaic or dactylic line (q031 q033 q035 q037 q038 q042 q049 q050 q081 q084 q091 q093 q094). A's reading (an anapestic first foot, *In the OLD*, the proper-name stress) is allowed by rule 6 and is the natural prose reading, so it is the alternate. |
| D3 | q110 (`free`) | Flaunt away, flags of all nations! be duly lower'd at sunset! | `/ x/ / x x /x x /x /x x /x` (`/ x/ / x / /x x /x /x x /x`) | `/ x/ / x / /x x /x /x x /x` (none) | **scan = B; alt = A** | Free verse (rule 11): no promotion or demotion, so the mark on *all* is just its class. A reads it as a determiner (`x`); B reads it as a quantifier, so a content word (`/`). **The conventions don't settle this** (see the word-class call below). B's reading is the scan, because *all* is stressed when the line is read aloud (*flags of ALL NAtions*), and it matches the D1 call. A's scan was already A's own alternate, so it is the alternate. |

## Word-class call: quantifier *all* and exclamative *such* (not settled by the conventions)
A's log says it treats determiners (*this, that, such, all, no*) as function words. B treats *such*, *all* and *no* as content words (B's notes on q030, q053, q085, q097, q110). The written word lists don't decide which is right. They name *articles* and *pronouns*, not determiners or quantifiers. No new class was made. Each line where the call changes a mark gets one reading as the scan and the other as a declared alternate. The scan always takes the stressed reading:

| id | Word | Scan | Alternate | Effect |
|---|---|---|---|---|
| q053 | *Such* (exclamative) | stressed (B) | function word (A) | D1 above |
| q085 | *all* (*That all the rest had departed*) | stressed: `x / x / x x/x x / x x/ x x /x` (A and B agree) | function word: `/ x x / x x/x x / x x/ x x /x` (A's alternate) | see below |
| q110 | *all* (*flags of all nations*) | stressed (B) | function word (A) | D3 above |

**q085.** A and B gave the same scan for different reasons. B: *all* is a content word off the beat with `x` on both sides, so it keeps its stress, and *That* isn't promoted because `/` *all* follows it. A: *That* is anacrusis and *all* is promoted on a beat. A's reason isn't used. The line has exactly 17 syllables and fits the hexameter template with *That* on the first beat, and rule 6 covers extra syllables, not a shifted template. The agreed scan is kept (it is B's reasoning and the natural performance, *that ALL the REST*). A's alternate is the function-word reading under the template (*That* promoted, *all* `x`), so it is kept as the class alternate.

**Every other determiner or quantifier in the set gets the same marks under either class**, so no scan depends on the call there:
- On a beat (promoted, or `/` as content): q011 q013 q015 q027 q036 q047 q064 *all*; q078 *All* (an adverb, "wholly"); q079 *Such*; q091 *All*.
- Off the beat directly beside a `/` (demoted, or `x` as function): q008 *This*, q030 *such*, q069 *that*, q080 *this*, q089 *more*, q097 *No*.

Demonstratives and possessives (*this, that, my, his, thy, whose*) are function words (pronouns) in every scan, as in the development gold (research/22 c088, *IN that delightful land*). No test line turns on them. **Flag for Michael:** if he wants a written rule for quantifiers and exclamative *such*, it should go into the conventions and the development labels together. The three alternates above cover both readings, so the score doesn't depend on the call.

## Consistency checks (all 120 lines, re-derived by ear and rule)
| Check | Result |
|---|---|
| **Rule 4 v2 inversions** (a content monosyllable off the beat with no `/` beside it in its phrase keeps `/`) | Kept: q003 *Vext*, q010 *Souls*, q051 *Just*, q061 *Let*, q096 *Made* (line-initial, `x` after); q040 *things* and *not*; q045 *not*, and *dumb* (the comma before *driven* is a phrase edge); q046 the final *dead*; q053 *Such* and q085 *all* (word-class call). Demoted (off the beat directly beside `/` in the same phrase): q003 *dim*, q008 *slow* and *make*, q011 *Death*, q012 *Moans*, q014 *John*, q021 *how*, q034 *there*, q046 *Past*, q047 *men*, q054 *out*, q055 *sat*, q059 *brought*, q061 *whole*, q062 *rang*, q066 *sweet*, q071 *no*, q072 *How*, q076 *Old*, q079 *old*, q092 *Eve's*, q097 *how*, q098 *so*, q100 *hands*. Pass: no `/` content monosyllable off the beat has a `/` beside it in its phrase, and no `x` content monosyllable lacks one. |
| **Rule 3 promotion with v2-a line edges** | Every function word on a beat between two `x` (line edges count as `x`) is `/`, and no other function word is `/`. That includes line-initial *In, To, When, And, I, Is, A, With, Through, Round, All, Who, O, They* on trochaic and dactylic first beats, and line-final *me* (q010, q067), *mine* (q036) and *be* (q027). Not promoted because a `/` is beside them: q003 *the*, q010 *that*, q040 *And*, *are* and *what*, q045 *Be* and *like*, q046 *its*, q085 *That*. Pass. |
| **v2-a order** (demotion on first marks, then promotion) | Applied in q008 (*slow*, *make* demoted, then *by*, *to* promoted), q021 (*how* demoted, *he* promoted), q030 (*such* `x`, *to* promoted), q034 (*there* demoted, *and* promoted), q047 (*men* demoted, *all* `/`). Pass. |
| **Particle, adverb and interjection classes (v2-b)** | Adverbs and particles are content words: *round* q012, *here, yet* q026, *not* q032 q039 q040 q045, *too* q053 q103, *out* q054, *up* q055 q109, *best* q057, *close* q062, *then* q068, *no* q071, exclamative *How* q072, *there* (place) q073, *here* q074 q105, *All* (adverb) q078, *How* q087, *so* q098, *down* q106, *more* q108, *Once* q120. *O* is a function word (q094, promoted). *Ah* is a content interjection (q108). Existential *there* is a function word in q086 (*there will be*, promoted on its beat). In q034 *there rain'd* isn't on the v2-b list, so it is an adverb, demoted beside *rain'd*. It is `x` either way. Interrogative and relative *what* (q040, q108), *who* (q080) and *whose* (q079) are pronouns (`x`). Generic *One* (q053) is a pronoun; *One* (q089), *one* (q038) and *Three* (q111) are numerals. Pass. |
| **Copula and auxiliaries** | Forms of *be* (copula, auxiliary or existential), *have* and *do* as auxiliaries, and *doth* and modals are function words in every line: q003 *am* (promoted), q014 *was*, q036 *is*, q041 *art*, q042 *Is* (promoted), q045 *Be*, q113 *art*, q117 *was*. Main verbs are content words: *do* q028, *have* q115, *Let* q046 q061. Pass. |
| **Neutral two-syllable prepositions (v2-c)** | Metrical, the syllable on the beat stressed: q013 *until*, q020 *behind*, q033 *before* (all `x/`). Free verse, ordinary stress (second syllable): q101 *below*, q106 *upon*, q112 *upon*, q114 *among*, q118 *before*. q023 *behind* has no object, so it is an adverb (rule 2, *be-HIND*). It is `x/` either way. Pass. |
| **Rule 2 polysyllables** | A primary off the beat is `/`: q006 *Little*, q066/q070 *Never*, q074/q080 *Even*, q077 *worn*. A secondary on a beat is `/`: q016 *underneath*, q017 *exercise*, q031 *marriage-pillows*, q077 *well-worn*. A secondary off the beat is `x`: q026 *Comrades*, q037 *steamship*, *railway*, *mankind*, q048 *Footprints*, q049 *shipwrecked*, q059 *portfolio*, q075 *reconciles*, q084 *sunshine*, q104 *serpentine*. An unstressed syllable on a beat is `x`: q009 *offices*, *tenderness*, q014 *citizen*, q022 *calendrer*. Pass. |
| **Elision (rule 5)** | Marked in the text, always merged: *o'er, Thro', tho', 'tis* and every *-'d* form (*toil'd, flow'd, rain'd, widen'd, match'd, widow'd, sigh'd, Fashion'd, lower'd, call'd, cross'd, mast-hemm'd*). Merged where the meter needs it: *every* 2 and *hour* 1 (q006), *dangerous* 2 (q032), *Funeral* 2 (q044), *cerements* 2 (q090). Kept full where the meter takes them: *heavens* 2 (q034), *heavenly* 3 (q069), *Even* 2 (q074, q080), *congenial* 4 (q081), *family* 3 (q092), *delirious* 4, *portfolio* 4, *Colony* 3, *Puritan* 3. *fire* 1 (q082) and *our* 1 (q042) are the ordinary spoken forms. *-ed* is silent except after *t* (*departed* q085, *repeated* q088). In q078 *surprised* is 2, *embarrassed* 3 and *bewildered* 3. No line has a printed *-èd* or a diaeresis. Elision alternates are declared where both forms are standard: q032, q044, q081. Pass. |
| **Extra syllables (rule 6)** | Feminine ending: q054 *rations*. Headless anapestic lines: q051, q059, q063, q065, q067, q068, q069, q072, q075. The catalectic trochaic lines (Locksley Hall, 15 syllables; Psalm of Life, 7) and the dactylic lines with disyllabic feet are scanned as read. Pass. |
| **Format (rules 7–8)** | One group per word. The split is on spaces, em/en dashes and `--`; outer punctuation and quotes are stripped (q100 *—Cross*, q118 *god,--*, q026 *'tis* → *tis*). Pass (awk, below). |

### Consistency fixes
**No agreed scan needed a change.** Every check above passed on the 117 agreed lines and on the 3 reconciled ones.
- Alternates: none of A's or B's alternates was dropped. On q076 and q110 the scan and the alternate are the two labellers' readings. q053 gains A's scan as its alternate. q085 keeps A's alternate, now as the word-class alternate. These are all logged above.
- Notes: the gold's notes are B's notes (A's where B's is empty), prefixed `A=B`, except on the 12 lines with a decision or alternate. q023 uses A's note, because B's note calls *behind* a neutral preposition, and here it is an adverb.
- Not added: lines where a spondee is a common performance but no labeller offered one (for example q003 *dim sea*, q008 *slow prudence* and *make mild*, q079 *old Puritan*, q089 *One more*) get no alternate. The task gives alternates to labeller readings and to unsettled cases only, and rule 4 settles these.

## Final alternates: 10 metrical (cap 15), 1 free verse (cap 5)
| id | Alternate | Source | Kind |
|---|---|---|---|
| q011 | `/ /x / x /x / x /` | A and B | spondee, *Death* |
| q012 | `/ / x /x /x / x /` | A | spondee, *Moans round* |
| q032 | `/ x /xx / x /x / x/ x / x/` | A and B | *dangerous* as 3 |
| q044 | `/xx /x / x /` | A and B | *funeral* as 3 |
| q046 | `/ x / / /x x /` | B | spondee, *dead Past* |
| q053 | `x x/xx / x x / x x /` | A's scan | word class: *Such* as a function word |
| q076 | `x x / /xx / x /x x / x x /x` | A's scan (B's alternate) | anapestic first foot, *Old* stressed |
| q077 | `/ x x /x / x /x / x x /x` | A and B | stress-shifted *WELL-worn* |
| q081 | `/ x x/x / x x /x /x x /x` | A | *congenial* as 3 |
| q085 | `/ x x / x x/x x / x x/ x x /x` | A | word class: *all* as a function word |
| q110 | `/ x/ / x x /x x /x /x x /x` | A's scan (A's alternate was B's scan) | word class: *all* as a function word |

## Checks (awk only: `awk -F'\t' -f check-gold.awk test-lines.tsv scans.tsv`)
`rows=120 metrical_alts=10 (cap 15) free_alts=1 (cap 5) problems=0`. The script checks:
- the header and 9 columns per row;
- that ids match test-lines.tsv, in the same order, each once;
- that **columns 2–6 (family, work, meter_given, line, window) are byte-identical** to test-lines.tsv's family, work, meter_given, line and window;
- that scans and alternates use only `/` and `x`, in single-space-separated groups;
- that **groups equal words** for every scan and every alternate (rule 7 with v2-g; the tokenizer is the one in `dev-v2-check.awk`);
- that no alternate equals its scan, that each line is inside its window, that the alternate caps hold, and that there is no CR (`grep -c $'\r'` also gives 0).

Syllable and beat counts by meter were also listed with awk. Every metrical line has a syllable count its meter allows, given rule 6.

## Limits
A, B and the reconciler are all Claude, not a human prosodist, and can share blind spots. The A/B agreement is high (117/120), which partly reflects that: both labellers apply the same written rules. Two of the three disagreements, and one agreed line, turn on a word class that the conventions leave open. Both readings are declared there.
