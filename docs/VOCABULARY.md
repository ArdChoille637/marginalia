# Closed vocabularies — v0.3 (draft, 2026-11-27)

These are the only values that character sheets, scene notes, the sprite storyboard, and the essay map may contain. They are shared by three things:
- the overnight `attributes` call (its JSON Schema enums come from this file);
- validator check **C3**, which rejects any value not listed here;
- the sprite compositor (value → part).

Basis: [research/09-assets-and-corpus-audit.md](../research/09-assets-and-corpus-audit.md) (which sprite parts are licensable) and [SUGGESTION-CONTRACT.md](SUGGESTION-CONTRACT.md) Shape 2.

## Rules
1. **Closed.** Each attribute is an enum. "Other", free text, and new values are never accepted from the model. You (the author) can add your own values, and they're marked `author`.
2. **Cite or nothing.** An extracted value needs an exact quote (C1), an entail "yes" (C2), and a named character or a single-character scene (ARCHITECTURE).
3. **Author-only traits.** Some traits are **never extracted or inferred by the model**, even when the text states them. You set them on the character sheet. They cover identity and body, where a wrong guess does real harm, and where cue words ("dark", "large", "frail") are most often figurative or loaded:
   - skin tone
   - body base (child/teen/adult-female/adult-male)
   - build
   - pregnancy
   - disability and mobility aids
   - ethnicity
   - religion
4. **Author lock (C4).** Once you set or confirm a value, overnight runs can only *suggest* a change ("new quote may conflict"), never overwrite.
5. **Cue words are hints, not proof.** The `cues` column feeds the entail prompt and the morning list. Matching a cue never sets a value by itself.
6. **Unknown is the default.** Every attribute starts `unknown`, and the sprite uses a neutral default part. An empty character sheet is correct; an invented one isn't.
7. **`none` is never extracted.** Only you can set "no hat", "no beard" and so on. Text rarely states an absence, and the model guesses when allowed to (research/10).

## A. Character appearance (sprite-mapped)

| Attribute | Values | Source | LPC part (usable subset) | Example cues |
|---|---|---|---|---|
| `age_band` | child · youth · adult · elder · unknown | extract | body: child / teen / adult; elder adds `head/wrinkles` + grey-hair default | "a boy of ten", "the old woman", "in her twenties" |
| `body_base` | child · teen · adult-a · adult-b | **author** | `body/bodies` child, teen, female, male | — |
| `skin_tone` | palette swatch 1–8 | **author** | body recolor | — |
| `build` | slight · average · broad | **author** | body base + clothing fit (no muscular base is licensable) | — |
| `hair_length` | none · short · shoulder · long · unknown | extract | see `hair_style` | "cropped", "shaven", "hair to her waist" |
| `hair_texture` | straight · wavy · curly · coily · unknown | extract | e.g. long_straight / xlong_wavy / curls_large / afro, natural | "curls", "wavy", "straight black hair" |
| `hair_tied` | loose · braided · tied-back · bun · unknown | extract | braid, long_tied, high_ponytail, ponytail2, bangs_bun | "braid", "pinned up", "knot of hair" |
| `hair_color` | black · dark-brown · brown · auburn · red · blonde · grey · white · unknown | extract | hair recolor | "flaxen", "raven", "grizzled" |
| `balding` | yes · no · unknown | extract | hair/balding | "bald", "thinning on top" |
| `facial_hair` | none · stubble · moustache · beard · unknown | extract | `beards` (135 usable) | "whiskers", "beard", "moustache" |
| `eyewear` | none · spectacles · eyepatch · unknown | extract | `facial/glasses` (usable subset), `facial/patches` | "spectacles", "pince-nez"→spectacles |
| `headwear` | none · cap · hood · kerchief · helmet · bonnet · brimmed-hat · unknown | extract | cloth, headband, visor, helmet, pirate (brimmed) | "cap", "bonnet", "helmet" |
| `upper` | shirt · blouse · tunic · jacket · coat · dress · apron · armour · uniform · unknown | extract | torso/clothes, jacket, aprons, armour, dress | "frock coat"→coat, "pinafore"→apron |
| `lower` | trousers · breeches · skirt · shorts · leggings · unknown | extract | legs/* | "breeches", "petticoat"→skirt |
| `footwear` | barefoot · shoes · boots · sandals · unknown | extract | feet/* | "barefoot", "boots" |
| `outer` | none · cape · cloak · shawl · unknown | extract | cape (cloak/shawl → cape) | "cloak", "shawl" |
| `carried` | none · stick · staff · blade · gun · book · lantern · basket · unknown | extract | weapon / tools subset (book, lantern, basket: Kenney fallback) | "cane"→stick, "rifle"→gun |
| `mobility_aid` | none · wheelchair · crutch · prosthesis | **author** | body/wheelchair, body/prosthesis | — |

**Mapped to the nearest part** (LPC gap):
- top hat, bowler → `brimmed-hat`
- vest/waistcoat → `jacket` (open)
- robe → `dress` or `coat` (author picks)
- monocle → `spectacles`

**Left out for now:** "formal" and "magic" hats aren't licensable. Your own CC0 drawings could add them later.

## B. Character — non-visual (sheet only, never drawn)

These are extractive notes, not traits the model judges.

| Attribute | Values | Notes |
|---|---|---|
| `role_label` | free text, **author only** | e.g. "the miller". The model never assigns roles. |
| `aliases` | names found by NER, **merged only by you** | ARCHITECTURE alias rules propose merges |
| `relations` | parent · child · sibling · spouse · partner · employer · employee · friend · rival · unknown | extract only from a quote naming both people ("his sister Ann") |
| `first_seen` / `last_seen` | file + paragraph | computed, not extracted |
| `quotes` | exact quotes | the citations behind every value above |

No personality, motive, mood, or arc attributes. Those are interpretation, and the hard rule keeps the app out of interpretation.

## C. Scene / setting (storyboard tiles)

| Attribute | Values | Source | Tiles (Kenney CC0) |
|---|---|---|---|
| `place` | house-interior · shop · tavern · church · school · office · street · town-square · road · field · farm · forest · river · shore · sea · ship · mountain · cave · ruin · unknown | extract | Tiny Town (outdoor/town), Tiny Dungeon (interior/cave/ruin), 1-Bit Pack (fallback) |
| `time_of_day` | dawn · day · dusk · night · unknown | extract | palette tint overlay |
| `weather` | clear · cloud · rain · snow · fog · storm · unknown | extract | particle/overlay layer |
| `season` | spring · summer · autumn · winter · unknown | extract | ground-tile swap |
| `present` | list of character IDs | computed (NER + aliases) | sprites placed left→right in order of first mention |
| `author_present` | yes · no | **author** | author avatar shown at the card's edge |

The storyboard card shows **only** the place, the time and weather tints, and who's present. It shows no plot summary, beat labels, or "tension" meter.

## D. Author avatar

Uses vocabulary A, **every field set by you**: nothing is extracted from your writing. It appears on the storyboard rail and the workspace corner, and it's optional.

## E. Essay mode (argument map + Lead Analyst)

These are labels on *your* sentences. Scores are computed but hidden (SPEC §3.5).

| Attribute | Values | Source |
|---|---|---|
| `component` | thesis · claim · grounds · warrant · backing · qualifier · rebuttal · counterargument · concession · none | classify; Toulmin roles from your debate project. You can relabel. |
| `claim_type` | factual · normative · causal · definitional | classify (Lead Analyst) |
| `stance` | for · against · neutral · deflection (relative to the thesis or parent node) | classify (Lead Analyst) |
| `evidence_kind` | study · expert · statistic · anecdote · example · quotation · definition · analogy · unknown | classify |
| `verification` | factual-claim-unverified | label only, never a fallacy (Lead Analyst rule 2) |
| `link` | parent node ID | classify, then you confirm by dragging |
| `coverage` | addressed · not-found | computed: "no counterargument found" / "no support found" |
| `contradiction` | direct · partial · contextual | contradiction finder, across your own documents |
| `claim_strength` *(hidden)* | 1–10 | logged only |
| `logic_score` *(hidden)* | 0–100 per section | logged only |

### Fallacy taxonomy (closed; your Lead Analyst tiers)

| Tier | Shown only if confidence ≥ | Values (`subtype` in brackets) |
|---|---|---|
| 1 | 0.8 | ad-hominem (abusive · circumstantial · tu-quoque) · straw-man · red-herring · appeal-to-authority (non-expert) · false-dilemma · circular-reasoning · slippery-slope · equivocation |
| 2 | 0.6 | moving-the-goalposts · no-true-scotsman · appeal-to-emotion (fear · pity · flattery) · hasty-generalization · post-hoc · bandwagon · whataboutism · loaded-question · **hedged-consensus** (added by you 2026-11-27) |
| 3 | 0.85 | gish-gallop · motte-and-bailey · sealioning · kafkatrapping |

- Below 0.5 → logged as `below_threshold`, never shown.
- **Definitions are an app table**, keyed by value:
  - quoted from PD logic texts where one exists (Whately 1826, Mill 1843, Jevons 1870);
  - otherwise our own CC0 definition.
  - The model never writes the definition.
  - The judge reads these definitions too, so wording matters (research/15).
- **`hedged-consensus`** (your entry, 2026-11-27): a claimed consensus protected by a qualifier ("every **honest** man agrees", "all **sensible** men", "no **reasonable** person can doubt"). Anyone who disagrees is excluded by definition, so the consensus can't be checked. Definition (CC0): *"claims a consensus but hedges it with a qualifier such as honest, sensible or thinking, so anyone who disagrees is excluded by definition and the consensus cannot be checked."* `bandwagon` keeps its plain meaning (true because many believe it).
- In the essay schema, `fallacy` and `subtype` are enums, so an off-list name can't be produced (C3).

## Change log
| Version | Date | Change |
|---|---|---|
| 0.3 | 2026-11-27 | Tier 2 gains `hedged-consensus` (your decision): "every honest man agrees" is its own entry, not a stretched bandwagon. |
| 0.2 | 2026-11-26 | Essay §E from your debate project: Toulmin roles, claim type, stance incl. deflection, factual-claim-unverified, contradiction grades, the three-tier fallacy taxonomy with thresholds, hidden scores. Replaces "no fallacy verdicts". |
| 0.1 | 2026-11-26 | First draft from the LPC/Kenney license audit. Author-only rule for identity and body traits. Non-visual character fields limited to relations and quotes. Essay labels with no verdicts. |
