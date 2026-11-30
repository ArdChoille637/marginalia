# Dilemma judge limited to choices about people — 2026-11-29

**Question** (from [research/16](16-dilemma-judge.md)): every true false dilemma there was a choice about **people** (rogues or fools, Whig or Tory, prudence or cowardice, take a side). Every false one was about **institutions** (courts, property, garrisons). Does making the judge say which kind it is, and showing only the people kind, fix precision on text it hasn't seen?

**Your go-ahead:** "Yes, try it."

## What changed (`dj2`)
- A new field, **`about_people`**, comes right after `options`:
  - "yes" if the options are kinds of people, their motives, loyalties, or the sides a person must take;
  - "no" if they are policies, institutions, procedures, mechanisms, or events.
- **Swift adds it to the rule.** A flag shows only if verdict = yes **and** `about_people` = yes **and** `left_out` ≠ none **and** `pushes` = yes.
- Same three PD examples as research/16, now with the new field (rogues or fools: yes; two methods: no; garrisons: no).

**Fresh books** for an honest check. None of them had been read by any run before. All pass the PD filter (published ≤1930, author died ≤1955):

| Book | Paragraphs |
|---|---|
| Paine, *Essays* (includes *Common Sense*) | 464 |
| Wollstonecraft, *A Vindication of the Rights of Woman* | 743 |
| Mill, *The Subjection of Women* | 90 |
| Thoreau, *Essays* | 1,529 |

## Results

### Test set (25 passages, seen)
No change: **9/10 caught, 11/11 clean**. The rule still blocks the "exit from the moral world" misfire.

### Books from research/16 (seen, so these motivated the idea)
All five institutional false alarms are **gone**, as are both full-paragraph misfires:
- the Federalist "no third course" and "local courts";
- Burke "masses of accumulation" and "rival follies";
- Burke "accountable" and "exit from the moral world".

*American Crisis* keeps its one plausible new flag: "men must now take one side or the other". This was expected, since these were the very cases the idea came from.

### The four fresh books: the check that counts

| | Dilemma flags | My labels |
|---|---|---|
| research/16 judge | 2 (Wollstonecraft) | 2 false |
| **people-only judge** | **4** (Wollstonecraft) | **4 false** |

All four are Wollstonecraft arguing by cause and consequence. The model marked every one `about_people: yes`, because the sentences mention women and men:
- "There must be more equality established in society, or morality will never gain ground";
- "Public spirit must be nurtured by private virtue, or it will resemble the factitious sentiment…";
- "If women are by nature inferior to men, their virtues must be the same in quality, if not in degree, or virtue is a relative idea". This is a deliberate reductio, not a false choice;
- "it must be the purchase either of sweat or of blood".

The other three books gave no dilemma flags under either judge.

**So the people field doesn't discriminate.** The model answers "yes" whenever people appear in the sentence, not only when the *options* are kinds of people. On fresh text it made things slightly worse. The clean-up on the research/16 books came from the prompt change nudging the verdict there, not from a rule that generalises.

### Bonus: the "people" cues on fresh text
The same sweeps also tested the adopted people cues (research/15) on new books. That's the first fresh check since they were chosen:

| Flag | My label |
|---|---|
| Paine, *Common Sense*: "…sufficient to make every reasonable person easy and happy on that head" (hedged-consensus) | plausible |
| Thoreau: "No intelligent man will ever be convinced that he was any creature of yours" (hedged-consensus) | plausible |
| Thoreau: "he is a fool made conspicuous by a painted coat" (ad-hominem) | borderline: polemic, rule 3 |
| Paine: "the custom of all Courts is against us" (hasty-generalization) | false: a factual claim about royal courts |
| Mill, *Subjection*: "if he is a fool, she thinks…" (ad-hominem) | false: Mill describing a husband, not attacking anyone |
| Thoreau: "must have impressed every reader" (hedged-consensus) | false: praise, not an argument |

So on fresh text the people cues gave **2 plausible, 1 borderline and 3 false**. Across every unseen sweep so far (research/15 addendum, 16 and 17, test-overlap paragraphs left out), that's **15 flags: 7 plausible, 5 borderline, 3 false**. They're still useful, but "zero false" in research/15 was luck of the books.
- **hedged-consensus** is the strongest cue: 6 plausible, 3 borderline and 1 false, out of 10.
- **epithet** and **every \<Group\> is** produce two of the three false ones. They need a speaker check: is the author calling *someone in the argument* this, or describing a character?

## Verdict
- **The people-only dilemma judge is not adopted.** On fresh text it gave 0 true and 4 false flags.
- **Rule-cued dilemmas are done for this model size.** Two dedicated judges have failed on unseen text. Gemma 4 E4B can't reliably tell a forced choice from an honest disjunction, a reductio, or a cause and consequence.
- **Recommendation for false dilemmas** (your call):
  - **(a) Leave them to Call 6.** It hasn't produced a false-dilemma flag yet, so in practice the app doesn't show them.
  - **(b) Show screen dilemma flags only at the "everything" loudness** (SPEC §3.1), labelled as low-confidence. You'd see the true ones ("Whig or Tory", "take one side") along with the noise, but only when you ask for everything.
- **The people cues stay**, with an honest new number: about half the flags plausible and 1 in 5 wrong on unseen PD text. Possible next steps:
  - a speaker check for epithet and every \<Group\> is;
  - real numbers from your gold set. The PD register is 18th–19th century, and your essays will use other phrases.

## Caveats
- Small, self-labelled, as before.
- Four fresh books gave only 4 dilemma candidates that reached a flag, so "0 of 4" is a small sample. Still, both judges agree there's no signal.
- The people-cue verdicts come from the same run; no rule was changed after seeing them.

Logs ([probes/prompt-test/](probes/prompt-test/)):
- `run-c6-dilemma-judge-people.md`
- `dj2-sweep-*.md` (people-only judge, 7 books)
- `dj1-sweep-*.md` (research/16 judge, 4 fresh books, for comparison)

## Decision, 2026-11-29
**Your choice:** "Leave to Call 6." The screen ships with the people cues only, and has no dilemma cues at any loudness. False dilemmas reach you only when Call 6 itself proposes one and the judge agrees. That has happened 0 times so far, so expect few. Your gold set will show what that costs.
