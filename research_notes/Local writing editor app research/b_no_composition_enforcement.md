# Enforcing "edit-only, never compose" in an LLM writing assistant

Researcher B notes. Scope: span-level edit output formats and models, over-correction research, validator heuristics, and prompting/decoding strategies. Written 2026-11-26. Foundational pre-2023 work is marked **[foundational]**.

## 1. Edit-span representations in prior art: which suit a small local LLM emitting JSON?

### Takeaway
The prior art agrees on one shape: an edit is an anchored span in the original text (offset/length or token start/end) plus replacement text, with an optional type label. Have the LLM emit a JSON list of `{original span text, replacement, type}` edits. Never let it emit a rewritten passage. Then compute character offsets and re-derive edits in code, using ERRANT-style alignment as the canonical check.

### Cited Findings
- **LanguageTool `/v2/check`:** returns a `matches` array. Each match has `offset` and `length` (integers), `replacements` (an array of `{value}` objects), `message`/`shortMessage`, `context {text, offset, length}`, `sentence`, and `rule {id, issueType, category {id}}` — [language_tool_python match.py source](https://language-tool-python.readthedocs.io/en/latest/_modules/language_tool_python/match.html); [LanguageTool Check API OpenAPI mirror](https://apis.io/apis/languagetool/languagetool-check-api/)
- The Python wrapper subtracts preceding 4-byte characters from `offset`. This implies LanguageTool offsets count UTF-16 code units, not Unicode code points, which is a real gotcha for emoji and non-BMP text — [language_tool_python match.py](https://language-tool-python.readthedocs.io/en/latest/_modules/language_tool_python/match.html). (A third-party server also states UTF-16 units: [grammar-server](https://codeberg.org/Chethan62/grammar-server). Not confirmed against LanguageTool's official doc page, which did not render when fetched.)
- **M2 / ERRANT [foundational, still the standard]:** M2 has one `S` line with the tokenized source, then one `A start end|||TYPE|||correction|||REQUIRED|||-NONE-|||annotator` line per edit. `noop` marks a sentence judged correct. Types are `M`/`R`/`U` (missing/replace/unnecessary) plus a POS or category, e.g. `R:VERB:SVA`, `M:DET`, `R:SPELL` — [ERRANT GitHub](https://github.com/chrisjbryant/errant)
- **ERRANT Python API:** `annotator.parse()` then `annotator.annotate(orig, cor)` returns Edit objects with `o_start`, `o_end`, `o_str`, `c_start`, `c_end`, `c_str`, `type`. It automatically aligns and classifies edits from any (original, corrected) pair. It is English-only and uses spaCy — [ERRANT GitHub](https://github.com/chrisjbryant/errant)
- **GECToR [foundational, BEA 2020, Grammarly]:** "Tag, not rewrite." Each token gets a tag: KEEP, DELETE, APPEND_x, REPLACE_x, or a g-transformation such as a suffix/verb-form change — [ACL Anthology 2020.bea-1.16](https://aclanthology.org/2020.bea-1.16); [Grammarly engineering blog](https://grammarly.com/blog/engineering/gec-tag-not-rewrite)
- **LaserTagger [foundational, 2019]:** tags tokens KEEP/DELETE with insertion from a restricted phrase vocabulary. **FELIX [foundational, 2020]:** tagging plus a pointer network for reordering, then insertion, reported at ~90x faster than seq2seq. **EdiT5 [2022]:** semi-autoregressive tagging, pointing and insertion, up to 25x speedup. **Seq2Edits [foundational, 2020]:** autoregressively predicts span-level edit operations, open vocabulary — [Google FELIX blog](https://research.google/blog/introducing-felix-flexible-text-editing-through-tagging-and-insertion/); [EdiT5 arXiv 2205.12209](https://arxiv.org/pdf/2205.12209.pdf); [Seq2Edits](https://ar5iv.labs.arxiv.org/html/2009.11136)
- The Google text-editing tutorial (Malmi et al. 2022) says text-editing models are "less prone to hallucinations" and that restricted-vocabulary designs "cannot produce arbitrary outputs." It also says they fit best when source/target overlap is high — [Text Generation with Text-Editing Models, arXiv 2206.07043](https://ar5iv.labs.arxiv.org/html/2206.07043)
- **The LLM version of span edits:** Kaneko & Okazaki (EMNLP 2023) have the LLM predict edit spans ("a position of the source text and corrected tokens") instead of the full target. This cuts target length (the abstract says "as little as 21%" of the original) with comparable performance on GEC, paraphrasing, formality transfer and simplification. The paper also reports SOTA with task-specific fine-tuning — [arXiv 2305.11862](https://arxiv.org/abs/2305.11862)
- GEE (Song et al. 2023) uses a fixed per-edit template, `[operation type, original token(s), target token(s)]`, for LLM explanations — [arXiv 2311.09517](https://arxiv.org/pdf/2311.09517)
- **Grammar-constrained decoding:** smaller models are more prone to invalid structured output, so grammar-constrained decoding (GCD) is "especially valuable" for them. Smaller models are also more sensitive to the GCD format. Outlines compiles JSON Schema/Pydantic to a grammar that masks tokens. llama.cpp uses GBNF grammars. JSONSchemaBench compares Guidance, Outlines, llama.cpp and XGrammar — [JSONSchemaBench arXiv 2501.10868](https://arxiv.org/pdf/2501.10868); [Lost in Space arXiv 2502.14969](https://arxiv.org/pdf/2502.14969)

### Inferences
- **Recommended JSON for a small local LLM:** `{"edits":[{"original":"<exact substring>","replacement":"<text>","type":"spelling|grammar|punctuation|word_choice|delete","occurrence":1}]}`. Small models count character offsets unreliably, so let the model quote the original substring and have code resolve it to an offset. The LanguageTool-style `offset`/`length` should be computed by code, never trusted from the model. Reject any edit whose `original` string does not occur verbatim in the source.
- A GECToR/LaserTagger-style closed tag set is the strongest structural guarantee against composition, but it requires a trained tagger. The JSON-edit approach is the closest LLM-native equivalent. Enforce it with a GBNF/JSON-Schema grammar and `maxLength` on `replacement`.
- As belt-and-braces, apply the edits in code and run ERRANT `annotate(original, applied)`. If ERRANT finds more or larger edits than the model declared, reject the output. This also normalizes everything into M2 types, which can drive per-type policy (e.g. allow only `R:SPELL`, `R:VERB:SVA`, `M:PUNCT`).

### Gaps
- Could not render LanguageTool's official http-api page. Field names come from wrapper source code and an OpenAPI mirror.
- No public Grammarly API or response format was found. Grammarly's public material is research/blog only.
- Did not retrieve Kaneko & Okazaki's exact output format example (the abstract only gives "position + corrected tokens").

## 2. Research on minimal-edit / faithfulness constraints and LLM over-correction

### Takeaway
Research from 2023–2026 consistently finds that LLMs over-correct in GEC: they produce fluent rewrites of text that was already correct. Prompting alone ("make minimal edits") does not fix this. The field measures it mainly as **precision** (ERRANT P / F0.5), which counts every unrequested edit as a false positive.

### Cited Findings
- Fang et al. 2023: in human evaluation, ChatGPT is more fluent but "leans toward over-correction." Over-correction is defined as producing corrections beyond what the reference indicates — [arXiv 2304.01746](https://arxiv.org/pdf/2304.01746)
- Wu et al. 2023: on CoNLL-2014, ChatGPT had less under-/mis-correction but more over-correction than Grammarly/GECToR, and scored lower on automatic metrics — [arXiv 2303.13648](https://arxiv.org/pdf/2303.13648)
- Goto, Sakai & Watanabe (BEA 2026) say over-correction "persists even with carefully designed prompts and few-shot examples." Their fix is to sample k=8 candidates (T=1.0), extract edits with ERRANT, and keep only edits that appear in at least τ candidates (τ tuned on dev). Greedy → voting F0.5: Llama-3.1-8B on BEA-2019 went 54.0 → 63.1. On CWEB-G it went 22.9 → 36.9, with precision 19.8 → 37.9 and recall 61.5 → 33.1. Qwen3-8B on BEA went 56.3 → 68.7. Stray chatter such as "Okay, the corrected sentence…" was removed by voting because it does not recur across samples — [arXiv 2605.13624 (HTML)](https://arxiv.org/html/2605.13624v1)
- Staruch, Graliński & Dzienisiewicz 2025: "LLMs tend to produce more fluent output." Adding unedited (already-correct) training pairs raised BEA-dev F0.5 from 60.34 to 66.24–66.92. Training on erroneous examples, then on correct ones at a lower LR, raised precision. Gemma-2-9B reached BEA-test F0.5 77.41 (P 79.87 / R 68.90). The result is very LR-sensitive: 2e-7 gave 66.17 and 5e-7 gave 55.29 — [arXiv 2506.13148](https://arxiv.org/html/2506.13148v1)
- Karpo & Chernodub (Findings of EMNLP 2026): zero- and few-shot LLMs over-correct. A taxonomy of allowed error rules in the prompt bounds the edit scope, which helps most for the strongest models. **Batching several sentences per prompt systematically lowered edit rate** across LLM families (hypothesized "attention dilution"). The optimized prompt reached F0.5 78.32 on BEA-2019 test, 0.38 below the fine-tuned SOTA — [arXiv 2609.10810](https://arxiv.org/abs/2609.10810); [ACL Anthology 2026.findings-emnlp.1049](https://aclanthology.org/2026.findings-emnlp.1049/)
- The minimal-edit benchmarks (BEA-2019, CoNLL-2014) use F0.5, which weights precision over recall. A wrong change is penalized more than a missed error — [arXiv 2506.13148](https://arxiv.org/html/2506.13148v1)
- A Chinese GEC study found LLMs over-correct even when explicitly told to use minimal edits — [PMC11524451](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC11524451/)
- PoCO (2025) deliberately over-corrects to raise recall, then uses a small fine-tuned model to revert bad edits. This is a "generate liberally, filter strictly" architecture — [arXiv 2509.20811](https://arxiv.org/html/2509.20811v1)
- **Entity faithfulness [foundational, EACL 2021]:** Nan et al. define *precision-source* as the share of named entities in the generated text that appear in the source (lenient n-gram match, case-insensitive, stop-word unigrams excluded). Low values signal hallucination. Entity-based filtering of training data reduced hallucination — [Nan et al. arXiv 2102.09130](https://arxiv.org/abs/2102.09130); follow-up NEHR metric — [INLG 2023](https://aclweb.org/anthology/2023.inlg-main.33.pdf)

### Inferences
- The best-supported **minimality metrics for code** are: edit count and edited-token fraction from ERRANT, character edit-distance ratio (Levenshtein / len(original)), and entity/number precision-source. The GEC literature reports minimality via precision against references, which an app does not have at runtime, so these reference-free proxies have to stand in.
- Over-correction is a stable model behavior, not a prompt bug. Enforcement has to live in code (validator plus edit-level filtering), not in instructions.

### Gaps
- Found no paper that publishes a standard "edit-distance-ratio threshold" or "BERTScore lower bound" for minimal-edit GEC. Any such thresholds are design choices to calibrate locally.
- No 2023–2026 source found that measures BERTScore/semantic-similarity guards specifically for edit suggestions.

## 3. Practical validator heuristics to detect "suggestion adds new content"

### Takeaway
Layer cheap deterministic checks per edit: anchor validity, span-size and length-ratio caps, no new entities/numbers/URLs, no novel content words beyond a small allowance, and edit-type whitelisting. Then run a whole-output ERRANT re-diff, and optionally a self-consistency vote. Semantic-similarity scores are a weak last resort. The only directly sourced pieces are entity precision (Nan et al.), ERRANT re-extraction, and majority voting. The rest are engineering inferences.

### Cited Findings
- Entity precision-source (generated entities must appear in source), with lenient n-gram matching, is a validated hallucination signal — [Nan et al. 2021](https://arxiv.org/abs/2102.09130)
- Edit-level voting across samples acts as a validator. Single-sample idiosyncratic rewrites and chatter are dropped, which raises precision at the cost of recall (e.g. CWEB-G recall 61.5 → 33.1) — [arXiv 2605.13624](https://arxiv.org/html/2605.13624v1)
- ERRANT can re-extract and type the actual edits between original and the applied result, independent of what the model claims — [ERRANT](https://github.com/chrisjbryant/errant)
- Earlier LLM-GEC work removed chatter with heuristic prefix filters such as "Sure! Here…" — [arXiv 2605.13624](https://arxiv.org/html/2605.13624v1)
- ROUGE-style overlap is inadequate to quantify factual consistency, which argues against relying on surface similarity alone — [Nan et al. 2021](https://arxiv.org/abs/2102.09130)

### Inferences (engineering heuristics, not sourced thresholds; calibrate on your own data)
- **Anchor check:** `original` must occur verbatim in the source. Spans must not overlap. Spans stay within one sentence or clause. Reject otherwise. This kills "suggestions" that invent context.
- **Size caps:** e.g. replacement ≤ ~2× original length plus a small constant, and insertions (empty original) ≤ ~3 tokens. A per-document cap on the edited-character fraction (e.g. ≤ 15–20%) flags rewrite mode.
- **Novel-token check:** lemmatize and lowercase. Every content word (NOUN/PROPN/VERB/ADJ/ADV, numbers) in `replacement` must appear in `original` or its sentence, or be a morphological variant (same lemma), or be a spelling correction (small edit distance to an original token). Allow a small whitelist of function words, punctuation, articles and auxiliaries. False-positive risk: legitimate word-choice fixes ("affect" → "effect"), which edit-distance and confusion-set allowances can cover.
- **Hard-fail classes:** new PROPN/NER entity, new digit or number word, new URL/email, new quotation, or a new sentence (a terminal-punctuation count increase inside the replacement). These are near-zero false-positive signals of composition.
- **Type whitelist:** after the ERRANT re-diff, allow only configured types (SPELL, ORTH, PUNCT, VERB:SVA, VERB:FORM, DET, PREP, NOUN:NUM, MORPH). Route `R:OTHER` and multi-token `R:` edits to a stricter check or reject them.
- **Semantic similarity** (embedding cosine / BERTScore) can't detect added content: an addition often keeps similarity high. Use it only to flag meaning changes in larger edits, with a threshold tuned locally.
- **Trade-off:** per the GEC literature, tightening filters favors precision (F0.5's priority) and loses recall. For a "never compose" product rule, that is the right side to err on.

### Gaps
- No public, sourced false-positive/false-negative rates were found for novel-content-word or length-ratio validators in writing assistants.
- Grammarly's and LanguageTool's internal suggestion-filtering logic is not publicly documented in what I found.

## 4. Prompting and decoding strategies that reduce over-rewriting in small models

### Takeaway
Effective in the literature: an edit-only output format, an explicit taxonomy of allowed error types, batching multiple sentences, few-shot examples that include unchanged correct sentences, edit-level majority voting over several samples, and grammar-constrained JSON. Copy-biased decoding exists for seq2seq GEC (input-guided aggressive decoding), but it is a speed technique with output identical to greedy, not a minimality technique.

### Cited Findings
- Predicting edit spans instead of full text keeps quality and shortens output (Kaneko & Okazaki, EMNLP 2023) — [arXiv 2305.11862](https://arxiv.org/abs/2305.11862)
- Taxonomy-based instructions bound edit scope. Batching reduces edit rate across model families. LLM-optimized prompts reach near-fine-tuned F0.5 — [arXiv 2609.10810](https://arxiv.org/abs/2609.10810)
- Few-shot plus a careful prompt still over-corrects with 8–12B models. Edit-level majority voting (k=8) gives large precision gains on Llama-3.1-8B, Qwen3-8B and Gemma-2-9B, and is stable across prompts — [arXiv 2605.13624](https://arxiv.org/html/2605.13624v1)
- Training-side fix (if fine-tuning a local model): include already-correct sentences with identity targets, and train on them last at a lower LR — [arXiv 2506.13148](https://arxiv.org/html/2506.13148v1)
- **Input-guided aggressive decoding [foundational, 2021–2022]:** drafts tokens by copying the input, verifies them in parallel, and falls back at the first divergence. That gives 7–9× speedup in GEC with results identical to greedy. Shallow Aggressive Decoding gives ~10× online speedup at SOTA F0.5 — [ACL 2021.acl-long.462](https://aclanthology.org/2021.acl-long.462); [arXiv 2205.10350](https://arxiv.org/pdf/2205.10350)
- Grammar-constrained decoding raises valid-structure rates, especially for small models. Recommended with temperature 0 — [JSONSchemaBench](https://arxiv.org/pdf/2501.10868); [SLM agentic survey arXiv 2510.03847](https://arxiv.org/pdf/2510.03847)

### Inferences
- **Recommended stack for a small local model:**
  1. A system prompt listing the allowed edit categories (taxonomy), stating "if nothing is wrong, return `{"edits":[]}`", and giving few-shot examples where ≥1/3 have empty edit lists.
  2. GBNF/JSON-Schema constrained output with a `maxLength` on `replacement`.
  3. Optionally sample k=4–8 at T≈0.7–1.0 and keep only edits appearing in ≥τ samples. This costs k× latency, so run it in the background, or use it only for ambiguous edits.
  4. The deterministic validator from §3.
  5. Show users the diff only, never a rewritten paragraph.
- Prompt-lookup or speculative decoding that copies from the input (the llama.cpp/LM Studio "prompt lookup" family) would speed up full-rewrite mode. Under the edit-JSON format the output is short, so it matters less. Copy-bias as a **minimality** lever (e.g. logit boosts for source tokens inside `replacement`) is plausible, but I found no published evaluation of it.

### Gaps
- No published study found on logit-bias or copy-bias decoding used specifically to reduce over-correction (as opposed to speed).
- Batch size and edit-rate numbers from Karpo & Chernodub were not in the abstract and need the full PDF.
- Did not verify llama.cpp's own JSON-schema-to-GBNF documentation directly.
