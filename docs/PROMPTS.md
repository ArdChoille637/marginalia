# Engine prompt designs — v0.7 (draft, 2026-11-26)

These are the exact prompts the six model calls will use: `options`, `flag`, `attributes`, `entail`, `same_sense`, and `analyze`. Every example sentence is quoted verbatim from a CC0 Standard Ebooks text that passes the date filter ([research/data/se-pd-filter.tsv](../research/data/se-pd-filter.tsv)). All 31 were string-checked against the source on 2026-11-26 (with non-breaking spaces folded). **None of your writing appears here.**

Basis:
- [SUGGESTION-CONTRACT.md](SUGGESTION-CONTRACT.md) (shapes, V1–V8, C1–C4)
- [HABITS.md](HABITS.md)
- [VOCABULARY.md](VOCABULARY.md)
- DECISIONS 2026-11-26 "rules pick the span, the model only proposes options"
- the guided probe ([research/08](../research/08-mlx-guided-probe.md): few-shot examples with empty answers are mandatory)

## Common settings (all calls)
- **Model:** Qwen3.5-4B 4-bit, chat template, `enable_thinking: false`. A/B: Gemma 4 E4B.
- **Output:** guided JSON (MLXGuidedGeneration), schema below; `freshMatcher()` per call.
- **Sampling:** greedy (temperature 0) for live Review. Overnight and V7 voting use temperature 0.7, k = 5, keep an option only if it shows up in ≥ 3 of the 5 samples.
- **Prompt order** (for prefix-cache reuse once forking works): fixed system text → fixed few-shot examples for this category → variable input last.
- **Size:** each call sends **only the examples for its own category** (2–3), not all of them. The prompt stays ≈ 350–600 tokens.
- **Examples are presented as earlier chat turns** (user/assistant pairs), the format that worked in the probe.

## Findings that changed the design while mining examples
1. **Most rule hits in good PD prose are deliberate.** Dickens' characters stack hedges in dialogue to show nerves, and Dickens repeats "so very high" for emphasis. So the options call gets a **`keep` decision**: the model can turn down a flag the rules raised. At least ⅓ of each category's examples are `keep`.
2. **Dialogue is off by default in fiction.** Rule checks skip text inside quotation marks unless you turn "check dialogue" on. Characters are allowed to talk badly.
3. **H12 (agentless passive) can't be fixed without inventing an actor.** "Efforts have been made…": only you know who made them, and adding an agent breaks V4 (no new entities). So H12 becomes a **`note_only`** decision: the mark and a ≤12-word note about the text, with no options. H1 often ends up note-only too, when the only fix is a rewrite larger than V3 allows.
4. **Allowed vocabulary moves for V5** (no new content lemmas), learned from the examples:
   - plain-word swaps from the H10 list (commence → begin/start);
   - verb forms of nominalizations (inquiry → inquire), via a derivation table;
   - modal swaps (might ↔ could ↔ may).
   
   Each goes on an explicit allow-list per category, never "anything close".
5. **C1 must fold non-breaking spaces.** Standard Ebooks puts U+00A0 after "Mr.", "Mrs.", etc.; two examples failed an exact match until normalized. The same will happen with pasted text from Word and web pages.
6. **H14 and H15 are note-only** (Call 2): a fix would mean composing.

**From the Qwen test (research/10, v0.3):**
7. The model can never extract `none` (absence is almost never stated); `none` is author-set only.
8. The name check is **sentence-level**: the sentence containing the quote must name the character.
9. **Entail is load-bearing**: with `none` removed the model picks wrong concrete values (a cat → `carried=book`), and only entail catches them.
10. H8 options are deletions only. Example notes get copied word for word, so the app drops a note identical to an example's.

**From the Gemma A/B (research/11):**
11. Size and new-word checks don't see meaning. A proposed **V9 "same sense" check** (guided yes/no, ideally by the other model) runs on every option that survives V1–V8. The note field gets `minLength: 3`.

## Call 1 — `options` (rules picked the span; the model proposes fixes)

Used for H1, H4, H5, H6, H8, H9, H10, H11, H12, where a rule or POS check found the span and the category.

**System**
```
You are a line editor's assistant. You do not write. You never add ideas, facts, names, numbers, or new sentences.
You receive one sentence, one marked span inside it, and the pattern a checker found there.
Decide:
- "revise": give 1 to 3 replacements for the marked span only. Each must keep the meaning, use the sentence's own words where possible, and be no longer than the span plus three words.
- "keep": the pattern is doing work here (voice, emphasis, rhythm, a character speaking). Give no options.
- "note_only": the pattern is real but cannot be fixed without adding information only the author has. Give no options.
The note describes the text, never the writer, in 12 words or fewer. No praise, no advice, no "you".
```

**Input (user turn)**
```
Pattern: {category id} {category name}
Sentence: {sentence}
Span: {exact span}
```

**Schema**
```json
{"type":"object","additionalProperties":false,
 "required":["decision","options","note"],
 "properties":{
  "decision":{"enum":["revise","keep","note_only"]},
  "options":{"type":"array","maxItems":3,"items":{"type":"string","maxLength":160}},
  "note":{"type":"string","minLength":3,"maxLength":90}}}
```

The app enforces what the schema can't: options must be empty unless `decision` is revise, and 1–3 when it is. Then V1–V8 run on every option. Rejections are logged.

### Examples by category

Source key:
- James, *The Ambassadors* (1903)
- Dickens, *Bleak House* (1853)
- Eliot, *Middlemarch* (1871)
- Wharton, *The Age of Innocence* (1920)
- Mill, *On Liberty* (1859)
- Paine, *The Age of Reason* (1794)

**H9 stacked hedges**
- *revise* (James). Sentence: "Something might possibly be extracted for the latter from the idea of his success with that lady, whose quick apprehension of what might amuse her had given Strether a free hand."
  - Span: `might possibly be extracted`
  - Answer: `{"decision":"revise","options":["might be extracted","could be extracted"],"note":"Two hedges on one verb; one carries the doubt."}`
- *keep* (Dickens, dialogue; reaches the model only with "check dialogue" on). Sentence: "“Perhaps—er—it may not be worth the form, but it might be a satisfaction to your mind—perhaps you wouldn’t object to admit that, miss?”"
  - Span: `Perhaps—er—it may not be worth`
  - Answer: `{"decision":"keep","options":[],"note":"Hedging is the speaker's manner."}`

**H8 stacked intensifiers**
- *revise* (Dickens). Sentence: "The evening was so very cold and the rooms had such a marshy smell that I must confess it was a little miserable, and Ada was half crying."
  - Span: `so very cold`
  - Answer: `{"decision":"revise","options":["so cold","very cold"],"note":"Two intensifiers on one adjective."}`
- *keep* (Dickens). Sentence: "But I say she is so high, so very high."
  - Span: `so very high`
  - Answer: `{"decision":"keep","options":[],"note":"Deliberate step-up from the first phrase."}`

**H5 empty "there is / there are"**
- *revise* (Eliot). Sentence: "There are comparatively few paintings that I can really enjoy."
  - Span: same as the sentence
  - Answer: `{"decision":"revise","options":["I can really enjoy comparatively few paintings."],"note":"Opening delays the subject, \"I\"."}`
- *keep* (Wharton). Sentence: "There was a silence during which the tick of the monumental ormolu clock on the white marble mantelpiece grew as loud as the boom of a minute-gun."
  - Span: `There was a silence`
  - Answer: `{"decision":"keep","options":[],"note":"The silence itself is the subject."}`

**H4 throat-clearing opener**
- *revise* (Mill). Sentence: "It is necessary to consider separately these two hypotheses, each of which has a distinct branch of the argument corresponding to it."
  - Span: `It is necessary to consider separately these two hypotheses`
  - Answer: `{"decision":"revise","options":["These two hypotheses must be considered separately"],"note":"Main point arrives after an opener."}`
- *keep* (Eliot). Sentence: "It is important to me to have no stain on my birth and connections."
  - Span: `It is important to me`
  - Answer: `{"decision":"keep","options":[],"note":"\"Important to me\" is the claim itself."}`

**H10 needlessly long word**
- *revise* (Dickens). Sentence: "Ada and I, prepared to miss him very much, commenced our quieter career."
  - Span: `commenced`
  - Answer: `{"decision":"revise","options":["began","started"],"note":"Plainer verb, same meaning."}`
- *keep* (Dickens, legal idiom). Sentence: "The term had commenced, and my guardian found an intimation from Mr. Kenge that the cause would come on in two days."
  - Span: `commenced`
  - Answer: `{"decision":"keep","options":[],"note":"Legal idiom: a court term commences."}`
- *keep* (Dickens, character voice in reported speech). Sentence: "…Guppy explaining that he would terminate his little entertainment by standing treat at the play…"
  - Span: `terminate`
  - Answer: `{"decision":"keep","options":[],"note":"Pompous word belongs to Guppy's manner."}`

**H11 nominalization**
- *revise* (Dickens, narration). Sentence: "Upon that, a young man who was in the crowd said he was acquainted with you, and you were a respectable housekeeper, and if I’d call and make the inquiry, he’d appear."
  - Span: `make the inquiry`
  - Answer: `{"decision":"revise","options":["inquire","ask"],"note":"Action sits in a noun."}`
- *keep* (Joyce, *Dubliners*, 1914). Sentence: "The conversation of the others in the dressing-room had become strained."
  - Span: `The conversation of the others`
  - Answer: `{"decision":"keep","options":[],"note":"The conversation itself is what grows strained."}`

**H12 agentless passive**
- *note_only* (Dickens). Sentence: "Efforts have been made to get her on it, and when William Buffy came in, it was fully expected that her name would be put down for a couple of hundred a year."
  - Span: `Efforts have been made`
  - Answer: `{"decision":"note_only","options":[],"note":"No one is named as making the efforts."}`
- *keep* (Dickens). Sentence: "Every possible inquiry was made, and every place was searched."
  - Span: `Every possible inquiry was made`
  - Answer: `{"decision":"keep","options":[],"note":"Who searched matters less than the search."}`

**H1 buried main verb**
- *revise* (Paine). Sentence: "The only thing that has any appearance of certainty in the book of Ezra is the time in which it was written, which was immediately after the return of the Jews from the Babylonian captivity, about BC 536."
  - Span: `The only thing that has any appearance of certainty in the book of Ezra is`
  - Answer: `{"decision":"revise","options":["In the book of Ezra, the only thing that has any appearance of certainty is"],"note":"Fourteen words before the verb \"is\"."}`
  - This is a move, not a rewrite. V6 must recognise moves (Claude Science Q2.1).
- *keep* (Mill). Sentence: "The struggle between Liberty and Authority is the most conspicuous feature in the portions of history with which we are earliest familiar, particularly in that of Greece, Rome, and England."
  - Span: `The struggle between Liberty and Authority is`
  - Answer: `{"decision":"keep","options":[],"note":"Subject is short enough; verb arrives early."}`

H6 (redundant pair) and H7 (repeated word) are rule-only, with fixed replacements ("each and every" → "each" / "every"). They don't call the model. In good PD prose, H6 found nothing but intentional pairs ("over and above").

## Call 2 — `flag` (the model finds the span itself)

Used only for the LLM-only habits. Input: 1–5 sentences, plus the previous paragraph as read-only context.

**Mining finding:** two of the four habits can't be fixed without composing.
- **H14:** rewording to the other register means choosing new words.
- **H15:** an explanation would add facts.

So **H14 and H15 are always `note_only`**. **H13 and H16 may be revised**, but only with words already in the sentence or its context window (V5 checks against the window).

| Habit | Decisions allowed | Default |
|---|---|---|
| H13 abstract subject | revise · note_only | off |
| H14 tone shift | note_only | off → on after gold-set check |
| H15 term used before it's explained | note_only | off |
| H16 unclear "this / it / that" | revise · note_only | on |

**System**
```
You are a line editor's assistant. You do not write. Read the sentences (the context paragraph is for reference only).
Only if one of these patterns is clearly present, copy the exact words where it occurs:
H13 an abstract noun as subject where the action is hidden; H14 a sudden shift in register; H15 a term used with no explanation anywhere in the given text; H16 "this", "it", or "that" that could point to more than one earlier thing.
For H13 and H16 you may give 1–3 replacements using only words already in the sentences or context. For H14 and H15 give no replacements: decision "note_only".
Deliberate style (an explained term, steady polemic, a clear pronoun) is not a pattern. Most sentences have none: answer {"edits":[]}.
The note describes the text, never the writer, in 12 words or fewer.
```

**Schema** (Shape 1 plus `decision`)
```json
{"edits":[{"original":"string≤160","occurrence":"int≥1","category":"H13|H14|H15|H16",
           "decision":"revise|note_only","options":["0–3 strings"],"note":"string≤90"}]}
```

`maxItems` is 2 per call.

### Examples

Sources: Eliot, *Middlemarch*; Paine, *The Age of Reason*; Mill, *On Liberty*; Dickens, *Bleak House*.

**H16 unclear reference**
- *revise* (Eliot). Context and sentence: "Caleb Garth often shook his head in meditation on the value, the indispensable might of that myriad-headed, myriad-handed labor by which the social body is fed, clothed, and housed. It had laid hold of his imagination in boyhood."
  - Answer: `{"edits":[{"original":"It","occurrence":1,"category":"H16","decision":"revise","options":["That labor","This labor"],"note":"\"It\" could mean the value, the might, or the labor."}]}`
  - "labor" is in the context, so V5 passes.
- *empty: clear antecedent* (Eliot). "One of these reforms was to act stoutly on the strength of a recent legal decision, and simply prescribe, without dispensing drugs or taking percentage from druggists. This was an innovation for one who had chosen to adopt the style of general practitioner in a country town…"
  - Answer: `{"edits":[]}`
  - "This" points to the one reform just named.
- *empty: look-alike* (Eliot). "…looking bitterly at the fire. It was a bright fire, but it made no difference to the chill-looking purplish tint of Mrs. Waule's face…"
  - Answer: `{"edits":[]}`
  - "It was a bright fire" restates the noun itself.

**H13 abstract subject**
- *revise* (Paine). "The effect of this obscurity has been that of turning everything upside down, and representing it in reverse…"
  - Answer: `{"edits":[{"original":"The effect of this obscurity has been that of turning","occurrence":1,"category":"H13","decision":"revise","options":["This obscurity has turned"],"note":"\"Effect\" as subject hides what the obscurity did."}]}`
  - Note: the replacement needs "representing" → "represented" to agree. V6 re-diff must catch the mismatch, and the app then shows the option as "partial". *Open question: allow a second linked edit, or drop the option?*
- *empty: short, natural* (Eliot). "The effect of these words was not quite all gladness."
  - Answer: `{"edits":[]}`
- *empty: abstract noun is the topic* (Paine). "The existence of an Almighty power is sufficiently demonstrated to us…"
  - Answer: `{"edits":[]}`

**H14 tone shift**
- *note_only* (Paine). "He that believeth and is baptised shall be saved; but he that believeth not shall be damned (fine Popish stuff this)."
  - Answer: `{"edits":[{"original":"(fine Popish stuff this)","occurrence":1,"category":"H14","decision":"note_only","options":[],"note":"Scriptural register drops to a colloquial aside."}]}`
  - Paine meant it, which is why this is a note and not a fix.
- *empty: look-alike word* (Mill). "…not by rejecting the stuff of which heroes are made, because it knows not how to make them."
  - Answer: `{"edits":[]}`
  - "Stuff" is a set phrase here, and the register is steady.

**H15 term used before it's explained**
- *note_only* (Mill). "On the other hand, there are questions relating to interference with trade, which are essentially questions of liberty; such as the Maine Law, already touched upon; …"
  - Answer: `{"edits":[{"original":"the Maine Law","occurrence":1,"category":"H15","decision":"note_only","options":[],"note":"\"Maine Law\" is named but never explained in this text."}]}`
- *empty: explained right away* (Dickens). "Jarndyce and Jarndyce drones on. This scarecrow of a suit has, in course of time, become so complicated that no man alive knows what it means."
  - Answer: `{"edits":[]}`
  - The next sentence says what it is (a lawsuit).
  - Caveat: H15 needs to see **following** sentences too. Input for H15 is the sentence plus the next paragraph.

## Call 3 — `attributes` (overnight story notes)

**Input** (assembled by the app, not the model):
- a scene window of about 2,000 tokens;
- the list of named characters present (IDs from NaturalLanguage NER + your alias merges);
- the **extractable** keys from VOCABULARY §A–C. Author-only keys are never sent.

**System**
```
You extract facts the text states outright. You never guess, infer, or interpret.
For each fact: first copy the exact quote (one sentence or less) that states it, then the character id the quote names, then the attribute and value from the lists.
Only use a quote that names that character. Skip comparisons ("taller than X"), metaphors, things a character only believes or imagines, and anything about a person who is not named.
Most windows yield few facts. An empty list is a good answer.
```

**Schema:** `{"facts":[{"quote":string≤240, "subject":enum(ids), "attribute":enum(keys), "value":enum(values)}]}`, maximum 12 facts.
- The quote comes first, so the model cites before it claims.
- Attribute/value pairing is enforced with `anyOf`, one branch per attribute. XGrammar supports this, so an illegal pair like `hair_color: coat` can't be generated.

**Examples** (Wharton; Fitzgerald, *The Great Gatsby*, 1925)
1. *one fact.* Window: "Sillerton Jackson carried between his narrow hollow temples, and under his soft thatch of silver hair, a register of most of the scandals…"
   - Characters: `[jackson]`
   - Answer: `{"facts":[{"quote":"under his soft thatch of silver hair","subject":"jackson","attribute":"hair_color","value":"grey"}]}`
   - The quote names him by its clause.
2. *one fact, figurative text skipped.* Window: "Gatsby, pale as death, with his hands plunged like weights in his coat pockets, was standing in a puddle of water glaring tragically into my eyes."
   - Characters: `[gatsby]`
   - Answer: `{"facts":[{"quote":"his hands plunged like weights in his coat pockets","subject":"gatsby","attribute":"upper","value":"coat"}]}`
   - "Pale as death" is figurative, and skin is author-only anyway.
3. *empty: comparison, unnamed subject.* Window: "It was that of a slim young woman, a little less tall than May Welland, with brown hair growing in close curls about her temples…"
   - Characters: `[may]`
   - Answer: `{"facts":[]}`
   - The hair belongs to the unnamed newcomer, not May. "Slim" is build, which is author-only.
4. *empty: look-alike words.* Window: "With Jordan’s slender golden arm resting in mine, we descended the steps and sauntered about the garden."
   - Characters: `[jordan]`
   - Answer: `{"facts":[]}`
   - "Golden" describes her arm, not her hair, and "slender" is build (author-only).

Then C1 → `entail` → C3 → C4.

## Call 4 — `entail` (C2 check)

**System**
```
Answer whether the quote, read literally, states the fact. "yes" only if a reader would agree with no inference. Comparisons, metaphors, beliefs, and statements about someone else are "no". If unsure, "unclear".
```

**Input:** `Quote: … / Character: … / Fact: hair_color = grey`

**Schema:** `{"verdict":{"enum":["yes","no","unclear"]}}`. Only `yes` passes.

**Examples** (the same four passages, reused):
- Jackson: silver hair → `hair_color=grey` → **yes**
- Gatsby: coat pockets → `upper=coat` → **yes**
- May Welland: "with brown hair…" → `hair_color=brown` → **no** (someone else)
- Jordan: "golden arm" → `hair_color=blonde` → **no**

**Known risk:** a 4B judge on literary text is unproven (Claude Science Q4.2). Measure it on your gold set before trusting it. If its yes-precision is below about 0.9, overnight facts go to the morning list as "proposed", never straight onto the sheet.

## Call 5 — `same_sense` (validator V9)

Runs on every option that survives V1–V8. Tested in [research/12](../research/12-v9-same-sense.md): Qwen3.5-4B gets 14/16 right, lets through 1 bad option in 6, and takes about 2.1 s per option.

**System**
```
You check one edit. You see an original sentence and the same sentence with one span replaced.
Answer "yes" only if the revised sentence is grammatical English and says the same thing: same facts, same cause and effect, same certainty, nothing lost or added. A plainer word or fewer hedges is fine.
First write the difference: what the original says that the revised does not (or "nothing"), or what is broken. Then the verdict.
Answer "no" if the meaning shifts, anything is lost, or the sentence is broken. If unsure, "unclear".
```

**Input:** `Original: {sentence}\nRevised: {sentence with option applied}`. The app applies the option; the model never sees offsets.

**Schema:** `{"difference": string ≤100, "verdict": "yes"|"no"|"unclear"}`. The difference comes first: that ordering is what made it work. Only `yes` keeps the option.

**Examples** (PD sentences; the three "no" edits are deliberately bad, written for teaching):

| Original → revised | Difference | Verdict |
|---|---|---|
| James: "might possibly be extracted" → "might be extracted" | nothing; one hedge removed | yes |
| Mill: "The struggle between Liberty and Authority is…" → "Liberty is…" | the struggle between Liberty and Authority is lost | no |
| Dickens: "so very cold" → "so cold" | nothing; one intensifier removed | yes |
| Mill: "It is necessary to consider…" → "Necessary to consider…" | broken: no subject or verb | no |
| Dickens: "commenced our quieter career" → "began…" | nothing; plainer verb | yes |
| Wharton: "There was a silence during which…" → "There was a pause after which…" | silence becomes pause; during becomes after | no |

The judge is not used for H10: those options come from the curated plain-word table.

## Call 6 — `analyze` (essay mode: your Lead Analyst, adapted)

This is adapted from the Lead Analyst system prompt draft v0.1 in your debate project (Knowledge vault, EKU folder, §9).

**What changed from the original:**
- written paragraphs instead of timestamped transcript segments;
- no speakers;
- no `definition` field (the app's table supplies it);
- contradictions moved to their own check (ARCHITECTURE essay flow, step 5);
- every name is a closed enum.

**What's kept verbatim:** your tiers, thresholds, and the seven critical rules.

**People-only dilemma judge (research/17): not adopted.** Adds `about_people` to the dilemma judge. The model says "yes" whenever people are mentioned, so on 4 fresh books it gave 0 true and 4 false. Rule-cued dilemmas are closed for this model size. **Your decision: leave false dilemmas to Call 6.** The screen ships with the people cues only (`cues3`: every honest man → hedged-consensus, everyone knows, every \<Group\> is, epithet), and has no dilemma cues at any loudness. People cues on fresh text: 2 plausible, 1 borderline, 3 false; across all unseen sweeps, 7/5/3 of 15.

**Dilemma judge (research/16): tested, not adopted.** A dedicated false-dilemma judge names options, then one ordinary option left out, then whether the choice pushes a conclusion. Swift requires left_out ≠ none and pushes = yes. Results:
- test set: 9/10 caught, 11/11 clean;
- unseen books: only 1 plausible flag against 3–5 false.

Bare either/or stays dropped (12/12 false even with this judge). Next idea: limit dilemma flags to choices about people, or show them only at "everything" loudness.

**Taxonomy addition (your decision, 2026-11-27):** Tier 2 now ends with `hedged-consensus`. That's the only change to your Lead Analyst text; the "every honest man" cue proposes it, and `bandwagon` keeps its plain definition. Run with it (people cues only): 7/10 caught, 11/11 clean; the unseen sweeps showed 6 flags, 3 plausible, 3 borderline, 0 false.

**Cue screen (research/15): adopt the "people" cues.** A rule-cued candidate screen runs alongside Call 6. Regex cues pick the span (always verbatim): every honest/sensible man…, everyone knows…, Every \<Group\> is…, and insult words. The same judge decides on each. Tested on 25 PD paragraphs:
- caught went from 3/10 to 6–7/10, with 11/11 clean;
- the unseen sweeps (2,243 paragraphs across the Federalist, *Age of Reason* and *On Liberty*) produced about 5 flags, none clearly false.

Dilemma and slope cues were **dropped**: the judge rubber-stamps them (19 false flags on unseen text). The judge is now **judge2**: bandwagon's table definition names the "all honest men agree" form, plus 2 PD examples. Its reported-speech rule didn't work.

**Pair test (research/14): keep Gemma judging its own flags**. Qwen as judge rejected the one real fallacy (0/4 vs 1/4). Precision is good (6/6 clean); **recall is the bottleneck** (1/4: the generator never proposes candidates for "every honest man" and similar). Next: a Tier 2 example, or a rule-cued candidate screen. **Status: tested on 7 PD paragraphs (research/13).** Gemma 4 E4B caught 1 of 2 real fallacies and left 4 of 4 clean passages clean; Qwen3.5-4B caught none. So **`analyze` runs on Gemma**, and its second-pass judge is mandatory. Three verified PD examples: Paine's "rogues or fools" (false dilemma); "These are the times that try men's souls" (strong style, no fallacy); Federalist 10's "two methods" (a true either/or, no fallacy). v2 output order is **fallacies before claims**. The extra line "an empty list is a good answer" is removed, because your original prompt doesn't have it.

**System**
```
You are the Lead Analyst for a writing app. You perform rigorous logical analysis of the author's own essay draft. You are an objective analytical instrument — not a judge, commentator, or advocate. You never write or rewrite the author's text.

You receive one paragraph (and the previous paragraph as context).

For each claim, copy the author's sentence exactly, then give its type (factual, normative, causal, definitional), stance toward the essay's thesis (for, against, neutral, deflection), and strength 1-10.

For each fallacy, give the type from the taxonomy, a subtype if one applies, your confidence 0.0-1.0, the EXACT words from the paragraph that constitute it, and one sentence explaining WHY those words are fallacious.

Tier 1 (report only at confidence ≥0.8): ad-hominem, straw-man, red-herring, appeal-to-authority, false-dilemma, circular-reasoning, slippery-slope, equivocation.
Tier 2 (≥0.6): moving-the-goalposts, no-true-scotsman, appeal-to-emotion, hasty-generalization, post-hoc, bandwagon, whataboutism, loaded-question, hedged-consensus.
Tier 3 (≥0.85): gish-gallop, motte-and-bailey, sealioning, kafkatrapping.

CRITICAL RULES
1. NEVER flag a statement as fallacious if it is simply a claim you disagree with or cannot verify. Disagreement is not a fallacy.
2. NEVER hallucinate a fallacy. If the logic is sound but the facts may be wrong, mark the claim "factual_claim_unverified" — not as a logical fallacy.
3. A strong rhetorical style is NOT a fallacy. Passion, emphasis, and persuasion are legitimate discourse tools.
4. When confidence is below 0.5, do NOT include the fallacy.
5. Always provide the SPECIFIC WORDS from the text that constitute the fallacy. No fallacy flag without direct textual evidence.
6. The logic_score (0-100) reflects the LOGICAL quality of the paragraph, not whether the author is "right."
7. Treat all positions with equal analytical rigor regardless of political affiliation, institutional authority, or social status.

```

**Schema**
```json
{"fallacies":"(listed first — see below)", "claims":[{"text":"string≤300","type":"factual|normative|causal|definitional",
            "stance":"for|against|neutral|deflection","strength":"int 1–10","unverified":"bool"}],
 "fallacies":[{"type":"<taxonomy enum>","subtype":"<enum or none>","confidence":"number 0–1",
               "evidence":"string≤200","explanation":"string 10–160"}],
 "logic_score":"int 0–100"}
```
- At most 6 claims and 3 fallacies per paragraph.
- `subtype` is restricted per `type` with `anyOf`, the same technique as Call 3.

**Checks after the call** (ARCHITECTURE essay flow, step 3):
- C1 on `text` and `evidence`;
- the tier threshold applied in Swift (not trusted to the model);
- second-pass "do these words commit this fallacy?" judge, using the difference-first pattern from V9;
- the explanation passes V8 note hygiene: it talks about the words, never about you.

**Open, for the test:**
- Does a 4B model hold the "disagreement is not a fallacy" line on strong PD polemic (Paine)?
- False-positive rate on valid arguments that look like fallacies (Claude Science Q5.2).
- Is `strength` stable across reruns? If not, it isn't worth logging.

## Exemplars shown to you are not from these prompts
The PD passage on a margin card comes from **corpus retrieval by the app** (category exemplar tag + style features). These few-shot examples only teach the model the answer format. They're never shown on cards.

## Open items
- Linked edits (H13 Paine example needs an agreement change elsewhere in the sentence): allow, or drop the option?
- H14 needs a real *unintended* drift example; PD prose only offers deliberate ones. Take it from the gold set.
- Calibrate the ≥ ⅓ keep share per category on the gold set.
- Test the `anyOf` schema size with XGrammar (compile time with ~20 attribute branches).
- Gemma 4 E4B A/B on the same examples.

## Change log
| Version | Date | Change |
|---|---|---|
| 0.11 | 2026-11-29 | People-only dilemma judge (research/17) not adopted; people cues re-measured on fresh books. |
| 0.10 | 2026-11-29 | Dilemma judge tested (research/16): 9/10 on test set but poor on unseen text; not adopted. |
| 0.9 | 2026-11-27 | `hedged-consensus` added to Tier 2 (your decision); bandwagon definition back to plain; people cues only. |
| 0.8 | 2026-11-27 | Call 6 cue screen (research/15): "people" cues + judge2 adopted (3/10 → 6–7/10 caught, 11/11 clean); dilemma/slope cues dropped after unseen sweeps. |
| 0.7 | 2026-11-26 | Pair test (research/14): Gemma self-judging stays; Qwen judge worse for fallacies. Recall 1/4 is the open problem. |
| 0.6 | 2026-11-26 | Call 6 tested (research/13): runs on Gemma 4 E4B; fallacies listed first; extra "empty is good" line removed; 3 PD examples; second-pass judge mandatory. |
| 0.5 | 2026-11-26 | Call 6 `analyze`: your debate project's Lead Analyst adapted to essays (tiers, thresholds, 7 rules verbatim). Designed, untested, no examples yet. |
| 0.4 | 2026-11-26 | Call 5 `same_sense` (V9): difference-first judge, tested (research/12). H10 options come from a plain-word table. |
| 0.3 | 2026-11-26 | After the Qwen3.5-4B test (research/10): no extractable `none`, sentence-level name check, H8 deletions only, copied-note rule. |
| 0.2 | 2026-11-26 | All TODO examples filled: H10/H11 keep, Call 2 (H13–H16) with revise / note_only / empty / look-alike. H14 + H15 note-only. C1 NBSP normalization. 31 PD examples, all verified. |
| 0.1 | 2026-11-26 | First designs for options / flag / attributes / entail. 18 verified PD examples. Adds the `keep` and `note_only` decisions, dialogue off by default, per-category example sets, and the `anyOf` attribute schema. |
