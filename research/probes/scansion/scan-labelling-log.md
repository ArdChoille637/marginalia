# Scansion probe: how the two hand scans were reconciled (2026-12-02)

Rule and conventions: [22-scansion-probe.md](../../22-scansion-probe.md), section "Hand-scan conventions".
Inputs: [test-lines.tsv](test-lines.tsv), [scan-A.tsv](scan-A.tsv), [scan-B.tsv](scan-B.tsv).
Output: [scans.tsv](scans.tsv), the final gold file. It has 100 rows and 9 columns (`id family work meter_given line window scan alternate notes`). The family, work, meter_given, line and window columns are copied byte for byte from test-lines.tsv.

**Blindness:** the reconciler read only the three files above and note 22. No Swift source under `app/` was opened, no marginalia binary was run, CMUdict was not opened, and no published scansion was looked up. Every decision below comes from the conventions and from reading the lines aloud.

**Limits (as note 22 says):** labeller A, labeller B and the reconciler are all Claude, not a human prosodist. The two scans were made independently, but they aren't independent the way two human experts would be.

## Agreement before reconciliation
| Measure | A vs B |
|---|---|
| **Exact line agreement (whole scan identical)** | **94 of 100 lines (94%)** |
| Word groups identical | 833 of 844 (98.7%) |
| Same syllable count | 100 of 100 lines |
| Alternates declared | A: 14, B: 14. The same alternate on 2 lines (c034, c054) |
| One labeller's scan appears as the other's scan or alternate | 100 of 100 lines |

All 6 disagreements were about stress. None was about syllable count. On every disagreement, at least one labeller had already given the other's reading as its own alternate.

## The 6 disagreements
In all six, A's reading became the scan and B's scan became the declared alternate. Each choice was made by applying the conventions, and it wasn't decided by labeller. The reasons are below.

| id | Line | A scan (A alt) | B scan (B alt) | Decision | Reason |
|---|---|---|---|---|---|
| c002 | Not mine own fears, nor the prophetic soul | `/ x x / x / x/x /` (`x / x / x / x/x /`) | `x / x / x / x/x /` (`/ / x / x / x/x /`) | scan = A; alt = B's scan | *Not* is an adverb, so it's a content word under rule 4. At line start, followed by the function word *mine* in the beat position, it keeps its stress as an initial inversion. Both labellers read c011 *Lo*, c013 *Love* and c019 *Red* this way. The contrastive reading (*Not* demoted, *mine* promoted) is also standard, so it is the alternate. B's alternate (spondee *NOT MINE*) was not kept: it stresses the function word *mine* off a promotion (rule 3), and only one alternate is allowed. |
| c003 | O! for my sake do you with Fortune chide, | `x / x / x / x /x /` (`/ x x / x / x /x /`) | `/ x x / x / x /x /` (`x / x / x / x /x /`) | scan = A; alt = B's scan | Interjections aren't in either word list in rules 3 and 4. Both labellers treated *O* as an unstressed particle in c010 (*O! call not me*) and c032 (*O Birch-tree*). The same is done here, as in the familiar *O for a Muse of fire*: *for* and *you* are promoted. Reading *O!* as a stressed interjection (initial inversion) is also standard, so it is the alternate. Each labeller had already given the other's reading as its alternate. |
| c006 | No, Time, thou shalt not boast that I do change: | `/ / x / x / x / x /` (`x / x / x / x / x /`) | `x / x / x / x / x /` (`/ / x / x / x / x /`) | scan = A; alt = B's scan | Rule 4 demotes only "in the same phrase". *No,* is its own comma phrase, and an emphatic denial, so it isn't demoted. *shalt* and *I* are promoted, and *not* is demoted. B's reading (*No* as a weak response particle) is also standard, so it is the alternate. Each labeller had already given the other's reading as its alternate. |
| c007 | In the old age black was not counted fair, | `x / x / / x x /x /` (`x x / / / x x /x /`) | `x x / / / x x /x /` (`x / x / x / x /x /`) | scan = A; alt = B's scan | *old* sits off the beat, directly before the beat on *age* in the same phrase, so rule 4 demotes it. Then *the* is on a beat between two x, so rule 3 promotes it. Both labellers read c027 (*Great Bear*, *Bear* demoted, *From*/*of* promoted) the same way. Both labellers kept *black* stressed. It opens the clause after the fronted *In the old age*, and the next beat holds only the function word *was*. B's scan (pyrrhic + spondee, *In the OLD AGE*) is a standard reading, and A already had it as an alternate, so it is the alternate. B's alternate (fully regular, *black* demoted and *was* promoted) was not kept: demoting a clause-initial content word before a function word goes against the inversion practice both labellers used in c008, c011, c013 and c019. |
| c021 | And it grew wondrous cold: | `x / x /x /` (`x x / /x /`) | `x x / /x /` (none) | scan = A; alt = B's scan | *grew* is a main verb off the beat, directly before the stressed beat on *won-* in the same phrase, so rule 4 demotes it. Then *it* is promoted (rule 3), and the line's 6 syllables scan regularly. Both labellers demoted *grew* the same way in c042 (*my soul grew stronger*). The anapestic reading with *grew* stressed is standard in the Mariner, which has many anapestic openings (c015, c025), and A had already given it as an alternate. So it is the alternate. |
| c089 | Half a league, half a league, | `/ x / / x /` (`/ x x / x x`) | `/ x x / x x` (`/ x / / x /`) | scan = A; alt = B's scan | Rule 4 demotes a content word only when it is directly next to a beat in the same phrase. Each *league* ends its comma phrase, and the only syllable beside it inside that phrase is an unstressed *a*. So *league* keeps its stress. Both labellers treated the phrase-final content words in c094 (*knew*), c098 (*bare*), c099 (*air*) and c100 (*there*) the same way, and B also gave them `/`. In c090 (*Half a league onward*) *league* sits next to the beat on *on-*, so it is demoted there, as both labellers agreed. The chanted pure-dactyl reading (*league* demoted across the comma) is a standard reading, and each labeller had already given the other's reading as its alternate. So it is the alternate. |

## How the conventions were read (applied the same way to all 100 lines)
These readings were already implicit in the 94 agreed lines. They are written down here so that the scan and the scorer use the same reading.
1. **"Beat" in rule 4 means a stressed beat in the same phrase.** A content monosyllable off the beat is demoted when a stressed syllable on a beat stands directly beside it inside its own phrase. It keeps its stress (an inversion) when it opens a phrase (line start, after a comma or after a fronted phrase) and the next beat position holds only an unstressed function word. Examples of inversion: c002 *Not*, c007 *black*, c008 *so*, c011 *Lo*, c013 *Love*, c019 *Red*. It also keeps its stress when it is phrase-final with no stressed beat beside it: c089 *league* (twice), c091 *Death*, c094 *knew*, c098 *bare*, c099 *air*, c100 *there*.
2. **Phrase boundaries.** Commas, full stops, dashes and a fronted adverbial phrase (c007) count as boundaries. A subject and its verb don't, so c016 *sat* and c068 *spread* are demoted next to the stressed beat before them. In c085, *Far* follows a full stop but is demoted, because its own phrase has a stressed beat on *down* right beside it.
3. **Line edges count as x for promotion.** A function word on the first beat of a trochaic or dactylic line, followed by x, is promoted: c026 *O'er*, c027 *From*, c029 *That*, c033 *He*, c036 *That*, c038 *And*, c041 *And*, c048 *But*, c050 *But*, c076 *THIS*, c079 *IN*, c085 *IT*, c088 *IN*, c093 *Was*. A function word on the last beat, after x, is promoted: c008 *art*, c013 *is*, c019 *she*. c034 *As* is not promoted, because *war* follows it with primary stress.
4. **Interjections and particles** (not listed in rules 3–4). *O* (c003, c010, c032) and the urging *now* in c056 are unstressed particles. *Lo* (c011), *No* (c006) and *Ah* (c040) are stressed interjections. The alternates on c003 and c006 cover the other classification. c010 has no alternate. Neither labeller offered one, and stressing *O!* there would give the spondee *O! CALL* rather than an inversion.

## Consistency checks
**No agreed scan needed a change.** Every check below passed on the 94 agreed lines and on the six reconciled scans. The only fixes concerned alternates.

| Check | Result |
|---|---|
| Promotion of function words on beats (rule 3) | Every function word marked `/` is on a beat between two x syllables or line edges. Every function word on such a beat is marked `/`. Pass. |
| Demotion of content words (rule 4) | Every content monosyllable marked x off the beat has a stressed beat beside it in its own phrase. Every content monosyllable marked `/` off the beat fits reading 1 above. Pass. |
| Polysyllables (rule 2) | Unstressed syllables on a beat stay x: c001 *poverty*, c008 *tyrannous*, c014/c024 *Mariner*, c028 *jealousy*, c042 *Presently*, and *-to* of *into* in c018, c037, c043, c044. A secondary stress on a beat is `/`: c010 *justify*, c016 *Wedding-Guest*, c034 *war-parties*, c035 *Minnehaha*, c042 *hesitating*, c082/c084 *Grand-Pré*. A secondary stress off the beat is x: c011 *housewife*, c030 *wigwam*, c031 *falsehoods*, c032 *Birch-tree*, c038 *war-cry*, c039 *midnight*, c057 *hurricane*, c075 *Gentile*, c086 *o'ershadowed*, c088 *Delaware's*. Disyllabic prepositions keep their lexical primary: *before*, *behind*, *upon*, *within* as x/ and *into* as /x. Pass. |
| Elision (rule 5) | Syllables marked in the text are always merged: *ne'er*, *O'er*, *o'ershadowed*, *dismay'd*, *Flash'd*, *turn'd*, *tho'*, *Twas*. Merged where the meter needs it: *wondering* as 2 (c043) and *Assyrian* as 3 (c064). Kept full where the meter takes them: *Acadian* 4 (c079), *laboring* 3 (c081), *murmuring* 3 (c076), *heaven* 2 (c077), *MANY a* 3 (c084). *-ed* is silent except in *distorted* (c072). Pass, with one note below. |
| Extra syllables (rule 6) | Headless anapestic lines are scanned as read: c052, c053, c054, c056, c058, c060, c061, c063, c070, c072. So are feminine endings (c053, c056, c060), anapestic openings (c015, c025, c021 alt) and the dactyl substitution in c026 *precipice*. Pass. |
| Format (rules 7–8) | One group per word. Words are split on spaces and em/en dashes, with outer punctuation stripped. Pass (verified by script, below). |

**Elision note (c043 vs c045, c046):** in the Raven, c043 is scanned with *wond'ring* (2 syllables), but c045 *many a* and c046 *ebony* are scanned with 3 syllables each, giving 17-syllable lines with a dactyl substitution. This is not treated as an inconsistency. Rule 5 lets the meter elide, and rule 6 scans substitutions as read. Both labellers independently heard *wond'ring* as the normal spoken form and *many a* and *ebony* as trisyllables. The elided forms of c045 and c046 are declared as alternates, so either reading scores. In c045's alternate, the merged syllable of *many a* is counted with *a* (*many* = `/`, *a* = `x`), because every word needs its own group.

### Consistency fixes (each one logged)
| # | Lines | Fix | Reason |
|---|---|---|---|
| 1 | c018, c037, c043, c044 | A's alternates reading *into* as in-TO were dropped | Rule 2 keeps a polysyllable's primary stress (*IN-to*) even off the beat; that's how an inversion shows. Both scans and every other disyllabic preposition in the set follow it. |
| 2 | c027 | A's alternate `x x / / x x /x` (*from the GREAT BEAR*) was dropped | It leaves the line-initial function word *From* unpromoted on the first beat, though it is followed by x. That goes against rule 3 as applied in every trochaic line (reading 3 above). |
| 3 | c002 | B's alternate `/ / x / x / x/x /` was not kept | It stresses *mine* with no promotion (rule 3). The line's one alternate went to the other standard reading. |
| 4 | c007 | B's alternate `x / x / x / x /x /` was not kept | It demotes the clause-initial *black* before the function word *was*, against the inversion practice (reading 1). |

### Alternates not kept for other reasons
| Lines | Alternate (labeller) | Reason |
|---|---|---|
| c008 | `x / x /xx x / x /`, *so* demoted (B) | Both labellers scanned the inversion after the caesura (*SO as thou ART*). *so AS thou ART* isn't a natural performance. |
| c011 | `x / x /x /x / x /`, *Lo* demoted (B) | *lo AS a CAREful* isn't a natural performance. |
| c013 | `x / x / x / x /x /`, *Love* demoted (B) | *love IS too YOUNG* isn't a natural performance. |

On the six disagreement lines, the labellers' own alternates are replaced by the losing scan (see the disagreements table).

## Final alternates: 13 lines (the limit is 15)
| id | Alternate | Source | Kind |
|---|---|---|---|
| c002 | `x / x / x / x/x /` | B's scan (A's alternate) | demotion of *Not* |
| c003 | `/ x x / x / x /x /` | B's scan (A's alternate) | *O!* stressed |
| c006 | `x / x / x / x / x /` | B's scan (A's alternate) | demotion of *No* |
| c007 | `x x / / / x x /x /` | B's scan (A's alternate) | pyrrhic + spondee |
| c021 | `x x / /x /` | B's scan (A's alternate) | anapestic opening |
| c034 | `/ x/x / x/x` | A and B, identical | phrasal *war-PARties* |
| c045 | `/x / x / x /x / x / x / x /x` | B | *many a* elided |
| c046 | `/ x /x / x/x / x /x /x /x` | B | *ebony* elided |
| c048 | `/ x /x /x /x / x /x / / /x` | B | *spoke* stressed |
| c054 | `x / x x / x x //x /` | A and B, identical | lexical *new-FALL-en* |
| c064 | `x x/xx x / x x / x x /` | B | *Assyrian* 4 syllables |
| c083 | `/ x x / x /x x / x / x x / /` | A | final spondee *FIFTH DAY* |
| c089 | `/ x x / x x` | B's scan (A's alternate) | pure dactyls |

## Verification (run on the written scans.tsv)
A `python3 -I` check script (kept outside the repo) tested these. *(Correction 2026-12-03: Python broke the project's Swift-only rule. The same checks were re-run with awk on 2026-12-03, and all pass: header, 100 rows in order, 9 columns, columns 2–6 match test-lines.tsv, only / and x, groups = words for every scan and alternate, 13 alternates, no CR.)*
- Header is exactly `id family work meter_given line window scan alternate notes`. **Pass.**
- 100 data rows, IDs c001–c100 in order, 9 tab-separated columns each. **Pass.**
- Columns 2–6 are identical to family, work, meter_given, line and window in test-lines.tsv for every row. **Pass.**
- For every scan and every alternate, the number of groups equals the number of words (split on spaces and em/en dashes, with outer punctuation and quotes stripped, per rule 7). **Pass, 0 mismatches.**
- Scans and alternates contain only `/` and `x` in single-space-separated groups. **Pass.**
- Alternates: **13** (at most 15). **Pass.**
- On the 94 agreed lines, the gold scan equals both A's scan and B's scan (asserted while building). **Pass.**
