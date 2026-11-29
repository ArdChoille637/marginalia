# A stricter false-dilemma judge — 2026-11-29

**Question** (from [research/15](15-call6-cue-screen.md)): the plain judge said yes to almost every "must be … or" sentence, so the dilemma cues were dropped. That left false dilemmas uncaught. Can a judge built only for false dilemmas tell a forced choice from an honest list of cases?

**Your go-ahead:** "continue", then "Yes, onto ExtSSD" for rebuilding the kit (see [REBUILD.md](probes/prompt-test/REBUILD.md); the restart wiped the old scratch copy).

## The dilemma judge
A separate prompt and schema, used only when the candidate is `false-dilemma`. The model fills four fields in this order:
1. `options`: the options the words give.
2. `left_out`: one ordinary alternative they rule out, or "none".
3. `pushes`: does the author use the forced choice to push a conclusion or a judgment of people (yes/no)?
4. `verdict`.

**Swift enforces the rule**, rather than trusting the verdict: a flag is shown only if `verdict` = yes **and** `left_out` isn't "none" **and** `pushes` = yes.

Examples, all PD and verbatim:
- yes: Paine's "rogues or fools";
- no: Federalist 10's "two methods";
- no: the Federalist "These garrisons must either be furnished … or by permanent corps", a case analysis. This sentence was never in a test or a sweep label.

Setup: Gemma 4 E4B, with judge2 and `hedged-consensus` as in research/15. Cues: the people cues plus "must be … or" and binary phrases (`cues4`). Bare "either … or" was tested separately (`cues5`, Mill only). Harness: `promptprobe <model> c6 screen all judge2 virtue dj cues4`.

## Results

### The 25 test passages

| | Real fallacies caught (of 10) | Clean left clean (of 11) |
|---|---|---|
| Call 6 alone | 3 | 11 |
| research/15 final (people cues, plain judge) | 7 | 11 |
| **+ dilemma cues with the dilemma judge** | **9** | **11** |

- **Newly caught:** "Whig or Tory in a lump" (left out: "a nuanced or shifting political position") and "prudence or cowardice" (left out: "a combination of both, or some other factor").
- **The Swift rule earned its place.** On "exit from the moral world", the model said "yes" but wrote `left_out: none`, so the rule turned it into a no. Plain verdicts would have shown a wrong flag there.
- The clean dilemma look-alikes stayed clean: Burke "accountable", Mill "every child examined", Burke "direct contribution".

### Unseen books: the honest check

| Book (paragraphs) | Dilemma flags shown | My labels |
|---|---|---|
| *On Liberty* (136), with bare **either … or** | 12 | **12 false**: ordinary alternatives ("formed a Social State, either by a contract or otherwise") |
| Federalist (1,280) | 2 | 2 false: "There is no third course that I can imagine"; "Either this must be the case, or the local courts must be excluded…" (down from 4 false with the plain judge) |
| Burke, *Reflections* (411), never swept before | 2 | 1 false ("rival follies … on the one side or the other"), 1 borderline ("It must be represented … in great masses of accumulation, or it is not rightly protected") |
| *American Crisis* (573), never swept before | 1 | **1 plausible**: "men must now take one side or the other, and abide by the consequences" (it leaves out neutrality) |

Overlap with the test set: the sweeps re-read some test passages inside their **full** paragraphs. Two clean-on-test passages misfired there:
- Burke "accountable" got "left out: they are not accountable", which is nonsense;
- "exit from the moral world" got "left out: a possibility of redemption", which is the wrong fallacy for a real ad hominem.

**In total, on unseen text: 1 plausible, 1 borderline, 3 false.** Counting the two full-paragraph misfires, that's 5 false. Bare either/or adds 12 more false and nothing true.

**The pattern:** the model writes `pushes: yes` on nearly every candidate. The `left_out` field is what does the work, and the model can nearly always imagine *some* alternative ("a middle ground", "a nuanced view"). The true dilemmas are all about **people and allegiance** (rogues or fools, Whig or Tory, prudence or cowardice, take a side). The false ones are about **institutions** (courts, property, garrisons). That's the same split research/15 found: Gemma judges claims about people well and claims about structure poorly.

### Other findings in the same sweeps
- *American Crisis* gave 3 new unseen `hedged-consensus` flags, all plausible or borderline:
  - "every sensible man must feel a conscious shame…";
  - "no man in his senses will advise you to, and all good men would wish to prevent";
  - "The interview ended as every sensible man thought it would", which is borderline because it's a hedged prediction, not an argument.
- Its unseen "Every Tory is a coward" (hasty generalisation) and "coward … traitor" (ad hominem) flags are correct.

## Verdict
- **Not adopted as the default.** On the test set it reaches 9/10 with 11/11 clean. On unseen text, though, only about 1 dilemma flag in 5–7 is right. That's a worse ratio than every other flag type in the screen.
- **Keep bare "either … or" dropped for good.** The dedicated judge doesn't rescue it (12 of 12 false).
- **Next test, if you want it:** restrict dilemma flags to choices **about people**, which is where every true one fell. Add a field such as `about_people: yes/no` with the same Swift rule, and test on a book none of these runs have read. All five books are now "seen" for dilemmas.
- **Alternative:** the app could show dilemma flags only at the **"everything"** loudness setting (SPEC §3.1), never at quiet or normal. You'd still see them when you ask for everything.

## Caveats
- Small and self-labelled, as before. Two of the newly caught test cases were known misses when I designed this judge, so 9/10 is optimistic. The unseen sweeps are the number to trust.
- The same span can get different verdicts with a longer paragraph around it (Burke "accountable"). The app's input, paragraph plus previous paragraph, would be the real setting.
- The texts were re-extracted from Standard Ebooks after the restart, so paragraph counts differ slightly from research/15. The 25-case run reproduced research/15's decisions exactly.

Logs ([probes/prompt-test/](probes/prompt-test/)):
- `run-c6-dilemma-judge.md`
- `sweep-mill-dilemma-judge-cues5.md`
- `sweep-{federalist,burke,american-crisis,age-of-reason}-dilemma-judge.md`
