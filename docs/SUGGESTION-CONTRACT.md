# Suggestion contract and validator — v0.1 (draft, 2026-11-26)

This is the code-level form of the hard rule. Anything the model returns must fit one of the two shapes below and pass the validator, or it is discarded and logged. Basis: [research/01-sweep-report.md §B, §F](../research/01-sweep-report.md).

## Shape 1 — Span edit (line editor)

The model emits only this, under guided generation (FoundationModels `@Generable`; MLX Swift `MLXGuidedGeneration` later):

```json
{
  "edits": [
    {
      "original": "exact substring copied from the sentence",
      "occurrence": 1,
      "category": "H1|H2|…|H16",
      "options": ["replacement A", "replacement B"],
      "note": "≤ 12 words, about the text"
    }
  ]
}
```

- `edits` may be **empty**. This is the expected answer for most sentences. At least ⅓ of the prompt's examples show an empty list.
- `category` is an enum of the [HABITS.md](HABITS.md) IDs. `options` holds 1–3 strings. `note` is capped by the schema.
- **The model never emits offsets.** The app finds `original` in the text and computes the position itself.
- Input is 1–5 sentences per call (batching lowers the over-edit rate), plus a frozen document-context prefix.

## Shape 1b — Options for a rule-picked span (v0.3)

For rule-detected habits the app already knows the span and category, so the model answers only `{"decision":"revise|keep|note_only","options":[0–3],"note":"≤12 words"}`. `keep` = the pattern is doing work (voice, emphasis, dialogue); `note_only` = fixing it would need facts only the author has (e.g. H12 actor). Full prompt and PD examples: [PROMPTS.md](PROMPTS.md). Shape 1 (model finds the span) is kept only for H13–H16.

## Validator (cheapest checks first; any failure rejects that option)

| # | Check | Rule | Initial threshold (calibrate) |
|---|---|---|---|
| V1 | Anchor | `original` occurs verbatim at the given `occurrence`, inside one sentence, and doesn't overlap another accepted edit | exact |
| V2 | Not a no-op | the option differs from `original` | exact |
| V3 | Size | option length ≤ `2 × original + c` tokens; net insertion ≤ `k` tokens | c = 3, k = 3 |
| V4 | No new facts | no new proper noun or named entity, number, date, URL, quote mark, or sentence (no rise in terminal punctuation count) | hard fail |
| V5 | No new content | every content-word lemma in the option already appears in the source sentence, except words on a small allow-list (common verbs and nouns that replace a nominalization, spelling fixes, confusion-set fixes) | allow-list TBD |
| V6 | Re-diff | apply the option, re-diff it with a Swift token aligner (lemma-aware), and check the actual change is no larger than and the same kind as declared | — |
| V7 | Voting (optional) | for ambiguous flags or overnight passes, sample k times and keep only options that appear in ≥ τ samples | k = 4–8, τ = ⌈k/2⌉ |
| V8 | Note hygiene | `note` contains no second-person evaluation ("you should", "great", "try to") | phrase list |
| V9 | Same sense | guided judge (Qwen3.5-4B): first writes the *difference* (≤100 chars), then yes/no/unclear; only "yes" keeps the option. Runs after the mark appears; options fill in as they pass. H10 options come from a curated plain-word table, not the model (research/12) | judge 14/16 on first test |

If every option in an edit fails, the whole edit is dropped. A rule-detected flag (from the deterministic checks) can still show without options.

**No published thresholds exist.** The numbers above are starting points and get tuned against the gold set below.

## Rejection log (the audit trail)

Every rejected option is stored in `.marginalia/app.sqlite` with: timestamp, document + sentence hash, `original`, rejected option, failed check (V1–V8), and model ID. Settings → "What was blocked" shows this list, read-only. This lets you prove the no-composition rule holds.

## Shape 2 — Cited attribute (story notes, character sheets, essay inventory)

```json
{
  "subject": "character id | scene id | claim id",
  "attribute": "closed-vocabulary key, e.g. hair_color, place, evidence_kind (see VOCABULARY.md; no mood or personality keys)",
  "value": "closed-vocabulary value or 'unspecified'",
  "quote": "verbatim span from the author's text",
  "location": "file + scene id (app fills this in)"
}
```

The quote comes before the value: the model must cite first, then state what the quote shows.

Validation:
- **C1 quote exists:** exact match after normalization (whitespace, curly quotes), else a fuzzy match ≥ 0.9 in the same scene.
- **C2 quote supports value:** the engine's guided `entail` call must answer *yes*; *unclear* counts as no. (An upgrade to a small Core ML / MLX Swift NLI model comes later.)
- **C3 closed vocabulary:** `attribute` and `value` must come from the fixed lists that also drive sprite parts. No free text.
- **C4 author lock:** entries you've edited or locked are never overwritten.

Anything failing C1–C3 is dropped and logged like a rejected edit. **Characters come from name detection (NaturalLanguage) plus alias grouping, not the model.** A trait is cited only from a quote that names the character, or from a scene with one character. Pronoun-only quotes are skipped. So the model never decides who "she" is.

## Public-domain exemplar link

An option may carry `exemplar_id`. The **app** picks this ID by retrieving from the bundled corpus using the category's exemplar tag plus style features, never the model. The card shows the real passage with author, work, and year, and an optional translator. The card says what pattern the passage illustrates. It never implies the PD author is judging your text.

## Gold set (Michael's homework — no code needed)

To tune the thresholds, the plan needs a labelled sample of **your own writing**:
1. Collect **~50–100 sentences or short paragraphs** of your real prose, a mix of fiction and essay. Rough drafts are fine. Messy is better.
2. Save them as plain text in `research/gold/` (one file per piece is fine).
3. Later, the harness runs the model over them, and you mark each suggestion as **OK / composing / changed my meaning / wrong**. That marking is what sets V3–V5.

This folder stays local and is git-ignored by default (your unpublished writing never goes to GitHub). See `.gitignore`.

## Change log
| Version | Date | Change |
|---|---|---|
| 0.3 | 2026-11-26 | Shape 1b (revise/keep/note_only) for rule-picked spans; attribute examples aligned with VOCABULARY.md |
| 0.2 | 2026-11-26 | Swift-native: guided generation, Swift aligner, NL-based characters, engine entail |
| 0.1 | 2026-11-26 | First contract from sweep §B/§F |
