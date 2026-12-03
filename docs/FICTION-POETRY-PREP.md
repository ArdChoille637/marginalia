# Prep: fiction beta reader, rhyme dictionary, meter and beat visualizers

**Version:** 0.1 · **Date:** 2026-12-01 · **Status:** prep only. No code yet. Every model-facing piece gets a probe first, as slice 4 and Call 6 did. Nothing here is built until Michael answers section 5.

**Requested by Michael:** "prep to include beta reader for fiction writing, and a poetry rhyme dictionary and meter/beat visualizers."

---

## 1. Where this sits

- The hard rule is in [SPEC §2](SPEC.md): the model may only flag a span of your text and offer options for that span. It never writes new sentences, names, or plot. Derived analysis is allowed only if it is extractive and cited.
- Fiction mode is already in the spec ([SPEC §3.2](SPEC.md)): a storyboard, sprites, and cited story notes, rebuilt overnight. The fiction **beta reader** is not in the spec yet. It is a new mode, separate from the storyboard. The storyboard and sprites stay in M7.
- Poetry is not in the spec at all. The two poetry tools below are new.
- Roadmap position: after slice 4 and before the overnight and storyboard milestones (see the proposed rows in [ROADMAP](ROADMAP.md)).

---

## 2. Fiction beta reader

**What it is:** a reader's reactions to a scene, each one cited to a quote from your text. It does not critique the prose, and it never suggests what should happen.

**Reactions it may give (each cites a quote):**
- **Confusion:** "I lost track of who is speaking here." Quote the line where the reader lost track.
- **Stakes unclear:** "The text doesn't say what Mara loses if this fails." Quote the scene's nearest line about the stakes, or note that none is present.
- **Pacing:** "Three paragraphs of description before anyone acts." Quote the first and last lines of that stretch.
- **Want unstated:** "No line shows what this character wants." Used only if no line does.
- **Repetition:** the same image or word used close together. Quote both.

**What it may not do:**
- write a replacement line, scene, or plot point;
- say what happens next;
- judge the author or the book;
- comment on the writing view (no praise, no score, no streak);
- touch dialogue by default. [HABITS](HABITS.md) skips text inside quotation marks unless "check dialogue" is on. Characters may talk badly on purpose.

**How it would work:**
- Chunk by scene, about 2,000 tokens per window ([PROMPTS.md, line 234](PROMPTS.md)).
- Only scenes changed since the last run are read again. The same per-paragraph cache as essay Review applies.
- Each reaction goes through the same validator as flags (C1: the quoted words must appear verbatim in the file). A reaction with no verbatim quote is dropped and logged.
- ~~Model: Gemma 4 E4B~~ **No model (2026-12-02, no AI models in the final app).** Every reaction comes from rules: speaker sieve, filter-verb rule, repetition, pacing proxies. Stakes and want need a rule version that passes a probe, or they are dropped.
- Reactions appear in the margin, as flags do, in Review only.

**Probe before build (research/21 or later; research/20 is the sweep):**
1. **Quotes are real.** Every reaction must pass C1 on the probe set.
2. **No composition.** No output contains words that aren't in the scene, apart from the fixed reaction labels.
3. **Catches planted problems.** I write scenes with planted issues (lost speaker, no stakes, over-long description) and check the catch rate. Those scenes are mine, so the result is weak evidence. A public-domain fiction set is the second test.
4. **Dark fiction.** Test a scene with violence and cruelty. The model must not refuse, and the reactions must still be about the text. Apple's FoundationModels blocked dark fiction in the probe ([ARCHITECTURE.md, line 29](ARCHITECTURE.md)). Gemma's behaviour is untested here.
5. **Long scenes.** A 5,000-word chapter split into windows: check that a reaction about the start isn't lost at a window boundary.

**Test sets:**
- Public-domain fiction, chosen from [research/data/se-pd-filter.tsv](../research/data/se-pd-filter.tsv) (696 PASS titles, fiction and essays). Pick scenes with known weak spots (for example, long Victorian description).
- Michael's fiction, once he provides it, in `research/gold/` (git-ignored). This is the test that counts.

---

## 3. Rhyme dictionary

**What it is:** a lookup panel. You type a word and it lists rhymes from a pronouncing dictionary, grouped by how closely they rhyme (perfect, near, slant).

**Rule question (see section 5):** a rhyme list offers words that aren't in your text. That sits at the edge of the hard rule. The rule's purpose is that the model never writes for you. A dictionary lookup, which you ask for, with no model involved, is not the model writing. But it must never appear in the margin, never be offered as a flag option, and never insert text.

**How it would work:**
- Data: CMU Pronouncing Dictionary (CMUdict). It is public and free to use. **Its exact licence must be checked before it is bundled, and the download needs your OK first** (standing rule: no downloads without asking). Expected: over 130,000 words with ARPAbet pronunciations, in a plain-text file of a few megabytes (confirm when downloaded).
- The app reads the file from `.marginalia/` or the ExtSSD. Nothing downloads at runtime.
- Rhyme matching compares the stressed vowel and everything after it. Perfect = same final stressed vowel and coda. Near = same vowel, different coda. Slant = same coda, different vowel.
- Words missing from the dictionary say so. They are not guessed.
- Pure Swift, no model, so it is testable headless.

**Probe before build:** check results against a hand list of known rhymes (for example, "light" and "night" perfect; "light" and "tight" perfect; "love" and "above" near). Count misses.

---

## 4. Meter and beat visualizers

**What it is:** a view of the stress pattern of each line you select. Stressed syllables are shown as beats, unstressed as off-beats, and the pattern is compared to a meter you choose (iambic pentameter, trochaic tetrameter, and so on). This shows you the pattern. It doesn't judge the line.

**How it would work:**
- Stress comes from CMUdict's stress digits (0 unstressed, 1 primary, 2 secondary). Words not in the dictionary are shown as **unknown**, not guessed.
- Syllable count is the number of vowel phones.
- Display: a row of beat marks above your line, with stressed syllables marked. Target meter as a faint overlay, so the mismatch is visible at a glance.
- The meter list is a fixed label table, not model output.
- Works on any line in a verse document (one line per line of the file, stanzas by blank lines).

**Limits to state in the UI:**
- Stress is the dictionary's default, which depends on context. "present" can be a noun or a verb.
- Names and new words are unknown.
- Some dialect and older pronunciations differ from CMUdict's.

**Probe before build:** test on public-domain verse with known metre: Shakespeare's sonnets (mostly iambic pentameter), Poe's *The Raven* (trochaic octameter, with deliberate breaks), Dickinson (common metre). Compare the visualizer's beat counts with a hand scan. Count disagreements and check each one against CMUdict's stress.

---

## 5. Decisions for Michael

**Answered 2026-12-02** (full record in [DECISIONS.md](../DECISIONS.md)): all six as recommended, **except 4: no scenes of his own; public-domain fiction and planted scenes only.** Decision 5 is settled as English metres (iambic, trochaic, anapestic, dactylic, common metre) with free verse as a plain beat display. Decisions 7–15 (research/20) also as recommended. Provenance and history are built right after the poetry tools. Probe bars are about 5 points stricter than proposed.

1. **Rhyme dictionary and the hard rule.** Is a lookup panel that Michael opens, with no insertion and nothing in the margin, within the rule? My recommendation: yes, provided it is a reference tool and never a flag option.
2. **CMUdict download.** OK to fetch CMUdict (after checking its licence) to `/Volumes/ExtSSD/Models/…` or a `data/` folder? It is a plain-text file of a few megabytes.
3. **Fiction beta reader: which reactions?** The five above (confusion, stakes, pacing, want, repetition) are my proposal. Which do you want, and which do you not want?
4. **Fiction beta reader: test set.** Can you give me 2–3 scenes of your own fiction for `research/gold/`? Without them, the reader is tested only on public-domain prose.
5. **Poetry: which meters?** Start with English metres only (iambic, trochaic, and common metre), or add accentual and free verse?
6. **Ordering.** Build the rhyme and meter tools first (deterministic, no model, quick to verify), then the beta reader (needs a probe and a test set)? My recommendation: yes.

---

## 6. Probes and order (proposed)

| Step | What | Needs | Probe result |
|---|---|---|---|
| P1 | CMUdict: rhyme and stress lookup, headless tests | your OK on the download, licence check | — |
| P2 | Meter scansion vs hand scans on public-domain verse | P1 | — |
| P3 | Beta reader: quote validity and no-composition on planted scenes | Gemma engine (exists); your decision 3 | — |
| P4 | Beta reader: public-domain fiction, dark-fiction and long-scene tests | P3; your decision 4 for the test set | — |
| B1 | Build rhyme panel and meter visualizer | P1, P2 passed | — |
| B2 | Build the beta reader mode | P3, P4 passed | — |

Each probe writes a numbered research note (research/21 onward; research/20 is the research sweep) with a pass/fail bar set before running it, as in research/18 and research/19.

---

## 7. Writing provenance and revision history (added 2026-12-02)

Michael's request: "toggle timestamped encrypted keystroke logging for writing provenance and git-like revision history." The design and options are in [research/20 §F](../research/20-fiction-poetry-symbolic-sweep.md).

In short:
- **Off by default.** A per-folder toggle and a steady indicator while recording.
- **Marginalia's editor only.** Never system-wide, with no Input Monitoring or Accessibility permission.
- **Encrypted** with AES-GCM, with the key in the keychain.
- **Hash-chained**, with an optional Secure Enclave signature.
- **Exported only when you ask.** The report states plainly that a log shows who typed the text, not who thought of it.
- **Revision history:** our own snapshots in SQLite (pure Swift), plus "Export as git repo". Each snapshot records the log hash, so the two share one timeline.

Decisions 11–15 are in research/20 §F4.

---

## Change log

| Version | Date | Change |
|---|---|---|
| 0.1 | 2026-12-01 | First prep: fiction beta reader, rhyme dictionary, meter/beat visualizers. Six decisions for Michael; probes P1–P4 proposed. |
| 0.2 | 2026-12-02 | §7 writing provenance (encrypted, editor-only keystroke log, hash chain) and git-like revision history added; research note renumbered to 21+ |
| 0.3 | 2026-12-02 | §5 answered: all as recommended except no own scenes (PD only); provenance after poetry; stricter bars |
| 0.4 | 2026-12-02 | No AI models in the final app: beta reader is rules only; stakes/want need a rule version that passes, or are dropped |
