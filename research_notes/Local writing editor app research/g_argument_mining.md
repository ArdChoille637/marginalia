# Argument Mining and Debate Analysis for an On-Device Essay Mode (3–9B LLMs on M1 Pro 16GB + deterministic NLP)

Scope: which argument-analysis functions are reliable enough to ship locally, how to show them as argument maps, and the guardrail that the model analyzes and flags but never writes arguments for the author. Research date 2026-11-26. About 16 tool calls. Several PDFs could not be parsed (noted under Gaps).

## Argument component and relation detection (claim / major claim / premise / evidence; support/attack; Toulmin)

### Takeaway
Small open models (7–9B) are viable for component **segmentation and labeling** of student essays only when **fine-tuned (QLoRA)**. Few-shot use is much weaker. Even fine-tuned, end-to-end labeling (segment, then classify) reaches only about 51 macro-F1. The hardest labels are the ones an essay coach most wants: **Counterclaim and Rebuttal (about 47–51 F1)**. Relation and warrant detection is weaker still. Ship this as soft, editable highlighting, not as a verdict.

### Cited Findings
**Datasets**
- **PERSUADE 2.0**: more than 25,000 argumentative essays by U.S. grade 6–12 students, 15 prompts, independent and source-based tasks, with writer demographics. Its discourse elements come from simplified Toulmin frameworks (Nussbaum, Kardash & Graham 2005; Stapleton & Wu 2015). [Zenodo PERSUADE 2.0](https://zenodo.org/records/8221504); [GitHub PERSUADE corpus](https://github.com/scrosseye/PERSUADE_corpus)
- PERSUADE 1.0 has more than 280,000 discourse annotations. It was the basis of the Kaggle Feedback Prize 2021–22. [GitHub PERSUADE corpus](https://github.com/scrosseye/PERSUADE_corpus). One 2026 secondary source says the license is non-commercial CC. This is unverified, so check it before any commercial use. [ArguLens arXiv 2608.17356](https://arxiv.org/pdf/2608.17356)
- The PERSUADE / Feedback Prize element labels are Lead, Position, Claim, Counterclaim, Rebuttal, Evidence and Concluding Statement, plus effectiveness ratings (Effective / Adequate / Ineffective) in "Predicting Effective Arguments". [Favero et al. 2025, arXiv 2502.14389](https://arxiv.org/html/2502.14389v2)
- **Argument Annotated Essays (Stab & Gurevych, "PE")**: 402 persuasive essays. Components are labeled MajorClaim / Claim / Premise with support/attack relations. It is still used as the standard component-classification benchmark in LLM work. [COLING 2025 "Argument Mining with Fine-Tuned LLMs"](https://aclanthology.org/2025.coling-main.442.pdf); [arXiv 2603.03095](https://arxiv.org/html/2603.03095v1)
- **IBM Debater datasets**: claim and evidence detection from Wikipedia. The claim corpus covers 547 articles and 6,984 argument elements. There is an evidence-type taxonomy **Study / Expert / Anecdotal** (Aharoni et al. 2014; Rinott et al. 2015). [IBM Project Debater datasets](https://www.research.ibm.com/haifa/dept/vst/debating_data.shtml); [AAAI 2016 paper](https://lia.disi.unibo.it/~ml/publications/AAAI2016.pdf); [Exploring LLMs in Computational Argumentation, arXiv 2311.09022](https://arxiv.org/pdf/2311.09022)
- **args.me** and **UKP** are used for LLM argument (stance/type) classification. [arXiv 2603.19253](https://arxiv.org/abs/2603.19253)

**Small-LLM results most relevant to the target hardware (Favero, Pérez-Ortiz, Käser, Oliver; arXiv Feb/Nov 2025, CMNA'25)** — [arXiv 2502.14389](https://arxiv.org/html/2502.14389v2)
- Models: Qwen 2.5 7B, Llama 3.1 8B and Gemma 2 9B, few-shot and QLoRA fine-tuned (4-bit, LoRA r=16). Data: Feedback Prize grade 6–12 essays. **Local inference ran on an Apple M1 Pro (32 GB) via Ollama.** The target here is 16 GB, so memory headroom is tighter.
- Segmentation: fine-tuned Llama 3.1 8B reached **87.52 macro-F1**, 18 points above Longformer and below GPT-4o-mini. Argument-start ("B") tags reached only F1 75.55 (P 66.01 / R 88.32), so boundaries are the weak point.
- Type classification with **gold** segments: fine-tuned Gemma 2 9B reached **79.74 macro-F1**, 10 points above BERT. With **inferred** segments (realistic end-to-end): fine-tuned Llama 3.1 8B reached **51.45**, still 12 points above Longformer+BERT but about 20% below fine-tuned GPT-4o-mini.
- Per-class F1 (end-to-end): Concluding Statement 74.36 (best). **Counterclaim 50.71, Rebuttal 47.49** (among the worst). Lead was over-predicted (R 96.97 / P 48.48).
- Fine-tuning gave large gains over few-shot for every small model.
- Quality/effectiveness rating: 3-shot Gemma 2 9B reached 44.56 macro-F1 with gold segments, but only about baseline with inferred segments. "Effective" precision was 15.86. **Fine-tuning often made quality assessment worse.**
- The authors explicitly argue that small open-weight models suit local, privacy-preserving school use.

**Larger/frontier LLM results (for calibration)**
- On UKP and args.me, GPT-5.2 reached 78.0% and 91.9% accuracy. Rephrasing, multi-prompt voting and certainty-based abstention added about 2–8 points. Shared failure modes across Llama 4, DeepSeek and GPT-5.2 were prompt-wording sensitivity, missed implicit criticism, complex structures, and **linking arguments to the specific claim they address**. [arXiv 2603.19253 (Feb 2026)](https://arxiv.org/abs/2603.19253)
- Prompt-tuned open models (Llama-2, Mixtral) can beat RoBERTa baselines on some argument tasks (Gorur et al. 2024, as cited). [arXiv 2502.14389](https://arxiv.org/html/2502.14389v1)
- A 2026 multi-agent paper (MAD-ACC) reports that standard prompting confuses structurally similar components, for example claim vs. premise. [arXiv 2603.27451](https://arxiv.org/pdf/2603.27451)

**Toulmin / warrants**
- "Argument explication" (Gupta, Zuckerman & O'Connor, ACL 2024) prompts zero-shot with Toulmin theory to output ⟨claim, reason, warrant⟩ triples that make implicit reasoning explicit. [ACL 2024.acl-long.552](https://aclanthology.org/2024.acl-long.552)
- There is a learner-essay enthymeme corpus (ICLE-based, 40,089 instances) for **detecting** gaps (missing elements), separate from **reconstructing** them. [Stahl et al., arXiv 2310.18098](https://arxiv.org/pdf/2310.18098.pdf)
- A 2026 AACL paper outputs data, warrant and rebuttal per claim in one LLM pass, evaluated on essays and other genres. I saw only the listing, so details are unverified. [AACL 2026.aacl-long.161](https://aclanthology.org/2026.aacl-long.161.pdf)
- Warrants are usually implicit, and the premise/warrant boundary is contested even for annotators (Argument Reasoning Comprehension task). [Habernal et al., arXiv 1708.01425](https://arxiv.org/pdf/1708.01425)

### Inferences
- **Shippable locally (soft labels):** major-claim/thesis detection and concluding-statement detection (highest-F1 classes), plus a claim inventory with "evidence attached? yes/no" heuristics. Use a fine-tuned LoRA adapter on a 7–9B model rather than few-shot.
- **Risky (show as "possible", let the author confirm):** Counterclaim and Rebuttal labeling, support/attack relation edges, and evidence-to-claim linking (frontier models also fail at linking).
- **Do not ship as a score:** argument-quality/effectiveness grading (around 45 F1, precision for "Effective" about 16%).
- The PE and PERSUADE splits differ (MajorClaim/Claim/Premise vs. Position/Claim/Counterclaim/Rebuttal/Evidence). A Toulmin-flavored UI fits PERSUADE's scheme better and has far more training data. Check the license.
- Warrant *detection* ("this claim→reason link relies on an unstated assumption") is compatible with the no-writing guardrail. Warrant *reconstruction* (writing out the missing premise) crosses the line, because it supplies the author's reasoning. Phrase it as a question, not a filled-in warrant.
- Deterministic NLP can carry part of the load cheaply and reliably. Discourse markers ("because", "therefore", "however", "some argue", "critics claim") act as candidate segment and relation cues. Hedges/qualifiers ("may", "likely", "in most cases") can be found by lexicon. Citation and number detection gives an evidence-type pre-pass.

### Gaps
- I could not extract the COLING 2025 "Argument Mining with Fine-Tuned LLMs" tables (PDF unparseable), so there are no PE-specific small-LLM component/relation F1 numbers.
- I found no 2024–2026 benchmark for relation (support/attack) identification on PE with 7–9B models.
- I found no benchmark of **warrant detection** quality for small models on student essays.
- 16 GB-specific throughput and latency figures for 8B Q4 models doing per-paragraph analysis were not researched here.

## Logical fallacy detection (LOGIC / LogicClimate / MAFALDA; reliability; tractable types)

### Takeaway
Fallacy *classification* is not reliable at 7–9B. Zero-shot 7B models score near random on fine-grained types. Even GPT-4-class models over-flag valid arguments, and benchmarks themselves understate false positives. At most, ship a narrow, opt-in "possible reasoning pattern to double-check" hint with high abstention, and never a fallacy verdict.

### Cited Findings
- **LOGIC**: 2,449 examples across 13 fallacy types, mostly from quiz websites. **LogicClimate**: 1,079 sentences from climate news, same 13 types. Twelve pretrained LMs scored 8.62–53.31% micro-F1 on LOGIC. A structure-aware classifier beat the best LM by 5.46 F1 on LOGIC and 4.51 on LogicClimate. [Jin et al., Findings EMNLP 2022](https://aclanthology.org/2022.findings-emnlp.532/); [arXiv 2202.13758](https://arxiv.org/abs/2202.13758v1). A secondary summary gives the best LOGIC result as 58.77 F1, with deductive (25.81) and intentional (26.23) fallacies weakest. The same summary gives a LogicClimate gain of 5.66, which conflicts with the abstract's 4.51, so trust the abstract. [alphaxiv overview](https://alphaxiv.org/overview/2202.13758v3)
- **MAFALDA** (Helwe et al., NAACL 2024) unifies earlier datasets under one taxonomy (23 fallacy types in 3 categories: pathos / ethos / logos), adds a subjectivity-aware annotation and evaluation scheme, and reports zero-shot LLM results. [ACL 2024.naacl-long.270](https://aclanthology.org/2024.naacl-long.270); [GitHub](https://github.com/chadihelwe/mafalda)
  - Zero-shot F1 (Level 0 binary / Level 1 category / Level 2 type): Mistral-Instruct 7B 0.536 / 0.144 / 0.069. LLaMA2-Chat 7B 0.572 / 0.114 / 0.068. Zephyr 7B 0.524 / 0.192 / 0.098. Vicuna 13B 0.557 / 0.173 / 0.100. GPT-3.5 0.627 / 0.201 / 0.138. **Average human 0.749 / 0.352 / 0.186.** Random baseline 0.435 / 0.061 / 0.010. Falcon 7B fell *below* random at Level 0. [MAFALDA arXiv HTML](https://arxiv.org/html/2311.09761v2)
  - The authors conclude that Level 0 detection is reasonably handled, but category and type classification are "largely out of reach" for zero-shot LLMs. Humans also agree poorly on type (0.186). [MAFALDA arXiv HTML](https://arxiv.org/html/2311.09761v2)
- **"Are LLMs Good Zero-Shot Fallacy Classifiers?"** (arXiv 2410.15050, 2024) tested GPT-4, GPT-3.5, Qwen2.5 14B/7B, Llama3 8B, Mistral 7B and Llama2 13B on 7 benchmarks. GPT-4 zero-shot scored LOGIC 50.4 macro-F1 vs. 64.95 for fine-tuned T5-3B, and ElecDeb 42.3 vs. 62.4. It beat T5 on Argotario (78.9 vs. 72.4) and on out-of-distribution MAFALDA (48.7–52.9 vs. 35.6). Llama2-13B scored 25.1 on LOGIC. Multi-round prompting helped in 83.7% of runs, most for Llama3 8B (+7.54). Few-shot helped only GPT-4. **Over-prediction biases:** GPT-4 over-predicts Hasty Generalization, and Llama3 over-predicts False Dilemma, Ad Hominem and Appeal to False Authority. Hard types include Fallacy of Converse, Doubt Credibility and "Intentional". [arXiv 2410.15050](https://arxiv.org/html/2410.15050v1)
- **False positives are systematically understated.** Benchmarks' "valid" classes rarely contain *correct* arguments that use the same scheme as a fallacy (for example, a legitimate appeal to expert authority). A model with 16.6% false positives on CoCoLoFa's valid class flagged **58.9%** of scheme-matched valid arguments. The same effect appeared in three zero-shot LLM detectors. [Singh, Pathak & Singh, arXiv 2609.18644 (Sep 2026)](https://arxiv.org/abs/2609.18644)
- Detectors over-flag valid reasoning through surface cues, especially authoritative-sounding statements (manual review of CoCoLoFa). [ACL 2026 SRW paper](https://aclanthology.org/2026.acl-srw.30.pdf)
- One study reports that LLMs over-identify fallacies, and that reasoning models have even higher false-positive rates than non-reasoning ones (a "confirmation bias"). This comes from the search snippet only, since the PDF was unparseable. [Xu et al., arXiv 2504.12312 (2025)](https://arxiv.org/pdf/2504.12312)
- The Touché 2026 shared task data is about half non-fallacious, with hard negatives that look structurally like fallacies. It is a better evaluation set for false-positive rate. [CEUR Vol-4283](https://ceur-ws.org/Vol-4283/paper496.pdf) (from the search snippet)

### Inferences
- With 7B zero-shot Level-2 F1 below 0.10 and humans at 0.19, naming a specific fallacy in a student's essay will be wrong most of the time. It is also pedagogically harmful, because it tells a student a legitimate expert citation is "appeal to authority".
- **Relatively tractable** (surface-identifiable, still only as hints): explicit ad hominem (personal attack lexicon aimed at a person), false dilemma ("either…or", "only two options"), and hasty generalization cues (universal quantifiers like "all", "always", "everyone" next to anecdotal evidence). The deterministic quantifier/absolute-language detector is safer than the LLM here.
- **Intractable at this size:** circular reasoning, equivocation, fallacy of converse, red herring, intentional fallacies, and deductive fallacies.
- Design implication: (1) off by default; (2) phrase as "This sentence generalizes from one example; is that the scope you intend?", not "Fallacy: hasty generalization"; (3) require high model confidence or self-consistency (multi-prompt agreement) before showing; (4) evaluate any adapter on scheme-matched valid arguments (Scheme Foils / Touché hard negatives) and report false-positive rate, not F1.

### Gaps
- I found no published false-positive rate for 7–9B models on argumentative *student essays* specifically. All numbers come from quiz, news, Reddit or debate text.
- I did not find LogicClimate results for small 2024–2026 LLMs.

## Other debate-analysis functions (unsupported claims, missing warrants, counter-argument coverage, claim inventory, consistency, evidence type)

### Takeaway
The most reliable functions are **inventory and coverage** functions built on component labels plus deterministic signals. Examples are a claim list, "claim with no attached evidence", "no counterclaim/rebuttal present", and evidence-type tags (study / expert / anecdotal, with numbers and citations as deterministic cues). Cross-document consistency checking and warrant judgments are research-grade and should be presented as questions.

### Cited Findings
- The evidence-type taxonomy Study / Expert / Anecdotal is defined as quantitative results, testimony from recognized authority, and narrative description. It is benchmarked as "IBM Type" and "AQE Type" in LLM argumentation evaluations. [AAAI 2016](https://lia.disi.unibo.it/~ml/publications/AAAI2016.pdf); [arXiv 2311.09022](https://arxiv.org/pdf/2311.09022)
- IBM separates claim/evidence *detection* from *stance* classification as distinct tasks. [IBM Debater datasets](https://www.research.ibm.com/haifa/dept/vst/debating_data.shtml)
- Counterclaim/Rebuttal are the weakest labels for fine-tuned 8B models (about 47–51 F1), and Evidence/Claim sit in between. [arXiv 2502.14389](https://arxiv.org/html/2502.14389v2)
- Frontier models also struggle to link an argument to the specific claim it addresses and to detect implicit criticism. [arXiv 2603.19253](https://arxiv.org/abs/2603.19253)
- Enthymeme (gap) detection is a defined task with a learner-essay corpus, separate from gap reconstruction. [arXiv 2310.18098](https://arxiv.org/pdf/2310.18098.pdf)
- Explicating claim–reason–warrant triples zero-shot is feasible with Toulmin prompting (evaluated with large models). [ACL 2024.acl-long.552](https://aclanthology.org/2024.acl-long.552)

### Inferences (proposed function tiers for local shipping)
- **Tier A (ship): deterministic or high-precision.**
  - Thesis/position locator.
  - Claim inventory (sidebar list of claim-labeled spans).
  - Evidence markers: numbers, percentages, citations/parentheticals, quotation marks and "according to" for expert, first-person narrative for anecdotal.
  - Hedge/qualifier and absolute-language lexicons (Toulmin "qualifier").
  - Paragraph-level "claim with no evidence marker in the same or next sentence" counts.
- **Tier B (ship as soft suggestions, fine-tuned 8B adapter):**
  - Component labels on the PERSUADE scheme.
  - Coverage checks such as "no counterclaim detected" and "counterclaim detected but no rebuttal follows". Presence checks are easier than exact labeling, since a missed label only weakens the nudge.
  - Evidence-type tags.
- **Tier C (question-form only, opt-in):**
  - Missing-warrant prompts ("How does this evidence show the claim?").
  - Cross-document consistency, for example the stance in paragraph 2 vs. the conclusion. This could be done by NLI pairwise over the claim inventory, but it is unvalidated here.
  - Fallacy-pattern hints.
- **Guardrail (from the brief):** every output is a label, span highlight, count or question. No generated sentences of argument content: no suggested rebuttals, counterclaims, warrants or evidence. Enforce it structurally. Use constrained/JSON output schemas with enum labels and span offsets only, plus a post-filter that rejects any free-text field longer than a short template. A system prompt alone is not enough.

### Gaps
- I found no benchmark of NLI-based contradiction detection *within* a single student essay.
- I found no user study on whether "missing counterargument" nudges improve student essays without promoting formulaic writing.

## Argument map visualization (Argdown, Kialo, Rationale, OVA/AIF; native layout)

### Takeaway
**Argdown** is the best-fit interchange and text format for a Markdown-centric local app. It is plain-text, has an open parser (`@argdown/core`), and has a clear visual grammar (green support, red attack, purple undercut). **AIF** is the research interchange standard if export to argument-mining tools matters. A Kialo-style indented pro/con tree is the simplest native layout and degrades gracefully when relation detection is uncertain.

### Cited Findings
- Argdown syntax: statements go in `[square brackets]` and arguments in `<angle brackets>`, with `#hashtags` for tags and Markdown headings for groups. Top-level blocks are separated by blank lines. v2.0 was released December 2025. Tooling includes a VS Code extension, a CLI, and the `@argdown/core` npm parser. [Argdown syntax](https://argdown.org/syntax/); [argdown.org](https://argdown.org/); [GitHub argdown](https://github.com/argdown/argdown); [npm @argdown/core](https://npmjs.com/package/@argdown/core)
- Argdown's map grammar: statement nodes are boxes with a colored border, argument nodes have a filled background, and groups are grey clusters. **Green** = support/entailment, **red** = attack/contrary/contradiction (diamond heads for contradictory, triangle heads for contrary), **purple** = undercut. Equivalence is merged into one node. It uses three edge colors for six relation types, with strict vs. loose interpretation modes. [Argdown elements of an argument map](https://argdown.org/guide/elements-of-an-argument-map.html)
- AIF: a shared representation for exchanging argument data, drafted in 2006. Implementations include MySQL, RDF, Prolog and **JSON**, with translations to DOT/SVG. AIFdb stores and queries AIF nodes, edges and schemes. **OVA** (Dundee) is a drag-and-drop analysis tool that handles AIF natively. [Wikipedia: Argument Interchange Format](https://en.wikipedia.org/wiki/Argument_Interchange_Format); [Wikipedia: Argument Web](https://en.wikipedia.org/wiki/Argument_Web)
- Kialo: a single thesis root with unlimited nested pro/con levels, shown as a **tree** or a **radial "sunburst"**. Arguments are rated individually, not tallied into the parent. Hierarchies improve on flat pro/con lists, but children can presuppose different readings of the parent claim. [Wikipedia: Kialo](https://en.wikipedia.org/wiki/Kialo); [Kialo Edu features](https://kialo-edu.com/features); [LessWrong on Kialo](https://www.lesswrong.com/posts/g3odvaj8opqCF9egv/kialo-an-online-discussion-platform-that-attempts-to-support)
- A standard argument map is a tree with reasons leading to a conclusion. Kialo is one example of computer-supported argument visualization (CSAV). [Wikipedia: Argument map](https://en.wikipedia.org/wiki/Argument_map)
- There is research on visualizing argumentation graphs to support text interpretation (not read in full). [arXiv 2303.03235](https://ar5iv.labs.arxiv.org/html/2303.03235)

### Inferences
- **Recommended data model:** an internal graph of nodes (span offsets, label, confidence, author-confirmed flag) and edges (support / attack / undercut, confidence), serialized to **Argdown** for human-readable save and export, with optional AIF-JSON export. Store the essay text as the source of truth and keep map nodes as *anchors into the text*, never paraphrases. This also enforces the "no writing for the author" rule.
- **Native layout:**
  - Default to a collapsible outline tree (thesis, then claims, then evidence/counterclaim/rebuttal), like Kialo's tree but indented. This is trivially laid out with SwiftUI `OutlineGroup` or `List` and stays accessible to VoiceOver.
  - Offer an optional node-link view with a layered (Sugiyama-style, top-down) layout of the kind Argdown's dagre-based maps use.
  - Color edges with Argdown's green/red/purple convention, with redundant shape and line-style cues for color-blind users.
  - Show low-confidence edges dashed and unconfirmed nodes hollow.
  - Clicking a node scrolls the editor to its span.
- A tree tolerates uncertainty better than a free graph. When relation detection fails, a node can sit under the thesis or an "unlinked" bucket instead of drawing a wrong edge.

### Gaps
- I did not verify Argdown's export formats or layout-engine details. The fetched page deferred them to the "changing the graph layout" guide.
- I found no current information on Rationale (Austhink/Reasoninglab) or field-level AIF JSON schema docs. AIFdb documentation needs to be checked directly.
- I found no evaluation of which map style (tree vs. graph vs. sunburst) best helps student writers revise.
