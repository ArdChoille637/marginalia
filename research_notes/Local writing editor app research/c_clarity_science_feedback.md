# Clarity science and feedback timing/intrusiveness for a local writing editor

Research date: 2026-11-26. Scope: (1) evidence-backed catalog of muddling writing habits, tagged by how each can be detected, and (2) evidence on when and how to give feedback without breaking flow, with attention to autistic/ADHD writers and compulsive self-editors. Method: web search plus one primary-source PDF (Iqbal & Horvitz CHI 2007), read in full. Most other findings come from abstracts or search excerpts. Quality notes are inline. Unclassified public sources only.

Detection tags used below:
- **[DET]**: deterministic (regex, word list, POS tagger, dependency parse). Can run locally with no LLM.
- **[DET-noisy]**: can be detected deterministically, but often fires when it shouldn't (low precision), or the flag needs context to judge.
- **[LLM]**: needs semantic or pragmatic judgment.

## Q1. Which writing habits muddle communication, and what is the evidence for each?

### Takeaway
The empirical science is thinner than style guides suggest. Strong lab evidence exists for only three things:
- **Long-distance dependencies make sentences harder to process.** This covers a long subject before the verb and a buried main clause (Gibson's Dependency Locality Theory, DLT).
- **Needless long words lower readers' judgments of the author.** The cause is lost processing fluency (Oppenheimer 2006).
- **Hedging's effect depends on context.** Some hedges help credibility and some hurt it.

Most of the rest of the catalog (nominalization, agentless passive, throat-clearing, redundancy) rests mainly on expert consensus (Williams, Pinker, the Federal Plain Language Guidelines). Where experiments exist, they often show slower reading with no loss of comprehension.

### Cited Findings

**Long-distance dependencies (long subject before the verb, buried main clause, sentence sprawl)**
- Gibson's DLT ties sentence complexity to how far apart dependent syntactic heads are. Distance is counted as the number of new discourse referents in between. DLT separates storage cost (heads still to be completed) from integration cost, which grows with dependent-to-head distance — [Grodner & Gibson 2005, Cognitive Science](https://www2.bcs.rochester.edu/sites/fjaeger/teaching/LabSyntax2006/readings/Grodner_Gibson_Cog_Sci_2005.pdf); [Warren & Gibson 2002, Cognition](https://tedlab.mit.edu/tedlab_website/researchpapers/Warren_&_Gibson_2002_Cogn.pdf)
- Locality effects appear in reading times. The largest difficulty falls on the verb of object-relative clauses — [Levy, Fedorenko & Gibson 2013, JML](https://www.mit.edu/~rplevy/papers/levy-fedorenko-gibson-2013-jml-clean.pdf)
- The theory is contested. Expectation-based surprisal theory competes with DLT. Lossy-context surprisal (Futrell, Gibson & Levy 2020) can reproduce DLT's locality effects, and memory-based and expectation-based accounts make opposite fine-grained predictions in some contexts — [Futrell, Gibson & Levy 2020](https://tedlab.mit.edu/tedlab_website/researchpapers/futrell%20gibson%20&%20levy%202020.pdf); [Levy et al. 2013](https://www.mit.edu/~rplevy/papers/levy-fedorenko-gibson-2013-jml-clean.pdf). Quality: high. This is a peer-reviewed psycholinguistics literature spanning decades. The locality effect is robust, but the mechanism is debated.
- Plain-language practice puts a sentence-length ceiling at about 20 words. The National Archives says to "use short sentences as much as possible". Washington State's 2024 guidelines say fewer than 20 words. The UHD plain-English material targets an average of 20 — [National Archives 10 principles](https://www.archives.gov/open/plain-writing/10-principles); [Washington Governor plain language guidelines](https://governor.wa.gov/node/61737); [UHD IPERS principles](https://www.uhd.edu/documents/academics/humanities/news-community/institute-plain-english-research-study/ipers-plprinciples.pdf). Quality: guidance, not experimental thresholds.

**Needless complexity and jargon (processing fluency)**
- Oppenheimer, "Consequences of Erudite Vernacular Utilized Irrespective of Necessity" (Applied Cognitive Psychology, 2005 online / 2006 print). Swapping long words for shorter synonyms in grad-school applications and thesis excerpts raised readers' ratings of the author's intelligence. Mediation analysis pointed to reading difficulty (fluency) as the mechanism. The author stresses the effect concerns needless long words, not long words in general — [ScienceDaily 2005](https://www.sciencedaily.com/releases/2005/10/051031075447.htm); [EurekAlert](https://www.eurekalert.org/news-releases/808085); [paper record](https://zendy.io/title/10.1002/acp.1178). Quality: peer-reviewed, multiple experiments, student samples. Won a 2006 Ig Nobel.

**Nominalization ("zombie nouns"), abstract subjects, character/action mismatch**
- Style guidance (Williams' tradition, as taught by Purdue OWL): turn nominalizations back into verbs and put the agent in subject position — [Purdue OWL: Nominalizations and Subject Position](https://owl.purdue.edu/owl/multilingual/multilingual_students/nominalizations_and_subject_position.html)
- Eye-tracking on German legal text found nominalizations are read significantly longer than other nouns — [Wolfer, Freiburg Legalese Reading Corpus, Language Science Press](https://langsci-press.org/catalog/view/108/298/512-1)
- In an Italian eye-tracking study (N=40; 2025 conference abstract), comprehension was at ceiling, with no differences between nominalized and verbal forms. Reading differences showed up only at question time, which the authors read as harder integration — [Venagli et al. 2025](https://tmalsburg.github.io/ComprehensionWorkshop/abstracts/VenagliEtAl2025)
- Balling (2018), "No Effect of Writing Advice on Reading Comprehension" (eye-tracking), found that applying plain-language advice did not measurably improve comprehension. She cites an earlier study in which recall of important ideas was better with fewer nominalizations — [Balling accepted manuscript, CBS](https://research-api.cbs.dk/ws/files/57294517/laura_winther_balling_no_effect_acceptedmanuscript.pdf)
- Overall: nominalizations slow reading but often do not reduce comprehension accuracy. The evidence is mixed and the samples small.

**Agentless passive and "use you" / pronouns**
- The Federal Plain Language Guidelines memo guidance says to write in active voice and use "you" and other pronouns — [plainlanguage.gov memo guidelines](https://plainlanguage.gov/about/history/memo-guidelines/); [Federal Plain Language Guidelines PDF (KY DOR mirror)](https://revenue.ky.gov/DOR%20Training%20Materials/Federal%20Plain%20Language%20Guidelines.pdf)
- Digital.gov's rationale is that active voice removes ambiguity about who is responsible — [Digital.gov Plain Language Guide](https://digital.gov/guides/plain-language/writing)
- Quality: government consensus guidance. No experiments on passive comprehension were found this session.

**Hedging and stacked qualifiers**
- Holtgraves (2005) tested hedges, hesitations and tag questions. Under high message relevance, "powerless" markers produced less favorable attitudes — [Hedges, Tag Questions, Message Processing, and Persuasion (USM)](https://aquila.usm.edu/fac_pubs/437)
- Hosman & Siltanen (2011) found that tag questions interacted with argument quality to affect perceived power and credibility — [Typeset summary](https://typeset.io/pdf/the-role-of-different-markers-of-linguistic-powerlessness-in-39a55n7yfo.pdf)
- Oba & Berger (Wharton): the type of hedge matters. Higher-likelihood hedges ("likely") and personal-perspective hedges ("I think") made speakers seem more confident and increased persuasion. The effect weakened when the communicator lacked domain relevance. The authors note the older literature is inconsistent: O'Barr (1982) found hedges reduce credibility, while Meyer (1997) found they can strengthen a claim — [Wharton Knowledge](https://knowledge.wharton.upenn.edu/article/can-hedging-make-you-a-better-communicator/); [MSI working paper](https://msi.org/working-paper/the-persuasive-impact-of-different-types-of-hedges/). Quality: the search summary called this a 2024 working paper, not yet peer-reviewed.
- Collins & Hahn (2019) found no clear evidence that hedging protects a speaker's reputation when a low-probability claim turns out wrong — [Collins et al. "We Might Be Wrong" (AAM)](https://gala.gre.ac.uk/id/eprint/28091/7/28091%20COLLINS_We_Might_Be_Wrong_%28AAM%29_2019.pdf)
- In health news, hedging's effect on credibility was not mediated by perceived uncertainty (Zhang dissertation) — [core.ac.uk](https://core.ac.uk/download/354428782.pdf)

**Redundancy, weasel words, throat-clearing, clichés**
- write-good is a self-described "naive linter". Its checks: passive, lexical illusions (repeated words such as "the the"), weasel words, "so" openers, "there is/are" openers, adverbs, wordy phrases, clichés, and E-Prime (off by default). It grew from Matt Might's shell scripts — [write-good on GitHub](https://www.github.com/btford/write-good); [Matt Might's scripts](https://matt.might.net/articles/shell-scripts-for-passive-voice-weasel-words-duplicates)
- No experimental evidence on throat-clearing openers or redundancy as such was found. The case against them is expert consensus only.

### Catalog with detection tags

| Habit | Evidence strength | Detection | How to detect / caveat |
|---|---|---|---|
| Sentence sprawl (too many words) | Moderate (DLT, plain-language consensus) | [DET] | Token count per sentence, with a threshold near 20–25 words. Flag the outliers, not the average. |
| Long subject before the main verb / buried main clause | Strong (DLT) | [DET] with a dependency parser; [DET-noisy] with POS only | Count tokens from sentence start to the root verb, or the subtree size of the nsubj. A dependency parse gives a crisp metric. Sentence-splitting errors add noise. |
| Center embedding / long dependency distance | Strong (DLT) | [DET] (parser) | Maximum or total head–dependent distance. Parser accuracy drops on exactly the messy sentences you want to catch. |
| Nominalization | Weak–moderate (slower reading, comprehension often unchanged) | [DET-noisy] | Suffix list (-tion, -ment, -ance, -ity, -ness) plus a noun POS tag. Many true nouns ("station", "government") cause false positives. Judging whether a nominalization hides an action works better as an [LLM] check, or with a derivational lexicon (e.g., NomBank / a verb-nominalization list). |
| Abstract subject / character not the subject | Expert consensus (Williams) | [LLM] | You can tag whether the subject is abstract (e.g., WordNet supersense), but deciding who the "real" character is needs semantics. |
| Agentless passive | Consensus | [DET] for detection; [LLM] for "is it bad here?" | Use the dependency labels nsubjpass/auxpass. "No by-phrase" makes it agentless. A regex (be-verb + -ed/-en) produces known false positives: Yoast documents misfires such as "left" as a noun and auxiliaries from different clauses — [Yoast false positives](https://yoast.com/help/false-positives-english-passive-analysis/). Whether a passive is appropriate (unknown agent, scientific convention) needs judgment. |
| Hedging (lexical) | Mixed, context-dependent | [DET] to find; [LLM] to judge | Word list (might, perhaps, somewhat, arguably, it seems). Because some hedges help credibility (Oba & Berger), flag only density or stacking, never every single hedge. |
| Stacked qualifiers / intensifiers ("very really quite") | Consensus | [DET] | Adjacent adverbs from an intensifier/qualifier list, or a count per sentence. |
| Throat-clearing openers ("It is important to note that", "In order to") | Consensus | [DET] | Phrase list anchored to the start of the sentence. High precision. |
| Expletive openers ("There is/are… that") | Consensus | [DET] | write-good's "there is" check. |
| Redundant pairs/phrases ("each and every", "past history") | Consensus | [DET] | Phrase list (proselint/write-good style). High precision. |
| Repeated word (lexical illusion) | n/a (typo) | [DET] | Regex `\b(\w+)\s+\1\b`. Near-perfect. |
| Needless long words / jargon | Strong for perception (Oppenheimer) | [DET-noisy] | Syllable count plus a word-frequency list (rare words). Whether jargon is needless depends on the audience: [LLM]. |
| Tone drift (register shifts inside a document) | No direct evidence found | [LLM] | Could be approximated with formality-classifier scores per paragraph, but judging whether a shift is wrong is semantic. |
| Curse of knowledge / undefined terms (Pinker) | Consensus | [LLM] | An acronym used before it is defined is partly [DET] (first occurrence without a parenthetical expansion). |

### Inferences
- An app built on this evidence should give the most weight to the parse-based metrics: subject-to-verb distance, dependency distance, sentence length. These have the best science and are fully deterministic.
- Nominalization and passive flags should be soft, or turned off by default. The experiments show reading-speed costs without comprehension loss, and naive detectors fire falsely.
- Hedge feedback should flag only stacking or density, never single hedges. Some single hedges increase persuasion.

### Gaps
- Apple's NaturalLanguage framework (NLTagger) provides POS and lexical-class tagging, but as far as I know it has no dependency parser. If so, subject-to-verb distance on-device would need spaCy/Stanza (Python) or a CoreML-converted parser. I did not verify the current Apple docs this session, so confirm before relying on it.
- Vale (YAML rule styles such as write-good, proselint, Microsoft, Google) is regex/token-based. Its rule mechanics were not fetched this session.
- Pinker's "The Sense of Style" (2014) and Williams' "Style: Lessons in Clarity and Grace" were not retrieved from primary or publisher sources here. Their principles (curse of knowledge, zombie nouns, characters as subjects and actions as verbs, old-to-new information flow) appear above only through secondary teaching sources such as Purdue OWL.
- I found no controlled precision/recall benchmark for passive, nominalization or hedge detection by write-good, proselint, Vale or Grammarly ([search confirmed none](https://yoast.com/help/false-positives-english-passive-analysis/)). The app would need its own labeled-sample evaluation.

## Q2. How precise are deterministic tools at detecting these habits?

### Takeaway
No published precision figures exist for the popular prose linters. The tools' own design documents say false alarms are the main cost. The proselint project explicitly prefers silence to a wrong flag.

### Cited Findings
- proselint scores itself as TP × (TP/(TP+FP))^k, penalizing imprecision. The docstring gives an example with k=2: 100 true hits plus 10 false positives scores 81. The project says the harm of a wrong flag outweighs the benefit of a right one — [proselint score.py (Debian source, v0.8.0)](https://sources.debian.org/data/main/p/python3-proselint/0.8.0-1/proselint/score.py)
- proselint ships some checks off by default because they produce too many false alarms — [proselint GitHub issue #1155](https://www.github.com/amperser/proselint/issues/1155)
- Its changelog records fixes that cut false positives in specific checks (e.g., uncomparables, misc.but) — [proselint changelog](https://data.safetycli.com/changelogs/proselint)
- write-good calls itself a "naive linter for English prose" — [write-good](https://www.github.com/btford/write-good)
- Passive detection by pattern (auxiliary + participle) misfires across clauses and on noun homographs — [Yoast](https://yoast.com/help/false-positives-english-passive-analysis/). Microsoft has documented that Word's readability statistics could report an inaccurate passive-sentence percentage — [Microsoft support 273900](https://support.microsoft.com/en-us/help/273900)
- Informal tool comparisons caught only 2–3 of 6 passive sentences — [Elite Content Marketer](https://elitecontentmarketer.com/?p=3254). Quality: tiny informal sample, vendor-adjacent.
- A SciPy proceedings paper names a low false-discovery rate as a key factor in linter usefulness — [SciPy proceedings](https://proceedings.scipy.org/articles/Majora-629e541a-00d.pdf)

### Inferences
- Rough precision ordering, from my own reasoning rather than measured figures:
  1. Phrase lists and repeated words: very high.
  2. Dependency-labelled passive: high.
  3. Sentence length: definitionally exact, but the threshold is arbitrary.
  4. Suffix-based nominalization: low.
  5. Regex passive: moderate.
  6. Hedge flags: high lexical precision, but only some of what they flag is actually a problem.
- For a calm-by-design editor, aim for high precision over recall (follow proselint's stance). Suppressing low-confidence flags matters most for compulsive self-editors (see Q4).

### Gaps
- There is no gold-standard corpus for these style habits. Precision has to be measured in-house on the user's own text.

## Q3. When should feedback be delivered (immediate vs. delayed), and how much do interruptions cost?

### Takeaway
Interruptions carry real, sometimes large resumption costs. The size depends on when they arrive (mid-task is worst; boundaries are cheaper), how relevant they are, and whether context cues stay visible. For writing feedback specifically, the head-to-head evidence on immediate vs. delayed automated feedback is thin and shows no timing advantage. Overall, the science favors batching feedback at natural breakpoints or on demand over live interruption.

### Cited Findings
- **Iqbal & Horvitz, CHI 2007 field study** (primary source, read in full — [PDF](https://www.erichorvitz.com/CHI_2007_Iqbal_Horvitz.pdf)). Logged real users for two weeks (974 sessions, mean 2 h).
  - **Immediate responses:** 40.8% of email alerts were answered immediately. Those immediate responses were followed by an average of 16 min 33 s (SD 27 min 20 s) before users returned to the suspended task's state.
  - **Time away:** time spent on the diversion averaged 9 min 33 s after email alerts and 8 min after IM.
  - **Extreme delays:** 27% of task suspensions led to more than two hours before resumption. Users blamed lost context.
  - **Context cues:** suspended windows less than 25% visible took significantly longer to return to than windows more than 75% visible. Keeping context visible is a resumption cue.
  - **Cascading:** after an alert, users often visited several other applications before returning.
- **Cutrell, Czerwinski & Horvitz (2001):** interruptions during the evaluation phase of a task lengthened completion times more than interruptions in other phases. Task-irrelevant interruptions took longer to process and to resume from — [erichorvitz.com summary](https://erichorvitz.com/disruptmemory.htm); [Interact 2001](https://www.microsoft.com/en-us/research/wp-content/uploads/2016/02/Interact2001Messaging.pdf)
- **Iqbal & Horvitz (CSCW 2010):** users see email notifications as disruptive yet keep them on for awareness. The authors argue for balancing costs and benefits — [CSCW 2010](https://www.erichorvitz.com/shamsi_iqbal-eric_horvitz_cscw_2010.pdf)
- **Brumby et al.:** a longer resumption lag can reduce post-interruption errors, so a lag is not pure waste — [Interruption science overview](https://www.Wikipedia.com/wiki/Interruption_science) (secondary)
- **Gloria Mark:**
  - Interrupted work resumed the same day 81.9% of the time, after an average of 23 min 15 s.
  - About 44% of interruptions were self-interruptions.
  - People switched "working spheres" about every 10.5 min.
  - Source: [Gallup Business Journal interview](https://news.gallup.com/businessjournal/23146/too-many%20-interruptions-work.aspx). Quality: interview, not the peer-reviewed paper. The popular "23 minutes to recover" line oversimplifies it, because the figure counts only same-day resumption.
- **Automated writing feedback timing:** in an ESL study using Criterion (N=32; 16 got feedback immediately, 16 several days later; four essays), timing did not change response rates or first-draft accuracy — [core.ac.uk](https://core.ac.uk/download/84321411.pdf). Quality: small, L2 students.
- Synchronous corrective feedback from teachers or chat partners has been linked to larger grammatical-accuracy gains than delayed feedback. Synchronous *automated* feedback is under-investigated (Ranalli & Yamashita, Language Learning & Technology 26(1), 2022) — [ScholarSpace](https://scholarspace.manoa.hawaii.edu/server/api/core/bitstreams/14e06dd5-5eab-49ac-9186-8a91e380fe4f/content)
- Meta-analysis: automated feedback improves writing performance with g = 0.55 — [Frontiers in Education 2021](https://www.frontiersin.org/journals/education/articles/10.3389/feduc.2021.645758/epub)
- **Live spellcheck underline:** a Journal of Writing Research article argues the automatic red underline may itself distract writers with dyslexia, who may fixate on spelling accuracy at the expense of other writing processes. I did not find the empirical results — [JoWR](https://jowr.org/jowr/article/download/580/465/438). I found no keystroke-logging study that directly measures how live underlining affects composition fluency.
- **Fluency-focused automated intervention:** in an online editor with keystroke logging, a fluency-focused (not accuracy-focused) intervention produced higher-quality texts — [Reading and Writing, Springer 2022](https://link.springer.com/doi/10.1007/s11145-022-10284-4)
- **Pauses:** keystroke research treats pauses as signs of processing load, and pause effects depend on where in the text the pause falls — [Springer 2024](https://link.springer.com/article/10.1007/s11145-024-10524-9)
- **Calm technology:** Weiser & Brown (Xerox PARC, 1995), "Designing Calm Technology", describes technology "that informs but doesn't demand our focus or attention". Information should move between the periphery and the center of attention. Amber Case formalized principles in 2015, and the Calm Tech Institute certifies products on attention, periphery, light and sound — [Wikipedia: Calm technology](https://en.wikipedia.org/wiki/Calm_technology); [Calm Tech Institute](https://calmtech.institute/). Quality: design philosophy, not empirical.

### Inferences
- **Timing:** deliver feedback at task boundaries, not during the evaluation or composition phase:
  - when a paragraph or sentence ends, after a pause longer than N seconds, on save, or on explicit request;
  - consider a "drafting mode" (no flags) and a "review mode" (flags).
  - This follows Cutrell et al.'s phase effect and Iqbal & Horvitz's breakpoint findings.
- **Presentation:** keep feedback in the periphery and keep the writer's own text fully visible, never covered by popovers. Visibility speeds resumption (Iqbal & Horvitz). Use muted margin marks rather than red underlines (calm-tech principles plus the JoWR dyslexia concern).
- **Relevance:** task-irrelevant interruptions cost the most, so show only high-precision, high-value flags inline and defer the rest to a review panel.

### Gaps
- I found no controlled study of live grammar/style underlining vs. deferred review on adult first-language composition fluency. This is the single biggest evidence gap. The design rests on extrapolating from interruption science.
- The full texts for Mark's original CHI paper (Mark, Gudith & Klocke 2008, "The cost of interrupted work: more speed and stress") were not retrieved. Its stress findings are unverified here.

## Q4. What does the evidence say about neurodivergent (autistic/ADHD) writers and compulsive self-editors?

### Takeaway
I found no direct experimental studies of live editing feedback with autistic or ADHD adult writers. Adjacent evidence points one way:
- intensive feedback cycles drive anxiety in neurodivergent writers;
- breaking hyperfocus/flow is especially costly for autistic people;
- neurodivergent users want filters and alerts they control;
- writing-center practice for ADHD is to separate drafting from editing.

### Cited Findings
- A qualitative study of 31 neurodivergent graduate STEM students (13 focus groups plus 1 interview) found that many writing difficulties stemmed from environmental factors, including "anxiety driven by intensive feedback cycles" and perceived stigma — [Frontiers in Education 2023](https://www.frontiersin.org/articles/10.3389/feduc.2023.1295268). Quality: peer-reviewed qualitative, self-identified ND.
- Jia & Steelman (an Information Systems paper) propose that interruptions during IT use, especially during heightened focus or flow, can cause significant strain for autistic people when absorption is broken — referenced in [search summary; source cluster at openaccess.city.ac.uk/CSCW25](https://openaccess.city.ac.uk/id/eprint/35881/1/CSCW25_accepted_version-1.pdf). Quality: theoretical proposal. I could not confirm the exact citation from a fetched page, so treat it as tentative.
- In a study of autistic and ADHD participants on sensory and attention needs, most welcomed personalized smart devices and wanted accommodations such as alerts and filters to reduce anxiety and distraction in high-sensory settings — [Ruttenberg et al., UCL ITAKOM 2023](https://discovery.ucl.ac.uk/id/eprint/10166786/1/ITAKOM%20FINAL_Ruttenberg%208%20FEB%202023.pdf). Quality: patient-and-public-involvement (PPI) study, not a controlled trial.
- A CHI 2026 interview study (N=20) found sensory and cognitive overload to be features of how autistic adults manage finances with technology — [City St George's open access](https://openaccess.city.ac.uk/id/eprint/37393/1/3772318.3791131.pdf)
- Children with autism (especially those with more attention problems) and children with ADHD produced fewer words in writing than typically developing peers (Zajic et al. 2016, Autism) — [UC Davis PDF](https://b-lab.ucdavis.edu/sites/main/files/file-attachments/writing_paper_1_autism-2016-zajic-1362361316675121.pdf). Quality: peer-reviewed, children. Generalizing to adults is uncertain.
- UNC Writing Center (ADHD and graduate writing) recommends taming perfectionism and separating drafting from editing — [UNC](https://writingcenter.unc.edu/tips-and-tools/adhd-and-graduate-writing). The Illinois Writers Workshop describes perfectionism as all-or-nothing thinking and says rejection-sensitive dysphoria (RSD; a community concept, not a formal diagnosis) can worsen perfectionism and task paralysis — [Illinois](https://writersworkshop.illinois.edu/resources-2/writer-resources/writing-processes/neurodiversity-and-writing/). Quality: practitioner guidance.
- Mark's finding that about 44% of interruptions are self-interruptions — [Gallup](https://news.gallup.com/businessjournal/23146/too-many%20-interruptions-work.aspx) — is relevant to compulsive self-editing. An inline flag invites exactly this kind of self-interruption.

### Inferences
- For compulsive self-editors, every visible flag mid-draft is a cue to self-interrupt. The default should be:
  - no flags while composing;
  - a user-controlled reveal ("show me now");
  - caps on the number of flags shown (top-N by confidence × impact);
  - no red color, no counters, no "score" that invites chasing.
- **Predictability and control** (user-set thresholds, rule toggles, a fixed location for feedback) match what neurodivergent participants say they want (filters/alerts under their control).
- **Explanations:** a short "why" per flag, plus the ability to dismiss a rule permanently, should reduce repeated friction.

### Gaps
- I found no study measuring editing/revision behavior, live-feedback tolerance, or perfectionism in autistic or ADHD *adult* writers. Searching PsycINFO for "revision" × "ADHD/autism" × "perfectionism" is the next step.
- I found no empirical work on compulsive self-editing as a measured construct in writing research.

## Q5. Does coaching tone, praise or gamification help or harm adult writers?

### Takeaway
Feedback helps on average, but more than a third of feedback interventions *reduce* performance. Feedback is least effective when it pulls attention toward the self (praise, ego, scores) and away from the task. That argues for neutral, task-focused, specific feedback over praise or gamification for adult writers.

### Cited Findings
- Kluger & DeNisi (1996, Psychological Bulletin) meta-analysis (607 effect sizes; 23,663 observations): feedback interventions improved performance on average (d = 0.41), but over a third of them decreased performance. Sampling error, feedback sign or prior theories could not explain this. Their Feedback Intervention Theory says effectiveness falls as feedback directs attention up the hierarchy toward the self and away from the task — [Kluger & DeNisi abstract (HUJI)](https://pluto.huji.ac.il/%7Emskluger/files/Download/Kluger%20&%20%20DeNisi%20abstract.doc); [HUJI CRIS record](https://cris.huji.ac.il/en/publications/the-effects-of-feedback-interventions-on-performance-a-historical/). Quality: landmark meta-analysis. Old (1996) but heavily replicated in citation.
- Automated writing feedback has a medium positive effect on average (g = 0.55) — [Frontiers 2021](https://www.frontiersin.org/journals/education/articles/10.3389/feduc.2021.645758/epub)
- A 2026 pilot found that automated feedback improved revisions within a task but transferred little to later independent writing — [AIME-Con 2026, ACL Anthology](https://aclanthology.org/2026.aimecon-main.30.pdf). Quality: pilot.
- Hybrid teacher-plus-automated feedback gave the greatest delayed-posttest gains (Junaid, York PhD 2025) — [White Rose eTheses](https://etheses.whiterose.ac.uk/id/eprint/37689/7/Junaid_Nadia_CorrectedThesis.pdf)

### Inferences
- Use neutral, specific, task-level phrasing ("Subject is 18 words before the verb — consider moving 'X' later"). Avoid evaluative praise or scolding ("Great job!", "Weak sentence").
- Avoid aggregate scores, streaks or badges. They move attention to the self (Kluger & DeNisi) and give perfectionists a number to chase.
- Rejection sensitivity (Illinois guidance) adds a reason to avoid judgmental wording.

### Gaps
- I found no study testing gamification or praise specifically in adult writing tools.
- I found no study comparing a "coach persona" with neutral annotations in automated writing evaluation for adults.
