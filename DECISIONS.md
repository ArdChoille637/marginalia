# Design decisions

Newest first. Each entry gives the date, the decision, and the reason.

## 2026-12-04 (evening): Order of the next work, from the linguistics review (Michael)

**Michael, 2026-12-04:** "Yes, that order". He was answering my plan for the 13 ideas in his doc *Marginalia: improvements from linguistics and writing research* (https://claude.ai/artifact/QEagGWpwY36j5YkzsxhSLm). Every idea gets a probe with its bars written first; the papers weren't read in full, so they are reasons to test, not proof.

After the beat view is merged into master:
1. **Licence check: For Better For Verse** (University of Virginia; poems scanned by people). Read the licence page only. Downloading the scans needs Michael's OK. The aim is test labels that Claude didn't make.
2. **Rhyme check 3 (research/28), on new words.**
   - Fold inflected forms (times, rhymes) under their base word.
   - Rank near and slant rhymes by a count table of which ending sounds poets actually rhyme, taken from the local Gutenberg verse. It is a table of counts, like wordfreq.tsv, not a model. Michael agreed to the order, which includes this step; whether a count table fits "no AI models" is confirmed with him when the bars are set.
3. **Beat description when the meter name isn't sure** (for example "4 beats a line, mixed"). It needs a probe on new passages; research/27's set is used up.
4. **Sound patterns already in the poem:** rhyme-scheme letters, alliteration on stressed syllables, repeated stressed vowels, end-stopped versus run-on lines.
5. **The prose ideas, in phase order:**
   - line-editing rules (known before new; stacked negatives; sharper H1 and H2; rule versions of H14–H16);
   - fiction pacing from verb forms, and pronoun tracking;
   - essay stance from word lists.

   The rule versions also serve phase M (removing the models).

**Later:** an accent setting, by rewrite rules over CMUdict.

## 2026-12-04 (later): Folder encryption deferred; code stays ready for it (Michael)

Michael: "Skip the encryption steps now but make sure that code moving forward is compatible with the eventual encryption sweep."

- The folder lock is **parked** on branch `folder-lock`. Its design (`docs/FOLDER-LOCK.md`) and the unfinished, unbuilt code are kept there for the sweep. Nothing from it is in master.
- From now on, every change follows **`docs/ENCRYPTION-READY.md`**. In short:
  - your writing and anything taken from it is stored only inside the folder;
  - preferences hold look-and-behaviour switches only;
  - paths in the database are relative;
  - files go through one door (`Workspace`);
  - the folder may vanish at any moment;
  - there is one database connection, which can be closed;
  - nothing new remembers titles.
- `tools/check-encryption-ready.sh` checks these rules, and it is run before every merge into master. On 2026-12-04, master and `beat-view` both passed, and the script caught all 6 test violations it was given.

## 2026-12-04: The meter is detected when the app is sure; you can re-mark stresses; folders can be locked and encrypted (Michael)

Michael: "meter should be detected, the syllable stress should be visualized and adjustable by the writer. i want passkey access control." This replaces "You pick the meter" (2026-12-03). Asked in one batch, he chose:

- **"Only when confident."** The beat view detects the meter itself, but names it only when detection is sure. Otherwise it shows plain stress (no beats) and offers the meter menu. Picking a meter yourself always wins and is kept for that poem. Evidence so far (research/23): detection named the right meter on 98 of 100 metrical passages, but put a false meter on 8 of 20 free-verse passages. That's why it needs a "sure" rule. **The rule gets its own probe first (research/27)**, with the bars written before any change: almost no false meter on free verse, and enough metrical passages named to be useful. Until it passes, the panel behaves as built (you pick). **(research/27 passed; detection was wired into the beat view on 2026-12-04, branch `detect-wire`: see BUILD-PLAN, Phase D, "Detection wired". A suggested meter is never stored.)**
- **"This line only."** Click a syllable to switch it between stressed and light. Your marks are kept for that line, in the folder's database, never in the file. The beats re-fit around them. A mark you set is shown as yours, so it's never mistaken for the dictionary's reading. A line whose text changes loses its marks.
- **"Lock and encrypt a folder."** A chosen folder is kept encrypted on disk and opens only after Touch ID (or the Mac password). True passkeys (WebAuthn) need a paid Apple developer account and a website, which Marginalia doesn't have, so the Mac's own Touch ID does the job locally. **My plan, to confirm before building:** the folder lives in a macOS encrypted disk image (AES-256, made with the system's `hdiutil`; nothing downloaded). Its password is kept in your keychain, and the app asks for Touch ID before using it. While unlocked, the files are plain Markdown inside the mounted image, so Obsidian can still read them. While locked, nothing can.

## 2026-12-03: Beat view build: a meter choice is kept per poem (my reading; still holds under 2026-12-04 as the choice that overrides detection)

Building the beat view (Phase D) needed one detail the decision below didn't settle: what "a passage" is when the writer picks a meter. **My reading, not yet confirmed by Michael:**

- **A meter choice belongs to one poem**: the text under the nearest Markdown heading above the cursor, or the whole document when it has no headings. A file of several poems can hold a sonnet, a hymn in common metre and a free-verse piece, each with its own choice. A new poem (a new heading) starts with no choice, and the panel asks.
- **The choice is stored in the folder's database** (`beat_choice`, keyed by file and heading), not in the file. The text is never touched, and the choice follows a renamed file.
- **Renaming a heading forgets that poem's choice**: the panel goes back to "Choose the meter…" rather than carry a guess across. A selection that spans two poems uses the meter of the poem it starts in.
- **(Superseded 2026-12-04: the app now names a meter when detection is sure.)** Nothing is pre-selected until research/27 passes. The beats-a-line stepper starts at 5 for iambic and 4 for the other families only once the writer has picked a family.

Say if a choice should instead cover the whole file, or follow a heading rename.

## 2026-12-03: After research/23 and research/24: the writer picks the meter; rhyme panel waits for near and slant (Michael)

research/23 (second scansion probe) failed, with 1 of 5 bars met: beat agreement **with the meter given** was 91/100 (bar 90, passed by one line), but naming the meter on its own failed all four of its bars, and a verifier found that a detected meter forces false beats onto free verse. research/24 (rhyme panel check) passed perfect rhymes (89/96), speed and regression, but failed near/slant ranking (47/80, bar 64) and listed junk (1, *holden*, a labelling error). Asked in one batch, Michael chose:

- **"You pick the meter."** The beat view shows beats only after the writer chooses a meter for the passage (iambic, trochaic, anapestic, dactylic, with a foot count, or common metre). **The app never names a meter on its own**: family detection stays in the command-line tool for research and is not in the app. This ships on the research/23 evidence (meter given, frozen `16d130d`). The word bugs the verifiers found are fixed first (auxiliaries *have/doth/did* taken for content words, hard-coded *one* and *where*, particles left to the tagger, spaced contractions such as *'T is*, *sombre* not folded to *somber*, a merged *-ing* demoted against rule 2), and every spent and development line is re-run to show nothing that was right goes wrong. Those re-runs are regression checks on seen lines, not new evidence. Free verse keeps the plain-stress display (decision 5, 2026-12-02).
- **"Fix first, then build."** No rhyme panel window until near and slant rhymes pass a second check (research/26) on **40 new query words**, labelled by **two blind labellers** and reconciled, with the bars set first. research/24's 40 words are spent and become development words. Perfect rhymes passed and stay as they are unless a near/slant fix touches them, in which case the regression covers them.

## 2026-12-03: After the scansion FAIL: fix and re-test; inversions shown; built words marked (Michael)

research/22 failed: beat agreement 77/100 against a bar of 90, plus 4 wrong single-line families and 93/100 windows. Asked in one batch, Michael chose all three recommendations:

- **"Fix, re-test."** Fix the defects listed in research/22 ("What the next attempt has to fix"), then run a second probe, research/23, on **100 new test lines from works not used before**, with the bars written down first. The research/22 lines are spent as a test set; from now on they are development lines. **The bars are unchanged.** The beat view stays blocked until research/23 passes. **The rhyme panel is built at the same time**, since research/21 passed; its 8 fixes from research/21 §Verification come first.
- **"Show the inversion."** A strong one-syllable word that opens a line or phrase keeps its stress, as an initial inversion, even with no punctuation after it (*LOVE is too YOUNG*). This adopts research/22's reconciliation reading 1 as a convention. Rule 4 now reads "next to a stressed beat", not "next to a beat position".
- **"Show, marked as built."** A word not in CMUdict that can be built from CMUdict parts is scanned, but marked as built, with the parts named (*Wedding-Guest* = wedding + guest; *stoppeth* = stop + -eth; *turn'd* = turned, -ed silent). Hyphenated compounds and accent-folded words count as built. Words that can't be built stay **unknown**. This refines decision 9 (2026-12-02, "show unknown first"): built readings are shown, but never passed off as dictionary readings.

## 2026-12-02: No AI models in the final app (Michael)

Michael: "i want this to not use ai models for the final application." Asked in one batch: **"Rebuild with rules"** and **"Allow Apple's tagger"**.

- **The shipped app contains no LLMs and no embedding models.** Gemma 4 E4B, Qwen3.5-4B, Qwen3-Embedding and MLX all leave the app.
- **Allowed:** Apple's built-in `NLTagger` (parts of speech, names, word roots). It's offline, non-generative and part of macOS. **My reading:** this covers the tagger only. `NLEmbedding` and `NLContextualEmbedding` (word and sentence vectors) are not used, since they do the job the embedding model is being removed from. Say if you'd rather allow them.
- **The three model features get rule-based versions, each probed against a bar before it replaces the model version. One that fails is removed:**
  - **Essay fallacy checks** (Call 6 + judge) → rule cues only. Card text comes from the fixed definitions table; there's no model-written "why". Prior evidence (research/15–17): cues needed the Gemma judge, and dilemma/slope cues gave 19 false and 0 true flags. The "people" cues may survive on their own; the probe decides.
  - **Claim type and stance** → marker words plus `NLTagger`.
  - **"You also wrote about this"** → shared content-word retrieval. research/19's TF-IDF scored 23% same-topic / 57% unrelated against a 70/10 bar, so this is likely to fail and be removed.
- **Nothing breaks mid-way:** each current model feature stays in the app until its rule version passes. The last phase removes MLX and the models from the package.
- **New features are rules only.** The fiction beta reader's stakes and want reactions were planned on Gemma. They now need a rule version that passes a probe, or they're dropped.
- **The hard rule (SPEC §2) still holds.** With no generative model, nothing in the app can compose.
- **Development may still use AI.** Claude writes code and labels probe sets; only the shipped app is model-free.
- **Phase order:** B → C → D → H → E → F → **G (essay rules: the three symbolic checks plus the rule rebuilds above)** → **M (remove MLX and models; app is model-free)**. New probe bars are about 5 points stricter than the model versions' bars, per the decision above.

## 2026-12-02: Fiction, poetry, symbolic checks, provenance — Michael's 15 answers (Phase A)

Asked in one batch (prompts/04 v2 §3). Michael: **"Accept all 15 (Recommended)"**, provenance **"After poetry tools"**, bars **"Stricter bars"**, his scenes **"Public-domain only"**.

1. **Rhyme panel is within the hard rule:** a lookup panel he opens himself, no insertion, nothing in the margin, never a flag option.
2. **CMUdict download approved** (BSD-style; notice kept in the bundle and `docs/`).
3. **Beta-reader reactions: all five** (confusion, stakes, pacing, want, repetition). Stakes and want ship only after their model probe passes.
4. **His own fiction scenes: not provided.** The beta reader is tested on public-domain fiction and planted scenes only. This is weaker evidence, and the ship note must say so. (Overrides the recommendation "2–3 scenes".)
5. **Meters:** English metres first (iambic, trochaic, anapestic, dactylic, common metre). Free verse is a plain beat display with no template.
6. **Order:** poetry first, then fiction.
7. **Moby Pronunciator II download approved** as a cross-check.
8. **Public-domain verse from Project Gutenberg approved** for the scansion probe (PG headers and licence text stripped before use).
9. **Unknown words show "unknown".** No letter-to-sound rules yet.
10. **The three symbolic essay checks are in the plan** (circular support, unsupported "therefore", exact-negation pairs), each probed first, after poetry.
11. **Provenance scope: Marginalia's editor only.** No event taps, no Input Monitoring or Accessibility permission.
12. **Granularity:** per-second batches with exact text.
13. **Secure Enclave signing:** optional, off by default. Any keychain prompt is Michael's to click.
14. **History engine:** own SQLite snapshots plus "Export as git repo" via `/usr/bin/git`. No libgit2.
15. **Provenance report:** exported only when he asks.

**Phase order (new):** B pronunciation → C scansion probe → D poetry tools → **H provenance + history** → E fiction probes → F beta reader → G symbolic essay checks.

**Probe bars, stricter** (about 5 points tighter than proposed; where +5 would pass 100%, capped at one allowed miss). Each is written into its probe note before the run:

| Probe | Proposed | **Adopted** |
|---|---|---|
| Rhyme, 60 hand pairs (20 perfect, 20 near/slant, 20 non-rhymes) | ≥95% | **≥98% (at most 1 miss)**, every miss explained |
| Syllables, 200 dictionary words | ≥98% exact | **≥99.5% (at most 1 miss)** |
| Syllable fallback, 50 unknown words | ±1 on ≥90% | **±1 on ≥95%** |
| Meter, 100 PD lines, 4 meters | ≥85% line agreement | **≥90%**, no line read as the wrong meter family |
| Speaker attribution, 3 PD chapters | precision ≥90% | **precision ≥95%** (recall reported) |
| Filter-verb rule, blind labels | ≤1 in 4 false | **≤1 in 5 false** |
| Model reactions | 100% verbatim, 0 new prose | unchanged (already absolute) |
| Exact-negation pairs, Paine pool | 0 false | unchanged (already absolute) |
| Provenance chain | 100% caught, <1 ms/batch | 100% caught, **<0.5 ms per batch**, nothing captured outside the editor |

## 2026-11-29: Go-ahead to build the app (Michael)
- "Start building the app" ends the design-only phase. Plan: docs/BUILD-PLAN.md v0.1 (essay-first, 4 slices), awaiting approval.

## 2026-11-29: People-only dilemma judge, not adopted (research/17-dilemma-about-people.md)

- Michael: "Yes, try it." An `about_people` field plus a Swift rule. It cleared all institutional false alarms on the research/16 books, but on 4 fresh PD books (Paine *Essays*, Wollstonecraft, Mill *Subjection*, Thoreau) it gave 0 true and 4 false. The model calls anything that mentions people "about people".
- **Decision:** rule-cued false-dilemma detection is closed for Gemma 4 E4B. **Michael 2026-11-29: "Leave to Call 6."** The screen has no dilemma cues at any loudness ("must be … or", binary phrases and bare either/or are all out). False dilemmas come only from Call 6's own candidates, through the same judge. In practice that means few or none for now; the gold set will show how many are missed.
- People cues re-measured on fresh text: 2 plausible, 1 borderline, 3 false. Across all unseen sweeps that's 15 flags: 7 plausible, 5 borderline, 3 false. hedged-consensus is the strongest cue (6 plausible of 10); epithet and every \<Group\> is need a speaker check.

## 2026-11-29: Dilemma judge tested, not adopted (research/16-dilemma-judge.md)

- The build kit was rebuilt on ExtSSD after a restart wiped the scratch copy (Michael: "Yes, onto ExtSSD"); recipe in research/probes/prompt-test/REBUILD.md. It reproduced research/15 exactly.
- A dedicated false-dilemma judge (options → left out → pushes → verdict, with Swift enforcing the rule) reaches 9/10 caught and 11/11 clean on the test set, but only 1 plausible vs 3–5 false flags on unseen books. **Not adopted as default.** Bare either/or stays dropped (12/12 false).
- True dilemmas were all about people and allegiance; false ones were about institutions. Next candidates: restrict to choices about people, or show dilemma flags only at "everything" loudness.

## 2026-11-27: `hedged-consensus` is its own fallacy entry (research/15 addendum)

- Michael: "Own entry". "every honest man agrees" is meant to define consensus from a hedging with "honest".
- **Decision:** Tier 2 gains `hedged-consensus` (≥0.6), the only change to the Lead Analyst taxonomy. `bandwagon` keeps its plain meaning. The "every honest man" cue proposes only the new entry.
- **Result:** 7/10 caught, 11/11 clean (caught "every thinking man" for the first time); unseen books gave 6 flags: 3 plausible, 3 borderline, 0 false.

## 2026-11-27: Call 6 cue screen (research/15-call6-cue-screen.md)

- Michael: "Yes, try the screen."
- **Decision: add a rule-cued candidate screen to essay analysis, "people" cues only.** The cues are every honest/sensible man…, everyone knows…, Every \<Group\> is…, and insult words. Regex picks the verbatim span; the Call 6 judge decides; the result is unioned with Call 6.
  - On 25 PD paragraphs: caught 3/10 → 6–7/10, clean 11/11.
  - Unseen sweeps over 2,243 paragraphs: about 5 flags, none clearly false.
- **Dropped:** the dilemma and slope cues ("either … or", "must be … or", "will end in", "tendency to"). Gemma's judge says yes to almost all of them, giving 19 false flags and no true ones on unseen text. False dilemma and slippery slope are left to Call 6 alone, which is an open gap.
- **Judge2:** the app's bandwagon definition now names the "all honest men agree" form. That flipped four contradictory "describes it, then says no" verdicts. The reported-speech rule didn't help (Federalist 38 still flagged), so attribution remains open.
- **For Michael:** is "every honest man agrees" a bandwagon in your taxonomy, or should it be its own entry?

## 2026-11-26: Call 6 pair test (research/14-call6-pair-test.md)

- On 11 PD paragraphs (4 must-flag, 6 must-not): **Gemma generating + Gemma judging** caught 1/4 and left 6/6 clean. **Gemma generating + Qwen judging** caught 0/4: Qwen's judge described the Tory passage as dismissing a group by a negative trait, then said "no".
- Decision: Call 6 stays all-Gemma. Qwen remains the V9 judge for line edits; judging fallacies is a different skill.
- Open: **recall**. Gemma proposed no candidate for 3 of 4 real fallacies. Next test: a Tier 2 example and/or a rule-cued candidate screen ("every honest man", "must be either … or").

## 2026-11-26: Call 6 essay analyzer tested (research/13-call6-analyze-test.md)

- 7 held-out PD paragraphs: **Gemma 4 E4B caught 1 of 2 real fallacies** (Paine's "Every Tory is a coward" → ad hominem) and left 4 of 4 clean; **Qwen3.5-4B caught 0 of 2**.
- **Per-call model choice:** `analyze` runs on Gemma (loaded on demand); everything else stays on Qwen.
- The second-pass judge is mandatory: it dropped Gemma's false "loaded question" on Paine's polemic, so rule 3 held because of the judge.
- `logic_score` looks canned (only 45/55/75/85 seen); it stays hidden and shouldn't drive the Phase 2 recap until validated.
- Next: Gemma-generates / Qwen-judges pipeline; more must-flag cases (gold set); Tier 2/3 cases; contradiction finder untested.

## 2026-11-26: Debate project carried into essay mode (Michael's choices)

- Found: the plan is "Cloud-Integrated Debate Intelligence Platform" in the Knowledge vault (EKU folder). The `Projects/Debate moderation dashboard` folder on ExtSSD is empty, so no code existed.
- **Fallacies: full Lead Analyst verdicts** (Michael chose this over cited hints or leaving them out). It keeps his three tiers and thresholds, his seven critical rules verbatim, exact words required (C1), one-sentence why, and definitions from an app table (PD logic texts or our own CC0). This **replaces** the earlier "no fallacy verdicts" rule; it's a carve-out to the not-a-coach rule for essay analysis only.
- **Scores: off by default but logged.** The logic score, claim strength and stance balance are hidden; a broad `metrics` table records sessions, flags, verdicts and scores, so a **monthly gamified recap** can be built in **Phase 2**.
- Carried over: claim type/stance, factual-claim-unverified, Cross-Examination → local contradiction finder (NLContextualEmbedding + guided check), Toulmin map roles. Dropped: streaming, transcription, paralinguistic, biometric, live fact-check, cloud LLMs, Pinecone.
- PROMPTS Call 6 is designed but **untested**, with no examples yet.

## 2026-11-26: V9 same-sense check tested (research/12-v9-same-sense.md)

- **V9 adopted: Qwen3.5-4B, "difference first, then verdict".** 14/16 right, 1 of 6 bad options let through, ~2.1 s per option. A plain yes/no judge let 4–5 of 6 through for both models.
- Gemma is not a usable judge (6 of 6 through with the same prompt); cross-model judging is dropped.
- V9 runs after the mark appears, and options fill in as they pass. **H10 options come only from a curated plain-word table**, the backstop for the remaining miss ("ascertain" → "know").
- Caveat: the prompt was revised once on the same 16 cases, so re-check on gold-set options.

## 2026-11-26: Gemma 4 E4B A/B (research/11-gemma-ab.md)

- **Qwen3.5-4B stays default.** Gemma revised 14/14 (9/14 acceptable vs Qwen 13/14), over-flagged in Call 2, and kept 1 of 5 character facts vs Qwen 5 of 5, at 5.1 vs 3.8 GB.
- **New: V9 "same sense" check (proposed).** Gemma's fixes passed V2–V5 while changing meaning or grammar ("ascertain" → "know"; "No reason that"), so size and new-word checks aren't enough. V9 = guided yes/no call per surviving option, ideally judged by the other model.
- Note field gets `minLength: 3`. Gemma lives on ExtSSD (`/Volumes/ExtSSD/Models/huggingface/hub`).

## 2026-11-26: Prompt test on Qwen3.5-4B (research/10-prompt-test.md)

- 33 held-out PD cases: 100% valid JSON; Call 1 decisions 13/14 acceptable at 1.9 s; full overnight pipeline kept 5 facts, all correct, none lost; peak 3.8 GB.
- Adopted: no extractable `none`; sentence-level name check; entail is mandatory (it caught every wrong concrete value).
- Open: Call 1 leans `keep` (try 1:1 example balance); notes copied from examples; Call 2 recall untested (needs must-flag gold-set cases).

## 2026-11-26: Prompt designs v0.2 — all examples mined

- 13 more verified PD examples (31 total). H10/H11 now have `keep` examples (legal idiom; character voice; a nominalization that is the real subject).
- **H14 tone shift and H15 undefined term are note-only**: fixing either means composing. H13 and H16 may revise only with words already in the sentence or context.
- **C1 normalization must fold non-breaking spaces** (SE uses U+00A0 after "Mr."; pasted Word/web text will too).
- H15 needs the *following* paragraph as input (Dickens explains "Jarndyce and Jarndyce" in the next sentence).
- Open: linked edits (an agreement fix elsewhere in the sentence), and a real unintended tone drift for H14, which must come from the gold set.

## 2026-11-26: Prompt designs v0.1 (docs/PROMPTS.md)

- Four calls: `options` (rule-picked span), `flag` (H13–H16 only), `attributes` (quote-first, `anyOf` attribute/value pairs), `entail` (yes/no/unclear).
- **New decisions `keep` and `note_only`**: mining real PD prose showed most rule hits are deliberate (Dickens dialogue hedges, emphatic repetition), and H12 can't be fixed without inventing an actor.
- **Dialogue skipped by default** in fiction. Each call sends only its own category's 2–3 examples (≥ ⅓ `keep`). All 18 examples are verbatim CC0 SE text, string-checked.
- H14/H16 default moves to off until Call 2 examples exist. Entail precision < 0.9 on the gold set ⇒ overnight facts become "proposed" only.

## 2026-11-26: Sprite, corpus and vocabulary audit (research/09, docs/VOCABULARY.md)

- **LPC:** use a part only if its licenses include CC0 or OGA-BY 3.0 (11,628 of 13,915). A Credits screen is generated from CREDITS.csv for bundled parts. Gaps: formal/magic hats, robes, vests, monocles, muscular build → mapped to the nearest part or left out.
- **Styles:** LPC 64 px is the default; Kenney Roguelike Characters 16 px is an optional "tiny" style. Backdrops are Kenney Tiny Town/Tiny Dungeon/1-Bit tiles at 4×. Kenney vector packs aren't used.
- **Corpus source:** Standard Ebooks feeds need a patron login, so the title list comes from SE's public GitHub repos + Wikidata death/pub years. 696 PASS now; the 377 CHECK titles that lack only a pub year need a second source before shipping.
- **Michael's own books:** every PD-passing text in them already exists as a clean SE edition, so the corpus uses the SE files, never his copies (theirs carry copyrighted introductions).
- **Vocabulary rule:** identity/body traits (skin, body base, build, pregnancy, disability, ethnicity, religion) are **author-only**: never extracted or inferred. No personality/motive/arc attributes. No fallacy verdicts.

## 2026-11-26: Guided output probe (research/08-mlx-guided-probe.md)

- ✅ MLXGuidedGeneration builds with CLT; 100% schema-valid JSON; ~1–3 s per sentence. Use `freshMatcher()` per call (the constraint is single-use). Pre-warm the grammar compile (~2 s) in the background.
- **Few-shot examples with empty answers are mandatory.** Without them the constrained output got worse (no-ops, wrong categories, "fixing" clean sentences).
- **Split the roles: rules find the span + category, and the model only proposes options for that span.** The model's category labels are unreliable. The model flags spans itself only for the LLM-only habits (tone, reference, abstract subject).
- Guided calls can't take a forked prefix cache in 3.33.0, so the per-sentence prompt stays short (rules + examples + sentence).

## 2026-11-26: Qwen3.5-4B runs in Swift via MLX, no Xcode (research/07-mlx-llm-probe.md)

- ✅ Real generation on M1 Pro: warm calls 1–2 s, peak about 3.1 GB, no content blocking of dark fiction. Clearly better edits than FoundationModels.
- **Pin the shader file to the exact MLX core tag:** mlx-swift 0.33.0 = MLX v0.32.4, so use mlx-metal 0.32.4 (macosx_26 wheel, SHA in research/07). A 0.32.0 metallib crashed on the Gated-DeltaNet kernel.
- Real project: **fork/vendor mlx-swift (one-line exclude patch) and mlx-swift-lm** to avoid SwiftPM's identity-conflict warning, which will become an error.
- Still over-edits clean sentences and duplicates options, so the validator and gold-set calibration stay essential.

## 2026-11-26: MLX Swift works without Xcode (research/06-mlx-no-xcode-probe.md)

- ✅ Probe: mlx-swift 0.33.0 + a one-line `exclude: "mlx-generated/metal"` patch + `swift build`, with the prebuilt mlx-metal 0.32.0 `mlx.metallib` placed next to the binary. MLX ran on the GPU at about 4 TFLOP/s. **Xcode is no longer required for any milestone.**
- → **MLX Swift (Qwen3.5-4B, Gemma 4 E4B A/B) becomes the main engine from M3 on**, not M9. FoundationModels stays as the zero-download fallback.
- Still to prove: transformer kernels in a real LLM generation (needs a ~2.5–3 GB model download; ask Michael first). Then pin the metallib by SHA-256.

## 2026-11-26: External deep-research sweep v1 folded in (research/05a-crosscheck.md)

- **Models:** Qwen3.5-4B (`mlx-community/Qwen3.5-4B-4bit`) is the default; **Gemma 4 E4B** (`mlx-community/gemma-4-e4b-it-4bit`, Apache 2.0 upstream) is the A/B alternative; Qwen3.5-9B is an opt-in "deep pass" (~30 tok/s).
- **Cache:** prefill the document prefix once, then `savePromptCache` + `fork(history:)` per call (mlx-swift-lm ≥ 3.33.0). Never trim (hybrid/sliding layers can't be trimmed).
- **Validator gains:** a whole-sentence scope diff, a length band of 0.4–1.3, a no-op upper bound, and a user "editing strictness" setting.
- **Feedback default confirmed** by Conijn et al. 2019: immediate feedback is more disruptive and gives no revision benefit.
- **Fiction:** a user-confirmable character roster conditions extraction.
- **Sprites:** select the OGA-BY grant on LPC parts; SwiftUI Canvas rendering.
- **Kept over the sweep:** no Python even for prototyping; a plain `.md` folder (not a package) for Obsidian.

## 2026-11-26: Swift/MLX baseline sweep cross-checked (research/04a-sweep-crosscheck.md)

- **Adopted:** three invariants (always chunk / engine protocol + automatic tier / Swift validator independent of tier), chunk-and-stitch overnight (~2,000-token chunks, 400 overlap), tier choice by *measured* tok/s (the M3 Pro bandwidth trap), 4B as the 16 GB model.
- **Rejected:** the claim that an `mlx-metal` SPM package makes `swift build` work (official README says the opposite); "Qwen3.5-7B" (doesn't exist; tiers use 4B / 9B / 27B); the repo name `Qwen3.5-4B-Instruct-4bit` (real: `mlx-community/Qwen3.5-4B-4bit`); `.mlpackage` style models via Python conversion (no-Python rule); BGProcessingTask (iOS API).
- **New no-Xcode lead:** mlx-swift pins MLX 0.32.0 and loads `default.metallib` from its resource bundle. The matching prebuilt 0.32.0 shader file is already on this Mac. One build-and-run test decides whether MLX works without Xcode.

## 2026-11-26: FoundationModels probe results (research/03-foundationmodels-probe.md)

- ✅ Runs on this M1 Pro with CLT only, about 1.3 s per warm call. Structured output works via **runtime `DynamicGenerationSchema`**. The `@Generable` macros need Xcode's compiler plugin, which CLT lacks.
- ❌ Structured mode's safety filter blocks ordinary dark fiction ("funeral"), even with permissive guardrails. → Engine A uses **plain-text permissive mode + a lenient JSON parser**, and the validator becomes load-bearing.
- ⚠️ Edit quality is weak: meaning-changing synonyms, wrong spans. → **MLX Swift + Qwen3.5-4B moves up from "later upgrade" to the intended main editor.** FoundationModels stays as the zero-setup fallback. Getting the free Xcode `.xip` (or proving the prebuilt-metallib route) becomes the top unblocker.

## 2026-11-26: Swift-native only, no Python (Michael)

- **No Python anywhere**, in the app or its tooling. Supersedes the Python-helper plan below.
- **v0 engine = Apple FoundationModels** (in the CLT SDK; Apple Intelligence opted in; guided `@Generable` output; no Metal compile). It must first be confirmed working on this M1 Pro (M0, step 1).
- **Upgrade engine = MLX Swift** (Qwen3.5-4B) behind the same `Engine` protocol. It needs the metallib: a free Xcode `.xip` from developer.apple.com (no App Store purchase; Michael has downloaded from that site before), or the prebuilt shader file.
- **Replacements:**
  - spaCy → NaturalLanguage POS heuristics
  - ERRANT → Swift token aligner
  - BookNLP → NL name detection + alias grouping + *conservative* attribution (named quotes or single-character scenes only)
  - MiniCheck → guided `entail` call
  - Python corpus scripts → Swift CLI
- **Trade-off accepted:** fewer and less precise grammar-pattern flags and fewer extracted traits, in exchange for never attributing a trait to the wrong character.

## 2026-11-26: No Xcode for now; design-only phase

- Michael can't get Xcode until a billing issue is resolved. **Decision: the whole roadmap is planned without Xcode.** The app builds with `swift build` + a bundling script. (The Python-helper part of this entry is superseded by the Swift-native entry above.)
- **No code yet**, by Michael's choice. The design docs v0.1 are in `docs/`.
- Gold set of Michael's own prose lives in `research/gold/` and is **git-ignored** (unpublished writing never goes to GitHub).

## 2026-11-26: What the research sweep forces (full list: research/01-sweep-report.md §Executive summary)

- **Build path:** v0 runs the model in a separate **Python MLX helper** next to the app (MLX Swift can't compile its GPU shaders without Xcode). Target later: install Xcode once and switch to MLX inside the app. Alternatively, test reusing the shader file the pip package ships. (Superseded, see the entry above: no Xcode.)
- **Default model:** Qwen3.5-4B, 4-bit, thinking mode off. 9B is too tight on 16 GB.
- **No-composition rule:** the model returns a JSON quote of the span plus edit options. A code validator then checks the anchor, size, new names/numbers/sentences, and new content words; optionally, only edits most samples agree on are kept. Every rejection is logged, which gives an audit trail.
- **Feedback:** no flags while drafting by default. Notes appear at natural breaks or on request, in the margin, never in red. Hedges are flagged only when stacked.
- **Public-domain corpus:** published ≤1930 AND author/translator died ≤1955. Primary source is Standard Ebooks (CC0); Project Gutenberg texts only with every PG reference stripped. Retrieval ranks by style features first, then keyword search (BM25); embeddings only break ties.
- **Fiction:** BookNLP handles characters and coreference, not the LLM. The LLM fills only narrow per-scene attributes, always quote-first, and each claim is checked by a small fact-checking (MiniCheck-class) model. Sprites use only CC0 (Kenney) and OGA-BY LPC parts. Unstated traits show as "unspecified".
- **Overnight job:** LaunchAgent + `caffeinate`, checkpointed scene by scene, with a catch-up run on app launch. It pauses when the Mac runs hot.
- **Essay mode:** inventories and checks coverage only. Fallacy hints are off by default and worded as questions, never verdicts. Maps are stored as Argdown.
- **Editor/storage:** NSTextView on TextKit 2, one file per chapter or scene, Markdown files plus a GRDB SQLite sidecar, git snapshots (not NSFileVersion). Apple's Writing Tools are turned off in the editor.

## 2026-11-26: Brainstorm round 2 (Michael's answers)

- **Modes:** fiction AND nonfiction/essay.
  - Fiction → sprite **storyboard** of scenes.
  - Essay → **argument map**. It brings over the core functions of the debate-analysis project, without the live-streaming and video-debate features.
  - ⚠️ No source for the debate project was found on disk (`/Volumes/ExtSSD/Claude/Projects/Debate moderation dashboard` is empty) or in past Code sessions. Michael needs to confirm which core functions to bring over. Default assumption: claim/evidence/warrant breakdown, fallacy and weak-link flagging, rebuttal/counter-claim tracking, and argument-structure visualization.
- **Avatars:** both. One sprite per character, plus an author avatar that moves through the storyboard as writing progresses.
- **Research:** run the deep sweep in this session, then write a focused follow-up prompt for Claude Science.
- **New feature: overnight processing.** A scheduled local batch job reads the day's writing and builds or updates **story notes** and **character sheets** (essay mode: claim inventory / argument notes).
  - Tension with the no-composition rule: these are *derived analysis*, not prose. Constraint: every entry must be **extractive and cited**. Each line traces back to the author's own text (character trait → quoted line + location). There are no invented backstory, suggestions, or "what could happen next."

## 2026-11-26: Brainstorm round 1

- **Hard rule:** the model writes nothing except self-contained spot corrections for a flagged span. This is enforced in code, not just in the prompt:
  1. Structured output only (constrained decoding to a schema: span, category, 2–3 replacement options, example reference).
  2. A validator rejects options that spill past the span, add new content or proper nouns, or exceed a length ratio.
  3. Public-domain examples are **retrieved from a bundled, verified PD corpus** (never from model memory), shown with the real source.
- **Not a coach:** no praise, streaks, goals, scores, or lectures. Margin marks only; one-key dismiss; categories can be muted.
- **Two-layer feedback:** deterministic linters on every keystroke (instant) + an MLX model at sentence end or on pause (tone/judgment). Loudness setting: live / on pause / on demand.
- **Habit profile:** a local record of the author's recurring patterns, used only to rank what gets flagged. It's never shown as stats.
- **Sprites:** a fixed pixel-art parts kit (paper-doll compositing) driven by extracted scene facts. No image generation.
- **GUI:** SwiftUI + TextKit 2, soft default palette, fully themeable (fonts, spacing, margins, panel layout), panels collapsible or hidden.
