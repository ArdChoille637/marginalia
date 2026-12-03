# Scansion probe (P2): beat patterns and meter family — 2026-12-02

**Question:** does `MarginaliaKit/Scansion.swift` (CMUdict stress from `Pronounce.swift`, our own Swift version of Kiparsky & Hanson's constraints, and monosyllable rules using Apple's `NLTagger`) scan public-domain verse the way a careful reader does, well enough to drive the beat view?

**Your go-ahead (2026-12-02):** "Yes, start Phase C". Bars are the stricter set (DECISIONS.md). No AI models in the app: rules, CMUdict and `NLTagger` only.

**Status:** line rule, conventions and bars written and committed **before** any labels, code or run. Results go below the line.

## Source
Project Gutenberg, from Michael's local Kiwix copy: `/Volumes/ExtSSD/ProjGuten/gutenberg_en_all_2025-11.zim`, read with [probes/zim/zimprobe.swift](probes/zim/zimprobe.swift). All eight works are pre-1930 and their authors died long before 1955. Only the verse lines are copied; no Gutenberg header, licence or branding.

## The 100 test lines (chosen by rule, not by hand)
Lines are counted as printed verse lines. Titles, section numbers, prose glosses and blank lines don't count. Stanzas are verse paragraphs separated by blank lines.

| Family | Work (PG id) | Meter given to the scanner | Lines |
|---|---|---|---|
| **Iambic** | Shakespeare, *Sonnets* (1041) | iambic pentameter | Line 1 of sonnets 103, 107, 111, 115, 119, 123, 127, 131, 135, 139, 143, 147, 151 (13) |
| | Coleridge, *The Rime of the Ancient Mariner* (151) | common metre: iambic 4 (odd lines) / 3 (even lines) | Lines 1 and 2 of stanzas 1, 5, 9, 13, 17, 21 of Part the First (12) |
| **Trochaic** | Longfellow, *The Song of Hiawatha* (19) | trochaic tetrameter | Line 10 of sections I–XIII (the Introduction doesn't count) (13) |
| | Poe, *The Raven* (55749) | trochaic octameter | Line 1 of stanzas 1–12 (12) |
| **Anapestic** | Moore, *A Visit from St. Nicholas* (17135) | anapestic tetrameter | Lines 1, 5, 9, 13, 17, 21, 25, 29, 33, 37, 41, 45, 49 of the poem (13) |
| | Byron, "The Destruction of Sennacherib", *Works* Vol. 3 (21811) | anapestic tetrameter | Lines 1 and 3 of stanzas I–VI (12) |
| **Dactylic** | Longfellow, *Evangeline* (2039) | dactylic hexameter | Line 1 of the Prelude and of sections I–V of Part the First and I–V of Part the Second, plus lines 11 and 21 of the Prelude (13) |
| | Tennyson, "The Charge of the Light Brigade", *Beauties of Tennyson* (23597) | dactylic dimeter | Lines 1–3 of stanzas I–IV (12) |

**Development lines** (the code may be tuned only on these, never on test lines): Sonnets 1–100; *Ancient Mariner* Parts the Second to Seventh; *Hiawatha* Introduction and sections XIV onward; *The Raven* stanzas 13–18; *Evangeline* lines other than the 13 above; *Charge* stanzas V–VI; and any other public-domain verse not among the eight works.

## Hand-scan conventions (fixed before the run; labellers and code both follow them)
A scan marks each syllable as read aloud in a natural performance that respects the meter.
1. **Two marks only:** `/` beat (stressed in performance), `x` off-beat. No half stress.
2. **Polysyllables:** the primary-stressed syllable is always `/`, even where it lands off the meter's pattern (that's how an inversion shows). A secondary-stressed syllable is `/` only on a beat position. Other syllables are `x`.
3. **Function-word monosyllables** (articles, prepositions, conjunctions, pronouns, auxiliaries, *to*, *of*): `x`, except on a beat position between two `x` syllables (promotion), where they are `/`.
4. **Content-word monosyllables** (nouns, main verbs, adjectives, adverbs): `/`, except on an off-beat position directly next to a beat in the same phrase, where they are `x` (demotion). A content monosyllable ends up `/` off the beat only when the line can't be read otherwise.
5. **Elision:** a syllable merges or drops where the text marks it (*heav'n*, *o'er*, *dismay'd*, *th'*), or where the meter needs it and standard practice allows it (*every* as 2, *heaven* as 1, *-ed* silent unless spelled *-èd* or the meter needs it). Merged syllables count once.
6. **Extra syllables:** a feminine (extra unstressed) ending, a headless or catalectic line and anapestic substitutions are scanned as read; they aren't forced into the template.
7. **Words:** a line is split on spaces and on em and en dashes. Leading and trailing punctuation and quotation marks are stripped. Internal apostrophes and hyphens stay inside the word.
8. **Format:** one group of marks per word, in order, separated by single spaces, e.g. `x / x/ x / x /x /` for "Shall I compare thee to a summer's day". The number of groups equals the number of words.
9. **Alternates:** where two readings are both standard (a spondee or a demotion, say), the reconciled gold list may give one alternate full scan. At most 15 of the 100 lines may have one, declared before the run.

## Meter family (what the app may say about a line)
- Given no meter, the scanner names the line's family (iambic, trochaic, anapestic or dactylic) and foot count, or says **unclear** when two families fit about equally. Common metre counts as iambic.
- **Stanza window:** the test line plus up to 3 neighbouring lines from the same stanza or passage, as listed in the test file. That's the realistic case, since the app scans the selection.

## The bars (stricter, Michael 2026-12-02)
| Test | Bar |
|---|---|
| **Beat agreement:** the scan with the work's meter given, compared word by word with the hand scan (or its declared alternate). Any group differing, including a syllable-count difference, is a miss. A line with a word the scanner reports as unknown is a miss | **≥90% (at least 90 of 100 lines)** |
| **No wrong family, single line:** family named with no meter given | **0 lines** named as a different family |
| **Coverage, single line:** so that "unclear" can't be used to dodge the bar above | a definite family on **≥80 of 100** lines |
| **No wrong family, stanza window** | **100 of 100** windows named as the right family |

Foot counts, per-family results and timing are reported without bars.

**How this measures the brief's bar:** the brief says "≥85% line-level agreement (now ≥90%) … no line misread as a different meter family". Beat agreement is the line-level agreement. "No line misread" is measured three ways: single line, coverage, and stanza window. The coverage bar is my addition, so that "unclear" can't be used to pass. Michael can change any of this.

**Rules for the run:**
- The test lines are extracted by rule (above) before labelling. Each line is scanned twice, independently, by labellers who see neither the code nor its output nor each other's scans. Disagreements are settled before the run, with reasons written down.
- The code is tuned only on development lines, and **frozen at a commit before scoring**. That hash is recorded here.
- The frozen run is **the** result. A fix after scoring gets a separate re-run marked "tuned on the probe set".
- The labels are by Claude, not a human prosodist. Scansion is partly a matter of judgement, and published scansions of the same line disagree. Both limits are stated with the verdict.

---

## Results
(Filled in after the run.)
