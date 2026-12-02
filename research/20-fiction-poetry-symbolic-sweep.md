# Research sweep: fiction beta reader, poetry tools, symbolic and rule-based modules — 2026-12-02

**Question:** what human-coded, rule-based ("symbolic") modules, data and libraries exist for the features in [docs/FICTION-POETRY-PREP.md](../docs/FICTION-POETRY-PREP.md)? Which fit Marginalia's constraints?

**Your request:** "begin researching those features and symbolic logic human coded modules/libraries. prepare for a followup opus ultra code session to carry on with this dev project."

**The constraints that decide what fits:**
- Swift only, no Python. Python tools can serve as references only; their methods get reimplemented from the published papers.
- Licences must allow use in a private app.
- Sources must be public and unclassified.
- Nothing is downloaded without asking first.

**Status:** desk research plus two API tests run on this Mac. Nothing was downloaded and no app code changed.

---

## Summary (what to use)

| Need | Use | Licence | Confidence |
|---|---|---|---|
| Word pronunciations and stress | **CMUdict** (`cmudict.dict`, ARPAbet with stress digits 0/1/2) | BSD-style, "completely unrestricted" research or commercial use; keep the notice | High (licence file read) |
| Second pronunciation source, cross-check | **Moby Pronunciator II** (Project Gutenberg #3205); uses `'` for primary and `,` for secondary stress | Public domain (author's grant; sources give 1996 or 2001) | Medium (date conflict) |
| Syllable break points | **macOS built-in hyphenation**, `CFStringGetHyphenationLocationBeforeIndex` | Part of macOS | **Tested here: works** |
| Pronouncing words not in the dictionary | **NRL letter-to-sound rules** (Elovitz et al. 1976), ported to Swift | US Navy report, marked approved for public release with unlimited distribution | Medium (copyright status not stated outright) |
| Built-in phonemes, `NSSpeechSynthesizer.phonemes(from:)` | **Ruled out** | — | **Tested here: fails** |
| Scansion (meter) | Reimplement the published rules (Kiparsky & Hanson 1996) in Swift. **Do not port** the GPL code (Prosodic, ZeuScansion) | Our own code | High |
| Who is speaking (fiction) | Reimplement Muzny et al. 2017's two-stage sieve from the paper | Our own code | High |
| Character names | Apple `NLTagger` (`.nameType`), plus our own name-clustering rules | Part of macOS | High |
| Filter words, clichés, weasel words | Rule lists ported from **proselint** (BSD-3) and **write-good** (MIT), keeping their notices | BSD and MIT | High |
| Logic programming (unification) | **Logician** (MIT). It dates from Swift 4.0, so it needs updating, or write a small miniKanren instead | MIT; public-domain gist | Medium |
| SAT solving | None found in pure Swift. Wrap a C solver if needed; most essay checks don't need one (see C) | — | Medium |
| Argument map format | **Argdown** (already the SPEC's map format) | MIT (code) | High |
| Claim and premise marker words | Write our own CC0 list. No openly licensed lexicon was found | Ours | High |

---

## A. Poetry: rhyme and meter

### A1. Pronunciation data
- **CMUdict** ([github.com/cmusphinx/cmudict](https://github.com/cmusphinx/cmudict)).
  - The licence is BSD-style: Carnegie Mellon, 1993–2015.
  - The README says use "for any research or commercial purpose is completely unrestricted", and asks users to "acknowledge its origin".
  - The file is `cmudict.dict`; the repo also holds `cmudict.phones` and `cmudict.symbols`.
  - No version or release number is published, and the entry count wasn't stated on the page. Older releases (0.1–0.6) were public domain; 0.7a/0.7b moved to BSD ([Wikipedia](https://en.wikipedia.org/wiki/CMU_Pronouncing_Dictionary)).
  - **This is the primary source.** It needs your OK to download.
- **Moby Pronunciator II** ([Gutenberg #3205](https://www.gutenberg.org/ebooks/3205)). Public domain by the author's grant; sources disagree on 1996 or 2001. It marks primary stress `'` and secondary `,`. Use it as a cross-check and for words CMUdict lacks.

### A2. Syllables: macOS built-in hyphenation (tested on this Mac, 2026-12-02)
`CFStringIsHyphenationAvailableForLocale(en_US)` returned `true`. Results:

| Word | Hyphenation | True syllables |
|---|---|---|
| beautiful | beau-ti-ful | 3 ✓ |
| nevermore | nev-er-more | 3 ✓ |
| comparison | com-par-i-son | 4 ✓ |
| temperate | tem-per-ate | 3 ✓ |
| marginalia | mar-gin-a-lia | **5 ✗** (gives 4) |

Hyphenation points are typesetting breaks, not syllables: they avoid one-letter pieces at word ends. **Use them only as a fallback syllable estimate for unknown words, and label it as an estimate.** Syllable counts should come from CMUdict's vowel phones.

### A3. Built-in phonemes: ruled out (tested on this Mac)
`NSSpeechSynthesizer.phonemes(from:)` returned an empty string with **error −50 for all 186 installed voices** on macOS 27.3. It is deprecated and no longer works here. AVSpeechSynthesizer does not expose phonemes.

### A4. Unknown words: NRL letter-to-sound rules
- The source is Elovitz, Johnson, McHugh and Shore, *Automatic Translation of English Text to Phonetics by Means of Letter-to-Sound Rules*, NRL Report 7948 (1976), DTIC [AD-A021929](https://apps.dtic.mil/sti/pdfs/ADA021929.pdf). The cover marks it approved for public release with unlimited distribution.
- It has **329 rules** and was about **90% correct** on Brown Corpus words.
- A public-domain C version was posted to Usenet in 1985 (John Wasser), and is listed in the CMU AI Repository as "Public Domain".
- **Open question:** the rules produce phonemes but, as far as I found, **don't assign stress**. Check this in the report. If they don't, unknown words get syllables but **stress shown as unknown**, which is what the prep doc already promises.
- Port the rules from the **report**, not from GPL code.

### A5. Scansion (meter)
- **Prosodic** (Heuser, Falk and Anttila, 2010–): **GPL-3.0**, Python.
  - It uses Kiparsky & Hanson's constraints ("A Parametric Theory of Poetic Meter", *Language* 1996).
  - It was tested against 1,800 hand-scanned lines.
  - It falls back to espeak for unknown words.
- **ZeuScansion** (Agirrezabal et al. 2013/2016): **GPL**, finite-state.
  - Its paper says out-of-vocabulary words are the main source of difficulty.
- **Scandroid** (Hartman, 2005): iambic and anapestic only. Licence not verified.
- **Stanford Literary Lab:** over 80% meter classification. Not open source.
- **ML approaches** (Agirrezabal, Alegria and Hulden, COLING 2016): sequence labelling. Not needed here.

**Recommendation:** write our own scansion in Swift from the **published theory** (Kiparsky & Hanson's constraints), not by porting Prosodic or ZeuScansion, which are GPL and Python. The core is:
1. Lexical stress from CMUdict.
2. **Monosyllable rules.** CMUdict gives many function words stress 1 ("to", "and"). Demote closed-class monosyllables (articles, prepositions, conjunctions, pronouns, auxiliaries) to unstressed. Stressable monosyllables (nouns, verbs, adjectives) stay ambiguous. Apple `NLTagger` lexical classes decide which is which.
3. **Fit to a chosen meter:** align syllables to the template (iamb, trochee, anapest, dactyl, with foot counts). Count mismatches, with allowed variations (initial inversion, feminine ending, elision).
4. **Show, don't judge:** display the beat pattern and where it departs from the template. No score.

**Test material:** public-domain verse with a known meter. Shakespeare's sonnets (iambic pentameter), Poe's *The Raven* (trochaic octameter), Dickinson (common metre), Longfellow's *Hiawatha* (trochaic tetrameter). These need hand scans written for the probe, and the texts need your OK to download (Project Gutenberg).

### A6. Rhyme
Rhyme is computed from CMUdict, from the last stressed vowel to the end of the word:
- **perfect:** same last stressed vowel and everything after it;
- **near:** same vowel, different final consonants;
- **slant:** same final consonants, different vowel;
- **identical:** same word or homophone. Shown separately, since it isn't a true rhyme.

This needs no model. Test it against a hand-made list.

---

## B. Fiction beta reader: rule-based building blocks

### B1. Who is speaking (supports the "lost track of the speaker" reaction)
- **Muzny, Fang, Chang and Jurafsky, "A Two-stage Sieve Approach for Quote Attribution", EACL 2017** ([E17-1044](https://aclanthology.org/E17-1044/)).
  - Deterministic sieves: quote → speaker mention → character.
  - Average F-score 87.5 across three novels. Tuned for precision: 90.4 precision at 65.1 recall.
  - A later paper ([arXiv 2204.05836](https://arxiv.org/pdf/2204.05836v1.pdf)) found a semi-supervised approach failed to beat a rule-based baseline on literary text.
- **Plan:** implement the sieves in Swift from the paper. Run in **high-precision mode**, so the reader only says "can't tell who's speaking" when the rules really can't tell.

### B2. Character names
- Apple `NLTagger` with the `.nameType` scheme finds person names. This is built in and already used for lemmas in the probes.
- **BookNLP** (Bamman et al.) clusters name variants: Tom, Tom Sawyer and Mr. Sawyer become one character ([github.com/booknlp/booknlp](https://github.com/booknlp/booknlp)). It's Python, and its upstream licence is **not verified**; only a fork states MIT. **Use it as a design reference only;** write our own clustering rules.

### B3. Filter words and distance
- Writing guides agree on the idea but **no canonical list exists**. Lists overlap: saw, heard, felt, noticed, realized, knew, seemed, wondered, watched, decided.
- Context decides ([MasterClass](https://www.masterclass.com/articles/how-to-avoid-unnecessary-filter-words-in-your-writing)), so bare keyword matching over-flags.
- **Plan:** match a perception verb followed by a clause ("she saw that…", "he heard the…"), only in narration (not dialogue), and present it as an observation. Test it on public-domain fiction for false-flag rate before it ships, as with the essay cue screen.

### B4. Rule lists to port (with licence notices kept)
- **proselint** ([github.com/amperser/proselint](https://github.com/amperser/proselint)): BSD-3-Clause. Clichés, weasel words, redundancy and usage checks.
- **write-good**: MIT, © 2014 Brian Ford. Passive voice, weasel words, "there is/are" openings.
- **Vale**: MIT, Go. A style-rule engine with YAML rule packs; a reference for the rule format.
- These are word and regex lists, so porting means copying data with attribution, not code.

### B5. Pacing
- Ted Underwood, "Why Literary Time Is Measured in Minutes", *ELH* 85 (2018) 341–365. He measured narrative time in 250-word segments across 90 novels. Slower pace correlated with more dialogue and more concrete description. The exact formula wasn't found; the article is the source.
- **Plan:** use measurable, quotable proxies only:
  - share of dialogue;
  - length of a stretch with no action verbs;
  - sentence-length run.

  The reaction then quotes the first and last line of the stretch. The app never states a pace score.

---

## C. Symbolic logic for essays

### C1. What symbolic logic can do here
Formal logic engines only help **after** claims are turned into propositions. That extraction step is the hard part, and it's where the model already failed (research/18). The safe, useful parts:
1. **Circular support:** claim A supports B, B supports A. This is cycle detection in the support graph from the claim inventory and the argument map. Plain graph code, no solver needed.
2. **Unsupported conclusions:** a "therefore" claim with no premise attached. Marker words plus the claim inventory.
3. **Explicit self-contradiction within one sentence pair,** only where you use the same words with "not" or "no". For example, "X is safe" and "X is not safe". Exact-match rules, no model, so no false contradictions from paraphrase. This is a narrow fallback for slice 4's failed contradiction finder; it needs its own probe.

### C2. Libraries
- **Logician** ([github.com/mdiep/Logician](https://github.com/mdiep/Logician)): MIT, © 2016 Matt Diephouse. Swift logic programming with unification, constraints, and sudoku and n-queens examples. It dates from **Swift 4.0** (`.swift-version`) and needs updating for Swift 6, or vendoring and modernising.
- **miniKanren in Swift:** a public-domain gist by David Albert, and a μKanren port by CodaFi. Each is about 200 lines.
- **SwiftCSP:** pure-Swift constraint solver (backtracking, min-conflicts). Not a SAT solver.
- **No pure-Swift SAT solver and no Z3 Swift bindings were found.** If one is ever needed, wrap MiniSat's C code with SwiftPM. **Its licence hasn't been checked yet.** Nothing in C1 needs a SAT solver.

### C3. Argument structure
- **Argdown** ([argdown.org](https://argdown.org/syntax/)): code under MIT. Statements, arguments and groups; support, attack and undercut relations. The SPEC already picked it for the map.
- **Claim and premise markers:** Eckle-Kohler, Kluge and Gurevych (EMNLP 2015, [D15-1267](https://aclanthology.org/D15-1267/)) found discourse markers help tell premises from claims, though not argumentative from non-argumentative text.
  - No openly licensed marker lexicon was found. Stab & Gurevych's corpus article is CC BY-NC-ND, and the AKReF table's licence is unknown.
  - **Plan:** write our own short CC0 list: because, since, given that → premise; therefore, thus, so, hence → claim. These are ordinary English function words.

---

## D. What this means for the plan

1. **Poetry needs no model at all.** CMUdict plus Swift rules covers rhyme, syllables, stress and meter fit. It is the fastest thing to build and the easiest to verify.
2. **The fiction reader can lean on rules first.** Speaker attribution, filter words, repetition and pacing proxies are all deterministic and quotable by construction. The model (Gemma) is needed only for stakes and want, which the prep doc already routes through a probe.
3. **Symbolic logic is a small, safe addition to essays:** circular support, unsupported "therefore", and exact-negation pairs, each with its own probe. Not a logic engine over natural language.
4. **No GPL code is ported.** Methods come from papers.

## E. Open questions for Michael (added to the prep doc's six)

7. OK to download CMUdict (BSD-style) and Moby Pronunciator II (public domain) to `/Volumes/ExtSSD/Claude/marginalia-build/data/`?
8. OK to download public-domain verse from Project Gutenberg (Shakespeare's sonnets, Poe, Dickinson, Longfellow) for the scansion probe?
9. Port the NRL letter-to-sound rules for words not in the dictionary, or just show "unknown"? My recommendation: show "unknown" first, and port later if unknown words turn out to be common in your poems.
10. Add the three symbolic essay checks (C1) to the plan, each probed first?

## Sources
- [CMU Pronouncing Dictionary (GitHub)](https://github.com/cmusphinx/cmudict) · [Wikipedia](https://en.wikipedia.org/wiki/CMU_Pronouncing_Dictionary)
- [Moby Pronunciation List, Project Gutenberg #3205](https://www.gutenberg.org/ebooks/3205)
- [NRL Report 7948, DTIC AD-A021929](https://apps.dtic.mil/sti/pdfs/ADA021929.pdf) · [CMU AI Repository: eng2phon](https://www.cs.cmu.edu/Groups/AI/areas/speech/systems/eng2phon/0.html) · [Usenet 1985 posting](https://www.tuhs.org/Usenet/comp.sources.unix/1985-March/004962.html)
- [Apple: NSSpeechSynthesizer](https://developer.apple.com/documentation/appkit/nsspeechsynthesizer.md)
- [Prosodic (GitHub)](https://github.com/quadrismegistus/prosodic) · [prosodic on PyPI](https://pypi.org/project/prosodic/)
- [ZeuScansion paper](https://yadda.icm.edu.pl/baztech/element/bwmeta1.element.baztech-ca6efb02-dfd3-498a-b7f4-ca33197d8ea0/c/Agirrezabal_ZeuScansion_-_A_tool_1_2016.pdf) · [W13-1803](https://preview.aclanthology.org/moar-dois/W13-1803.pdf) · [COLING 2016 C16-1074](https://aclanthology.org/C16-1074/) · [Stanford meter project abstract](https://dh-abstracts.library.virginia.edu/works/2114)
- [Muzny et al. 2017, E17-1044](https://aclanthology.org/E17-1044/) · [arXiv 2204.05836](https://arxiv.org/pdf/2204.05836v1.pdf)
- [BookNLP](https://github.com/booknlp/booknlp)
- [proselint](https://github.com/amperser/proselint) · [write-good via Vale styles](https://docs.airbyte.com/vale-styles/write-good) · [Vale](https://pkg.go.dev/github.com/errata-ai/vale/v2)
- [Underwood 2018 discussion (CEUR)](https://ceur-ws.org/Vol-4288/paper16.pdf) · [Gingrich, *The Pace of Fiction*](https://academic.oup.com/book/42106)
- [MasterClass on filter words](https://www.masterclass.com/articles/how-to-avoid-unnecessary-filter-words-in-your-writing) · [TCK Publishing, filter words](https://www.tckpublishing.com/filter-words/)
- [Logician](https://github.com/mdiep/Logician) · [miniKanren.swift gist](https://gist.github.com/davidbalbert/dd03c945752c78f7f0a5fbac45a17c03) · [μKanren Swift gist](https://gist.github.com/CodaFi/f41549373e6011a33a8061ce17e5abfc) · [SwiftCSP](https://swiftpackageregistry.com/davecom/SwiftCSP)
- [Argdown syntax](https://argdown.org/syntax/) · [Argdown GitHub](https://github.com/argdown/argdown)
- [Eckle-Kohler et al. 2015, D15-1267](https://aclanthology.org/D15-1267/) · [Stab & Gurevych, J17-3005](https://preview.aclanthology.org/autopr/J17-3005.pdf) · [AKReF, arXiv 2506.00713](https://arxiv.org/pdf/2506.00713)
- [tex-hyphen / hyph-en-us licence file](https://mirrors.sustech.edu.cn/AOSP/external/hyphenation-patterns/TeX/en-US/hyph-en-us.lic.txt) (not needed now, since macOS hyphenation works)

---

## Addendum F (same day): writing provenance and revision history

**Michael's request:** "i also want the user to be able to toggle timestamped encrypted keystroke logging for writing Provence [provenance] and git-like revision history."

### F1. What a keystroke log can and can't prove
- **Research direction:** recent work (2025–26 preprints, not peer-reviewed) verifies the **writing process** rather than the finished text, because detectors that judge only the output are getting less reliable ([arXiv 2603.00177](https://arxiv.org/pdf/2603.00177)).
- **The limit:** typing rhythm shows *a person typed it*, not *a person thought of it*. Someone could retype model output ([arXiv 2601.17280](https://www.arxiv.org/pdf/2601.17280)). Any provenance report the app makes must say this plainly.
- **Usefulness:** keystroke logs plus text features did separate assisted from unassisted writing in a 40-student study (F1 64–96% on unseen writers), where text-only detectors were near chance ([arXiv 2511.12468](https://arxiv.org/pdf/2511.12468v1)).
- **Cryptographic attestation** (zero-knowledge proofs over hash chains) is being researched ([arXiv 2603.00179](https://arxiv.org/html/2603.00179v1)). It's out of scope here; a signed hash chain is enough for a personal record.

### F2. Design constraints (my proposal; Michael decides)
- **Marginalia's own editor only.** Edits come from the `NSTextView` delegate, the same place autosave reads. **No system-wide keylogger:** no event taps, no Input Monitoring or Accessibility permission. It records nothing outside the document being edited.
- **Off by default, a toggle per folder** (Settings and a menu item). While recording, a small steady indicator shows in the window. No blinking, no red, in line with the calm-UI rule.
- **What gets recorded:** a timestamp, the operation (insert, delete, or replace), the position, and the text inserted or removed. Paste is marked as paste, which matters for provenance. Undo and redo are marked too.
- **Encrypted at rest:** CryptoKit `AES.GCM` with a random 256-bit key kept in the login keychain. The Secure Enclave has no symmetric-key operations, so the AES key is a normal keychain item.
- **Tamper-evident:** each record carries the SHA-256 of the previous record (a hash chain). Optionally, each session is signed with a **Secure Enclave P-256 signing key**. The public key can be exported, so anyone can check the signatures ([Apple: SecureEnclave.P256.Signing](https://developer.apple.com/documentation/cryptokit/secureenclave/p256/signing/privatekey.md)). The key's `dataRepresentation` is stored as a keychain item. It only works on this Mac, unlocked.
- **Keychain prompts:** if macOS asks for keychain access, Michael clicks Allow himself. The app never works around a prompt.
- **Export:** a provenance report showing:
  - session times and active typing time;
  - the share of the text that was typed versus pasted;
  - a replay;
  - the chain check and the signatures;
  - **the limit statement from F1.**

  The report is only produced when Michael asks for it.
- **Storage:** `.marginalia/provenance/` (one encrypted file per session). It's excluded from any sync folder Michael doesn't want it in, and deletable in Settings, with a confirmation and a plain warning that deleting breaks the chain.

### F3. Revision history ("git-like")
The SPEC already plans a nightly snapshot repo in `.marginalia/` ([SPEC §5](../docs/SPEC.md)). Options for the engine:

| Option | For | Against |
|---|---|---|
| **a. Call `/usr/bin/git`** (comes with Command Line Tools) on a private repo in `.marginalia/history/` | Real git format; any git tool can read it; no new dependency | Depends on CLT being installed; spawns a process per snapshot |
| **b. Our own content-addressed snapshots in SQLite**: SHA-256 blobs, a commit table with parent, message and time | Pure Swift, no dependency, fast, easy to encrypt with the same key | Not readable by git tools without an exporter |
| **c. libgit2 via a Swift wrapper** | Real git in-process | **GPLv2 with linking exception.** OK for linking, but a C dependency with licence nuance ([libgit2 licence](https://docs.netgate.com/tnsr/en/latest/licensing/gplv2-libgit2.html)). Ask first |

**Recommendation:** **(b)** for the in-app history, with an "Export as git repo" button that writes a real repo through (a) when asked.

**Snapshot points:**
- on save after a pause;
- on switching to Review;
- on a named checkpoint (⌘S with a name);
- nightly.

**History view:** a list of versions per file with a word-level diff (removed struck through, added underlined) and "Restore this version", which saves the current text as a version first.

The provenance log and revision history share the timeline: each snapshot records the hash of the keystroke log up to that point. So the history also proves which keystroke sessions led to each version.

### F4. Open questions for Michael
11. **Scope:** Marginalia's editor only, with no system-wide logging? *Recommend: yes, editor only.*
12. **Granularity:** every keystroke, or edits batched per second? *Recommend: per-second batches with exact text.* That gives the same provenance in a smaller file.
13. **Signing:** sign sessions with a Secure Enclave key so others can check the report? *Recommend: yes, optional, off by default.*
14. **History engine:** (b) own snapshots plus "Export as git repo"? *Recommend: yes.*
15. **Who sees the report:** export only when you ask, never automatic? *Recommend: yes.*
