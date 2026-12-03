# Syllable gold lists: reconciliation log (research/21)

Date: 2026-12-02. Reconciler worked under the blindness rule: no Swift source under `app/`, no marginalia binary, no CMUdict phone strings. CMUdict was used only as a word list (words, not phones) to check membership.

## Inputs

| Role | Dictionary list (200) | Unknown list (50) |
|---|---|---|
| Labeller A (picker) | `syll-dict-pick.tsv` | `syll-unknown-pick.tsv` |
| Labeller B (blind) | `syll-dict-blind.tsv` | `syll-unknown-blind.tsv` |

## Outputs

- `syllables-dict.tsv`: 200 rows, all in CMUdict, 25 rows with an alternate
- `syllables-unknown.tsv`: 50 rows, none in CMUdict, 1 row with an alternate (o'erleaps)

## Rules applied

1. **Main count.** The count comes from the first General American pronunciation in Merriam-Webster.
2. **When an alternate is allowed.** A word gets an alternate only when Merriam-Webster gives another pronunciation with a different count, either after a comma or as an optional schwa syllable written `(-ə)`, and that pronunciation is a common educated General American one.
3. **When an alternate is refused.** A form MW marks "also" is less common. A form heard only in casual speech, and not in MW, does not count.
4. **Cap.** No more than 25 dictionary words may have an alternate.

## Agreement summary

| | Dictionary list | Unknown list |
|---|---|---|
| Rows | 200 | 50 |
| Same word in the same position | 200 | 50 |
| Count disagreements | **0** | **0** |
| Alternate disagreements | **6** | **0** |
| Rows with an alternate, A | 24 | 1 |
| Rows with an alternate, B | 30 | 1 |

B has the 24 alternates A has, plus 6 more. With all 30, the dictionary list would go over the cap of 25. That left room to accept at most one of the six.

## Disagreements and decisions

| # | Word | A (count / alt) | B (count / alt) | Final | Reason |
|---|---|---|---|---|---|
| 1 | magnolia | 3 / none | 3 / 4 | **3 / 4** | MW gives two pronunciations separated by a comma: \mag-ˈnōl-yə, -ˈnō-lē-ə\. The 4-syllable "mag-NO-lee-uh" is very common in General American speech and in song. Of the six, this is the strongest case. It uses the one slot left under the cap, so the dictionary list ends with exactly 25 alternates. |
| 2 | foyer | 2 / none | 2 / 1 | **2 / none** | A's note gave MW as \fȯi-ər\. Both B and the reconciler remember MW's first form as \ˈfȯi(-ə)r\, with an optional schwa. That is the same notation that earned flower and power a 1-syllable alternate, so foyer could qualify the same way. But "flower" sounding like 1-syllable "flour" is widespread in speech and verse. A 1-syllable foyer is not common; people say "FOY-er" or "foy-AY", both 2 syllables. With one slot left, magnolia has the better claim. **If the cap is raised, foyer is the first word to add (alt 1).** |
| 3 | realism | 4 / none | 4 / 3 | **4 / none** | MW gives only the 4-syllable \ˈrē-ə-ˌli-zəm\. The 3-syllable "reel-ism" B noted is casual speech, not a dictionary form, so it fails rule 3. |
| 4 | dahlia | 2 / none | 2 / 3 | **2 / none** | MW's forms \ˈda-lyə, ˈdä-, ˈdā-\ are all 2 syllables (-lia said as "lyə"). MW does not list a 3-syllable "dah-lee-uh", so it fails rule 3. |
| 5 | nostalgia | 3 / none | 3 / 4 | **3 / none** | MW gives \nä-ˈstal-jə, nə-\, with -gia as one syllable "jə". A 4-syllable "-jee-uh" is not a common General American form. B's claim that "MW also -ji-a" does not match the reconciler's memory of the entry. |
| 6 | dual | 2 / none | 2 / 1 | **2 / none** | MW gives \ˈdü-əl also ˈdyü-\, both 2 syllables and written with an explicit syllable break, unlike fuel \ˈfyü(-ə)l\. A 1-syllable "dool" is casual smoothing, not a dictionary form, so it fails rule 3. |

## Unknown list

The labellers agree on all 50 rows, counts and alternates, so no decisions were needed. Every word has a clear pronunciation within ±1 syllable, so none was replaced. The final file is A's file (`syll-unknown-pick.tsv`) unchanged, because A's notes say more about why.

## Observations (not changed, because the labellers agreed)

These are recorded so a later pass can review them. They were not changed: the labellers agreed, and the alternates cap is already full.

- **poem (2 / alt 1).** MW marks the 1-syllable \ˈpōm\ "also", meaning less common. Under rule 3 it is the weakest of the current alternates. To add foyer without raising the cap, drop poem's alternate.
- **supposedly (4 / none).** MW may also list a 3-syllable form, \-ˈpōzd-lē\. The reconciler is not certain. If a system answers 3 here, check this before counting it as an error.

## Verification

All checks below were run after the final files were written.

- **Row counts.** `wc -l` gives 201 lines for `syllables-dict.tsv` (header plus 200 rows) and 51 for `syllables-unknown.tsv` (header plus 50 rows).
- **CMUdict membership.** The word list was built from CMUdict's first column only. Variant markers such as `(2)` were stripped and the words lowercased; the result has 126,052 entries. Checked against it, 0 of the 200 dictionary words are missing and 0 of the 50 unknown words are present.
- **Alternates.** The dictionary list has 25 rows with an alternate, at the cap. The unknown list has 1 (o'erleaps).
