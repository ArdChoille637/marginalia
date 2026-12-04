# research/27 overlap re-check of the picked passages (labeller A, acting as extractor) — 2026-12-04

**Blind material. Keep out of the repo until the freeze.**

**Question:** does any line of the 120 picked passages appear anywhere this project has touched?

**Answer:** No, after one replacement. The first run found **1 whole-line hit** (a 3-word line, "In the mountains,", in one reserve stanza). That stanza was ruled out and replaced by the next stanza of the same poem. The final run found **0 whole-line hits** in all 120 passages (1,449 lines). 18 lines share one or two 5-word runs with other texts (stock phrases, listed below). None is a quotation.

## How
- **Same tool as the planner:** `overlap/overlap.awk` (SHA-256 `6aeee68c72773b6d71873fae89d0b48b65eb73143d92e691c24da37e18647d43`, unchanged). Plain awk.
- **Search text rebuilt today** with `overlap/build-corpus.sh` into `recheck-A/` (outside the repo): 1,756 sources (the planner's had 1,730; the extra 26 are files and git objects added since). `recheck-A/corpus.txt` SHA-256 `c54e847d5261c13b526486a299c555a5397531d9bcee0ba7b62c069d3d1ff21b`.
  - It covers every text object git has stored for the repo (all branches, all history, unreachable objects too), the working files of the other three worktrees and the ExtSSD clone (**read only**, nothing run or changed there), all of `pdtext/`, `scansion2-test/`, `reviews/`, `zimtext/`, and the notes and sources of `promptprobe/` and `demo/`.
- **Input:** every line of every picked passage, exactly as written to `passages.tsv` (`recheck-A/picked-lines` came from `recheck-A/ordered.tsv`).
- **Rule:** a line of 5+ words is cut into 5-word runs; a line of 3–4 words is kept whole. A **whole-line hit** means every run of the line is found in the search text. Any whole-line hit rules out its stanza (candidates.md rule 2).
- **Eligibility before picking** also used the planner's `overlap/hits.tsv` (plus the 94b8f45 addendum line): no picked stanza contains a line the planner marked as a whole-line hit.

## Run 1 (1,456 lines, 120 passages)
- **1 whole-line hit:** reserve work R-A1, stanza 2, line 4: "In the mountains," (3 words). Found inside a longer line of `research/probes/scansion-dev/dev-lines.tsv` (git object `702c7f62b9`). A chance phrase, but the rule is strict.
  - The planner's line list did not include the reserve works' ranges, so I also checked the whole R-A1 poem (131 lines). Only that line is a whole-line hit; one other line (stanza 7, not picked) has 1 of 6 runs found.
  - **Action:** stanza 2 ruled out. Replaced by stanza 3 of the same poem (candidates.md rule 4: the next eligible stanza after it that hasn't been picked or tried).
- 18 partial hits (the same 18 as in run 2).

## Run 2, final (1,449 lines, 120 passages)
- **Whole-line hits: 0.**
- **Partial hits (some 5-word runs found, not all): 18 lines.** Each was read. All are stock phrases ("by the shore of the salt sea water", "the end of a", "the relation between men and women"), not quotations.

| Passage | Line | Runs found | Found first in | Line |
|---|---|---|---|---|
| p096 | 9 | 1/8 | pdtext/henry-david-thoreau_essays.txt | With his back to the field, and his feet to the foe! |
| p009 | 12 | 1/5 | pdtext/zim-verse/evangeline.txt | A home and a country remain not to me. |
| p001 | 10 | 1/3 | pdtext/zim-verse-dev/kingsley-andromeda.txt | In the realms of the boreal pole. |
| p084 | 4 | 1/5 | git:29a12f2e7c:reports/Local | And we passed to the end of a vista, |
| p095 | 26 | 1/7 | pdtext/zim-verse2/snark.txt | Labour, and labour alone, can add to the beauty of women, |
| p095 | 36 | 2/6 | pdtext/john-stuart-mill_the-subjection-of-women.txt | Never I properly felt the relation between men and women, |
| p034 | 4 | 1/9 | pdtext/zim-verse2/miles-standish.txt | Who are these that walk by the shore of the salt sea water? |
| p034 | 5 | 1/9 | pdtext/thomas-paine_the-age-of-reason.txt | Here in the dusky eve, on the road by the salt sea water? |
| p034 | 29 | 1/10 | pdtext/zim-verse2/miles-standish.txt | So on the road they walk by the shore of the salt sea water, |
| p102 | 7 | 1/7 | pdtext/henry-david-thoreau_essays.txt | Shall not devotion atone for the absence of knowledge? and fervour |
| p098 | 12 | 1/8 | pdtext/henry-david-thoreau_essays.txt | Sooner far by the side of the d——d and dirty plebeians. |
| p103 | 7 | 1/10 | pdtext/zim-verse2/miles-standish.txt | Stood in her holiday dress in the fields, and the wind and the brooklet |
| p103 | 23 | 1/9 | pdtext/edmund-burke_reflections-on-the-revolution-in-france.txt | Should at the foot of the altar renew the vows of their baptism. |
| p069 | 4 | 1/10 | pdtext/zim-verse/byron3.txt | Fell like the dew of the morning, like manna on those in the desert. |
| p069 | 17 | 1/8 | pdtext/henry-david-thoreau_essays.txt | Friendly the Teacher stood, like an angel of light there among them. |
| p051 | 1 | 1/8 | pdtext/zim-verse2/miles-standish.txt | "This is the faith of the Fathers, the faith the Apostles delivered, |
| p018 | 37 | 1/9 | pdtext/zim-verse2/miles-standish.txt | Thinks of the land of his fathers, where blossomed more freshly the flowerets, |
| p046 | 4 | 1/15 | pdtext/henry-david-thoreau_essays.txt | In the nick of time I come, plunge in the fight, loudly shout in the rush of successful charge, |

## Files (all in `recheck-A/`, outside the repo)
- `corpus.txt`, `blobs.txt`, `blobpaths.txt`, `files-extra.txt`, `build.log`: the rebuilt search text and its source lists.
- `recheck-hits.tsv` (final run; SHA-256 `4254a5dc47ce5f601503813642b51f8d2b1500c465cdbf0fdda1d359a3fc40e2`), `recheck-summary.txt`.
- `whole.tsv`: the planner's whole-line hits (from `overlap/hits.tsv` and the 94b8f45 addendum), as used for eligibility.
- The extraction scripts (`stz.awk`, `pick.awk`, `extract.awk`, `gen.sh`, `works.tsv`) and their outputs (`picks.tsv`, `ordered.tsv`, `cleanup.log`). See `extraction-log-A.md`.
