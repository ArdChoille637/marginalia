# Engine prompt designs — v0.1 (draft, 2026-11-26)

These are the exact prompts the four model calls will use: `options`, `flag`, `attributes`, and `entail`. Every example sentence is quoted verbatim from a CC0 Standard Ebooks text that passes the date filter ([research/data/se-pd-filter.tsv](../research/data/se-pd-filter.tsv)). All 18 were string-checked against the source on 2026-11-26. **None of your writing appears here.**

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
  "note":{"type":"string","maxLength":90}}}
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
- *keep*: use the period-voice case once the gold set supplies one. TODO: needs a sentence where the long word is clearly chosen on purpose.

**H11 nominalization**
- *revise* (Dickens, narration). Sentence: "Upon that, a young man who was in the crowd said he was acquainted with you, and you were a respectable housekeeper, and if I’d call and make the inquiry, he’d appear."
  - Span: `make the inquiry`
  - Answer: `{"decision":"revise","options":["inquire","ask"],"note":"Action sits in a noun."}`
- *keep*: TODO. Wanted: a nominalization that names a thing ("The notion of a Trinity…", Paine).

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

Used only for the LLM-only habits: H13 abstract subject, H14 tone drift, H15 undefined term, H16 muddled reference.
- It uses SUGGESTION-CONTRACT Shape 1 (`edits` list, which may be empty) with `category` restricted to these four.
- Input: 1–5 sentences plus the previous paragraph as read-only context.
- **Status: system prompt drafted, examples not yet mined.** These patterns need human judgment to pick good examples. Each needs one revise example, one `edits: []` example, and one look-alike that is fine, all from PD text. Until then these habits stay **off**, matching the HABITS defaults for H13 and H15. H14 and H16 move from on to "on after examples exist".

**System (draft)**
```
You are a line editor's assistant. You do not write. Read the sentences. Only if one of these patterns is clearly present, copy the exact words where it occurs and give 1–3 replacements for those words only: H13 abstract subject, H14 tone shift, H15 term used before it is explained, H16 unclear "this/it/that". Most sentences have none: answer {"edits":[]}. Never add ideas, facts, names, or numbers.
```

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

## Exemplars shown to you are not from these prompts
The PD passage on a margin card comes from **corpus retrieval by the app** (category exemplar tag + style features). These few-shot examples only teach the model the answer format. They're never shown on cards.

## Open items
- H10 and H11 `keep` examples; all of Call 2's examples.
- Calibrate the ≥ ⅓ keep share per category on the gold set.
- Test the `anyOf` schema size with XGrammar (compile time with ~20 attribute branches).
- Gemma 4 E4B A/B on the same examples.

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-11-26 | First designs for options / flag / attributes / entail. 18 verified PD examples. Adds the `keep` and `note_only` decisions, dialogue off by default, per-category example sets, and the `anyOf` attribute schema. |
