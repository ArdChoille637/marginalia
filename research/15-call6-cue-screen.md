# Call 6 rule-cued candidate screen — 2026-11-27

**Question** (from [research/14](14-call6-pair-test.md)): Gemma caught only 1 of 4 real fallacies because it never *proposed* the others. Can simple phrase rules pick the spans ("every honest man", "must be … or") and let the judge decide? This is the same "rules pick the span" design that line editing uses.

**Your answer to the go-ahead:** "Yes, try the screen."

## How it works
1. **Cue rules** (Swift regex, frozen before I collected the fresh cases) find a phrase. The span is widened to the nearest `. ! ? ; :`, so it's always your exact words and C1 holds by construction.
2. Each cue proposes one or two fallacy types from your closed taxonomy.
3. The **same second-pass judge** as Call 6 (difference-first: "what the words do", then yes/no/unclear) checks each type in turn. The first "yes" is shown, at most one flag per span.
4. The screen runs **alongside** Call 6, not instead of it. What you'd see is the union.

| Cue | Example phrases | Proposes |
|---|---|---|
| must be … or | "must be either prudence or cowardice" | false-dilemma |
| either … or | "either from a hope … or an apprehension" | false-dilemma (**dropped in v2**, see below) |
| binary phrase | "one side or the other", "in a lump", "no third course" | false-dilemma |
| every honest man | every/all/no + honest/sensible/thinking/reasonable/good… + man/men/mind/citizen… | no-true-scotsman, bandwagon |
| everyone knows | "everybody knows", "universally acknowledged", "no one denies" | bandwagon |
| every \<Group\> is | "Every Tory is" (capitalised group name) | hasty-generalization |
| ends in | "will end in", "must terminate in", "tendency to", "the first step to" | slippery-slope |
| epithet | "is a coward", "are impostors", "is a traitor" | ad-hominem |

Harness: `promptprobe <model> c6 screen [all|fresh] [judge2] [cues2]`, plus `sweep=<book.txt>` to screen a whole book. Model: **Gemma 4 E4B** throughout (Call 6's model).

## Test sets
- **The 11 from research/13–14:** 4 must flag, 6 must not, 1 either way.
- **14 fresh held-out PD passages**, none in any example: 6 must flag, 5 must not, 3 either way. They come from *The American Crisis*, *The Age of Reason*, Burke, the Federalist and Mill. Two are **no-cue** cases, included to show what rules can't reach:
  - Paine's "exit from the moral world": an ad hominem with no insult word.
  - Mill's "the only freedom which deserves the name".
- In total that's **10 must flag and 11 must not**. The labels are my judgment.
- **Unseen sweeps:** every paragraph of the whole *Federalist Papers* (1,279), *The Age of Reason* (830) and *On Liberty* (134). They have no labels in advance; I labelled each shown flag afterwards.

⚠️ **Bias to know about:** I found most fresh must-flag passages by searching the books with phrases like the cues. So the fresh set tests **the judge on cued spans**, not real-world recall. Recall on your own writing needs the gold set.

## Results

| Pipeline (all Gemma) | Real fallacies caught (of 10) | Clean left clean (of 11) | Flags on unseen books |
|---|---|---|---|
| Call 6 alone | 3 | **11** | — |
| + screen v1 (judge as before, all cues) | 4 | 10 | — |
| + screen, **judge2** (all cues) | **7** | 10 | Mill alone: 12 flags, 11 of them false "either … or" dilemmas |
| + screen, judge2, **cues2** (no bare "either … or") | **7** | 10 | 13 flags: **3 plausible, 2 borderline, 8 false** |
| **Recommended: judge2 + "people" cues only** (see below) | 6 (7 counting a correct flag shown next to an extra one) | **11** | 5 flags: **3 plausible, 2 borderline, 0 false** |

"Caught" is strict: every fallacy name shown must be on the acceptable list for that passage.

The last row isn't a separate run. Decoding is greedy and every judge call is independent, so dropping cues just removes their lines from the cues2 logs. The result is exact.

### What judge2 changed (two generic edits)
1. **Bandwagon's table definition now names its common form:** "argues something is true or right because many, or all 'honest' or 'sensible' people, believe it, implying that anyone who disagrees is not honest or sensible."
   - With the old definition ("because many believe it"), the judge described Burke's line as "assumes universal agreement among decent people" and still answered **no**. That's the same contradiction Qwen showed in research/14.
   - The new definition turned all four "honest/sensible man" must-flags from no to yes.
2. **A reported-speech rule plus 2 new PD examples** (Federalist "reprobation of all honest men" → yes; Federalist "we are told that this fund of corruption…" → no). The rule **didn't work**: Federalist 38's reported "it will end in aristocracy" is still flagged as a slippery slope.

The definitions are the app's own table (VOCABULARY §E), not your Lead Analyst text. **This one is your call:** is "every honest man agrees" a bandwagon in your taxonomy? If not, the app would need a separate entry such as "appeal to the virtuous", and your taxonomy is closed.

### The unseen sweeps: which cues earn their place

| Cue family | Unseen flags shown | My labels |
|---|---|---|
| bare either … or (Mill only) | 11 | 11 false: "it either prevails … or its progress stops" and similar ordinary alternatives |
| must be … or / binary phrase | 4 | 4 false: Federalist case analyses ("Either this must be the case, or the local courts must be excluded…") |
| ends in / tendency to | 4 | 4 false: argued causal claims (Mill on state education, Hamilton on war, Paine on "a tendency to instruct its professors") |
| every honest man | 3 | 2 plausible ("all considerate men will be sensible…", "conceded by all reasonable men"), 1 borderline |
| epithet | 2 | 1 plausible (Paine: "it is the fool only … that would live as if there were no God"), 1 borderline (sarcasm) |

Paragraphs that overlap the test set aren't counted above. One of them was a false flag in the sweep, though: "any reasonable man can require" passed in the test, where it stood alone, but was flagged inside its full Federalist paragraph. That's the "people" cue, so the recommended setup isn't completely clean.

**The pattern:** when a cue proposes *false-dilemma* or *slippery-slope*, Gemma's judge almost always says yes. It can't tell a forced choice from an honest case analysis, or a slope from an argued cause. When a cue proposes a fallacy about **people** (bandwagon, no true Scotsman, ad hominem, hasty generalisation about a group), the judge's yeses mostly hold up.

## Verdict
- **The screen fixes the blind spot research/14 found.** All four "every honest/sensible man" must-flags are now caught. Call 6 alone caught none of them.
- **Keep only the "people" cues:** every honest man, everyone knows, every \<Group\> is, epithet.
  - Test set: **6–7 of 10 caught** (from 3) and **11 of 11 clean**.
  - Unseen books: about 5 flags across 2,243 paragraphs, none clearly false.
- **Drop the dilemma and slope cues.** On unseen text they produced 19 false flags and no true ones. That leaves false dilemmas and slippery slopes to Call 6 alone, which hasn't shown either in any test so far. **That gap stays open.**
- Still missed, and needing something other than rules:
  - "Whig or Tory in a lump". The judge reads it as "insists on rigid adherence", which is arguably fair, since Paine is defining party loyalty.
  - "every thinking man's heart must fail him".
  - "prudence or cowardice", once the dilemma cue is dropped.

## Caveats
- **Small and self-labelled:** 10 must-flag and 11 must-not, all labels mine. The sweep labels are mine too. Treat this as direction, not accuracy.
- **Rules tuned on seen data:** judge2 and cues2 were revised after looking at failures, then re-scored on the same 25 passages. The unseen sweeps (Federalist and *Age of Reason* for cues2; all three books for the recommendation) are the honest check, and they argue for fewer cues, not more.
- **Fresh-case bias:** most fresh must-flags were found with cue-like searches (see ⚠️ above).
- **Judge context matters:** the same span can get a different verdict with a longer paragraph around it. Whether that holds for app-sized inputs (paragraph plus previous paragraph) is untested.
- **Archaic register:** all PD text is 18th–19th century. Modern essays use other phrases ("any reasonable person", "everyone agrees", "only an idiot would"). The cue list needs your gold set before it's trusted.

Logs (all in [probes/prompt-test/](probes/prompt-test/)):
- `run-c6-screen-v1.md`, `run-c6-screen-judge2.md`, `run-c6-screen-judge2-cues2.md`
- `sweep-mill-cues1.md`, `sweep-mill-cues2.md`, `sweep-federalist-cues2.md`, `sweep-age-of-reason-cues2.md`

## Addendum, 2026-11-27: `hedged-consensus` gets its own entry

**Your decision:** "Own entry." You explained that *"every honest man agrees" is meant to define consensus from a hedging with "honest."* In other words, it claims agreement, but the qualifier excludes anyone who disagrees, so the consensus can't be checked.

**Changes:**
- Tier 2 gains **`hedged-consensus`** (threshold 0.6). Definition (CC0): *"claims a consensus but hedges it with a qualifier such as honest, sensible or thinking, so anyone who disagrees is excluded by definition and the consensus cannot be checked."*
- `bandwagon` goes back to its plain definition.
- The "every honest man" cue now proposes only `hedged-consensus`. The judge example ("reprobation of all honest men") is relabelled to it.
- Only the "people" cues are kept: every honest man, everyone knows, every \<Group\> is, epithet.

Harness: `promptprobe <model> c6 screen all judge2 cues3 virtue`.

| | Real fallacies caught (of 10) | Clean left clean (of 11) | Flags on unseen books |
|---|---|---|---|
| Earlier recommendation (bandwagon widened) | 6–7 | 11 | 5: 3 plausible, 2 borderline, 0 false (+1 false on a test-overlap paragraph) |
| **`hedged-consensus`, people cues** | **7** | **11** | **6: 3 plausible, 3 borderline, 0 false** |

**What changed:**
- **New catch:** Paine, "every thinking man's heart must fail him". The judge's description was "claims that any reasonable person would agree" → yes. No earlier version caught it.
- **New false flags gone:** "any reasonable man can require" in the full Federalist paragraph is no longer flagged.
- **Unseen flags:** all of them are hedged-consensus or epithet.
  - Plausible: "all considerate men will be sensible…", "conceded by all reasonable men", and Paine's "it is the fool only…".
  - Borderline:
    - Hamilton's imagined reader ("all sincere lovers of their country"), which is a voice the author puts on;
    - Mill's "No reasonable person can doubt…", which Mill then argues for;
    - Paine's sarcastic "cowardice to disturb the repose of the little ones".
- **Still missed:** "Whig or Tory in a lump" and "prudence or cowardice", both false dilemmas. They're left to Call 6, which hasn't caught a false dilemma yet.
- Strict scoring still counts "coward and traitor" as a miss. The right flag (ad hominem) is shown, but Call 6 adds an extra appeal-to-emotion.

Logs: `run-c6-screen-hedged-consensus.md`, `sweep-{federalist,age-of-reason,mill}-hedged-consensus.md`.
