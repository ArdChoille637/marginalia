# Habit catalog — v0.1 (draft, 2026-11-26)

These are the patterns the app can flag. Evidence grades come from [research/01-sweep-report.md §C](../research/01-sweep-report.md).

**Evidence:**
- **S** (strong): lab experiments, e.g. reading-time or comprehension studies.
- **M** (mixed): experiments exist but their results disagree.
- **C** (consensus): style guides and plain-language bodies agree; no experiments.

**Detector:**
- **R** (rule): phrase lists or regex.
- **P** (parse): a dependency parse of the sentence (see note).
- **L** (LLM): the local model.

**Default:** whether the flag is on or off out of the box in Review mode. Drafting mode never flags anything.

| # | Habit | What it looks like | Evidence | Detector | Default | Exemplar tag |
|---|---|---|---|---|---|---|
| H1 | **Buried main verb** (long subject before the verb) | "The decision that the committee made after months of review about the budget **was**…" | S (Gibson, dependency locality) | P | **on** | `short-subject` |
| H2 | **Long dependency span** (nested clauses) | a clause interrupted by another clause interrupted by a third | S | P | **on** | `low-nesting` |
| H3 | **Sentence-length outlier** | a sentence well past your own running average (default threshold ≈25+ words); runs of same-length sentences | S/C | R | **on** | `varied-rhythm` |
| H4 | **Throat-clearing opener** | "It is important to note that…", "In terms of…", "I just want to say…" | C | R (phrase list) | **on** | `direct-opening` |
| H5 | **Empty "there is / it is"** | "There are many people who believe…" | C | R | **on** | `concrete-subject` |
| H6 | **Redundant pair / phrase** | "each and every", "past history", "end result" | C | R (list) | **on** | `concise` |
| H7 | **Repeated word nearby** | the same content word repeated within a short window | C | R | **on** | — |
| H8 | **Stacked intensifiers / qualifiers** | "really very quite important", "somewhat rather unclear" | C | R | **on** | `restraint` |
| H9 | **Stacked hedges** (≥2 in one clause, or a high density across a paragraph) | "I think it might perhaps be possible…" | M (a single hedge can *help* persuasion; flag only stacks) | R + L | **on (stacks only)** | `measured-confidence` |
| H10 | **Needlessly long word** | "utilize", "facilitate", "commence" | S (Oppenheimer 2006) | R (list) | on | `plain-word` |
| H11 | **Nominalization** (action buried in a noun) | "make a decision" → *decide*; "the implementation of" | M (slower to read, comprehension often unchanged) | P + L (suffix rules misfire, e.g. "station") | **off** | `verb-driven` |
| H12 | **Agentless passive** that hides who acted | "Mistakes were made." | C | P (`nsubjpass` with no agent) + L to judge whether it's appropriate | **off** | `clear-agent` |
| H13 | **Abstract subject** | "The utilization of resources is a consideration." | C | L | off | `concrete-subject` |
| H14 | **Tone drift** | register shifts mid-paragraph (formal → chatty, cool → heated) | C | L | **on** | `steady-register` |
| H15 | **Undefined term / jargon** | a term used before it's introduced, or insider shorthand | C | L | off | `defined-terms` |
| H16 | **Muddled reference** | "this", "it", or "that" with an unclear antecedent | C | L | on | `clear-reference` |

## Rules for every flag

- One neutral sentence of explanation, about the **text**, never about you. Example: "Subject runs 18 words before the verb." Never "You tend to…" or "Great job".
- At most 3 options, each within the span (see [SUGGESTION-CONTRACT.md](SUGGESTION-CONTRACT.md)). Rule-detected flags (R/P) may offer **no options at all**, just the mark. Options come only from the model, after validation.
- "Never flag this kind" can be set per habit or per phrase.
- The habit profile only re-ranks these 16. It never invents new categories.

## Personal habits (learned)

Beyond H1–H16, you can add your own **phrase rules** in Settings: a phrase or pattern, plus optional notes on why. These are pure rules (R), never model-learned, so they're predictable. Examples: a pet phrase you overuse, a filler word.

## Note on the parser (P)

The research couldn't confirm that Apple's NaturalLanguage framework does dependency parsing; it likely doesn't. Until that's checked (Claude Science Q1.4), the plan is to run spaCy inside the same Python helper as the model. This means H1, H2, H11, and H12 need the helper running; the R checks don't.

## Change log
| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-11-26 | First catalog from sweep §C |
