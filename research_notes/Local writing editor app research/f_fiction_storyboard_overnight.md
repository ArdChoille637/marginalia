# Fiction narrative extraction, pixel-art storyboard, and overnight batch processing (local macOS, M1 Pro 16GB, 3–9B LLMs)

Research date: 2026-11-26. Sources are public, unclassified pages. Search summaries were cross-checked against primary pages where fetched; items labelled "snippet-level" were not fully read.

## 1. Narrative information extraction (scenes, characters + coreference, setting/action/emotion) and what small local LLMs can do reliably

### Takeaway
Use a specialized, MIT-licensed pipeline (BookNLP) for character detection, name clustering, coreference, quote attribution, and per-character agent/patient/possession/modifier lists. It runs on a laptop CPU in minutes per novel. Use a 3–9B LLM only for narrow, verifiable sub-tasks such as scene-border classification, short-window attribute extraction, and emotion labels.

Evidence consistently shows sub-10B open LLMs lag specialized supervised systems on literary coreference by a wide margin. They are especially weak at saying "none of these", which is the hallucination-relevant failure.

### Cited Findings
**BookNLP (specialized pipeline)**
- Components: POS/dependency parsing (spaCy), entity recognition, character name clustering + coreference, quotation speaker attribution, supersense tagging, event tagging, and referential gender inference. License: MIT. — [BookNLP GitHub](https://www.github.com/booknlp/booknlp)
- Reported accuracy (small / big model):

  | Task | Small | Big |
  |---|---|---|
  | Entity tagging F1 | 88.2 | 90.0 |
  | Supersense F1 | 73.2 | 76.2 |
  | Event tagging F1 | 70.6 | 74.1 |
  | Coreference avg F1 | 76.4 | 79.0 |
  | Speaker attribution B3 | 86.4 | 89.9 |

  — [BookNLP GitHub](https://www.github.com/booknlp/booknlp)
- Speed on *The Secret Garden* (~99K tokens), small / big: 3.6 / 15.4 min on a 2019 MacBook Pro CPU; 2.1 / 2.2 min on a Titan RTX GPU. The README does not mention Apple Silicon/MPS; GPU use is described in terms of CUDA. — [BookNLP GitHub](https://www.github.com/booknlp/booknlp)
- Output files:
  - `.entities`: entities with coreference IDs
  - `.quotes`: attributed quotations
  - `.book`: JSON per character mentioned more than once, with references, referential gender, actions as agent and patient, possessions, and modifiers
  - `.tokens`: token-level data

  This structure maps almost directly onto a character sheet, and every item is anchored to token offsets. — [BookNLP GitHub](https://www.github.com/booknlp/booknlp)
- BookNLP clusters name variants (e.g. "Tom" / "Mr. Sawyer") before coreference. Its coref layer covers the 6 ACE entity categories and is trained on LitBank + PreCo. — [Vishnubhotla et al., quotation attribution paper](https://arxiv.org/html/2307.03734v1)
- In an independent end-to-end evaluation on PDNC novel quotations, the pretrained BookNLP pipeline got 0.42 attribution accuracy, rising to 0.61 when candidates were restricted to resolvable spans. This is much lower than its in-domain B3 figure. — [arXiv 2307.03734](https://arxiv.org/html/2307.03734v1)
- LitBank coreference: models trained on that corpus reach an average F1 of 79.3 in 10-fold cross-validation. LitBank samples are truncated to ~2,000 tokens per book, so book-length coreference chains are not captured. — [Bamman et al., LitBank coref](https://arxiv.org/pdf/1912.01140) (snippet-level); [search summary of later critiques](https://arxiv.org/pdf/2401.00238) (snippet-level)

**LLMs on literary coreference**
- IdentifyMe benchmark (multiple-choice mention resolution built from LitBank + FantasyCoref), test accuracy:

  | Model | Overall | Nominal | Pronominal |
  |---|---|---|---|
  | Random baseline | 18.0 | | |
  | Mistral-7B | 51.5 | 52.5 | 50.5 |
  | Llama-3.1-8B | 53.3 | 53.2 | 53.5 |
  | GPT-4o-mini | 63.3 | | |
  | Gemini-1.5-Flash | 73.9 | | |
  | GPT-4o | 81.9 | | |

  — [IdentifyMe, arXiv 2411.07466v2](https://arxiv.org/html/2411.07466v2)
- On IdentifyMe "None of the Above" questions, Mistral-7B scored 1.7% and Llama-3.1-8B scored 0.8%, versus 57% on normal questions. GPT-4o scored 73.3% on these questions. Small models almost never abstain; they pick some entity. — [IdentifyMe](https://arxiv.org/html/2411.07466v2)
- Other IdentifyMe findings:
  - Chain-of-thought improved Llama-3.1-8B validation accuracy by about 9.5 points.
  - About 40% of nested-mention errors chose the overlapping mention's entity (e.g. "his mother" resolved to "his").
  - Unmarked speakers in dialogue with 1st/2nd-person deixis were hard even for GPT-4o.
  - The paper's text and Table 4 disagree on the random baseline (8% vs 18%).

  — [IdentifyMe](https://arxiv.org/html/2411.07466v2)
- A fine-tuned T5-3B model trained on LitBank-style sentences from 100 pre-1923 English novels significantly outperformed a prior state-of-the-art neural literary coref model (Hicke & Mimno, LaTeCH-CLfL 2024). Small *fine-tuned* seq2seq models are viable; small *prompted* chat models are weaker. — [arXiv 2401.17922](https://arxiv.org/abs/2401.17922) (snippet-level)
- BookCoref (Martinelli et al., 2025), a book-scale coreference benchmark, states that LLM-based coreference "has yet to reach the performance of supervised models". — [arXiv 2507.12075](https://web3.arxiv.org/pdf/2507.12075) (snippet-level)
- The CRAC 2025/2026 multilingual coreference shared task added an LLM track because the prior edition showed LLM submissions lagging encoder-based discriminative systems. — [Findings of the Fifth Shared Task, arXiv 2605.21369](https://arxiv.org/pdf/2605.21369) (snippet-level)

**Scene segmentation**
- The STSS shared task (German prose, KONVENS 2021) defines scenes as segments coherent in time, space, action, and character constellation. It was paused in 2022. — [LaTeCH-CLfL 2025 paper](https://preview.aclanthology.org/moar-dois/2025.latechclfl-1.8.pdf) (snippet-level)
- Zehe, Fischer & Hotho (NAACL 2025):
  - They fixed a training-procedure flaw in prior approaches, which gave a significant performance gain.
  - Llama-based models were more robust across text types but slightly worse overall than BERT-based state of the art.
  - They argue that exact-boundary F1 underestimates model performance.
  - The task is framed as binary per-sentence "scene border / not".

  — [ACL Anthology 2025.naacl-long.500](https://aclanthology.org/2025.naacl-long.500) (abstract read; F1 values not retrieved)
- English-fiction follow-up work predicts scene changes over 6-sentence windows. LitSeg (2026) uses multi-stage prompting: extract events, untangle threads, find turning points. — [arXiv 2605.27156](https://arxiv.org/html/2605.27156) (snippet-level)
- In LLM-generated stories, location change accounted for 72.7% of scene boundaries. — [Story Ribbons, arXiv 2508.06772](https://arxiv.org/pdf/2508.06772) (snippet-level; note this is generated text, not human fiction)

**Character profiling / lists with LLMs**
- CROSS (EMNLP 2024):
  - Dataset of 126 novel character profiles with SuperSummary references.
  - Four dimensions: attributes, relationships, events, personality.
  - Compares one-pass summarization, incremental updating, and other long-context strategies.
  - Scored by an LLM judge, which the authors note can bias consistency estimates.
  - Finds LLMs generally do well on factual consistency.

  — [arXiv 2404.12726](https://arxiv.org/html/2404.12726v2) (snippet-level)
- "Recall Them All" (LM4DH 2025): LMs list salient characters well but miss many in long, complete lists across a novel. Their retrieval + generation method (L3X) improves recall at acceptable precision. — [ACL Anthology lm4dh 2025.13](https://aclanthology.org/anthology-files/pdf/lm4dh/2025.lm4dh-1.13.pdf) (snippet-level)

### Inferences
- **Recommended architecture:** BookNLP (small model, CPU) as the deterministic backbone for characters, coreference IDs, quotes, actions, and modifiers. Run the LLM per scene on short windows, about 1–3K tokens, which suits a 4-bit 7–9B model in 16GB. The LLM extracts setting (place/time), salient actions, emotions, and appearance attributes, and must return spans.
- Never ask a small model "who is X?" without an explicit "unknown/none" option plus a verification step. Its near-zero NoA accuracy means it will confidently mis-assign.
- **Incremental processing as the manuscript grows:**
  - Segment the manuscript into chapters or scenes and hash each segment.
  - Re-run only changed segments, plus a neighbor window so coreference can carry across the boundary.
  - Keep a persistent character registry (canonical name, aliases, BookNLP IDs) and merge new clusters against it by alias match.
  - Accept that BookNLP coreference IDs are per-run, so full-book re-clustering may be needed periodically, e.g. as a weekly full pass.
- Scene segmentation should be a per-sentence or per-window border classifier with heuristic priors: scene-break markers (`***`, chapter headings), location/time-shift cues, and character-set change. The user's own section breaks are the strongest signal in a writing app.

### Gaps
- No published benchmark of 3–9B prompted LLMs (Qwen 3.x, Llama 3.x, Gemma) on full-novel coreference or STSS scene segmentation with numeric F1 was found. The NAACL 2025 F1 numbers and Llama sizes were not retrieved.
- BookNLP on Apple Silicon (MPS) is undocumented. The CPU timings are from a 2019 Intel MBP; M1 Pro speed must be measured.
- No source measured emotion/setting extraction accuracy for small LLMs on fiction specifically.

## 2. Keeping derived notes strictly extractive and cited (span-grounded attributes, hallucination detection)

### Takeaway
Use a layered verifier:
1. Make the LLM output only verbatim quotes, as "cite-then-claim" JSON (quote first, then attribute).
2. Locate each quote in the source by exact match, then normalized and fuzzy match, and reject any that fail.
3. Run a small entailment checker (e.g. MiniCheck-class, ~770M) on (quote → claim).

String matching alone proves the quote exists but not that it supports the claim. NLI alone is costly and binary. The combination is standard.

### Cited Findings
- Exact and fuzzy string matching are the simplest way to locate a quote in a source. They are computationally cheap but "not reliable" on their own for attribution, so the paper adds a sentence-level pre-attribution step. — [Think Before You Attribute, arXiv 2505.12621](https://arxiv.org/html/2505.12621v1) (snippet-level)
- NLI classifies the relation between a text and a single source. Finding a *set* of supporting sources needs combinatorial NLI calls, which is costly. — [Extractive–Abstractive Spectrum, arXiv 2411.17375](https://arxiv.org/pdf/2411.17375) (snippet-level)
- NLI-based citation evaluation treats support as binary, while real citation support is more nuanced. — [arXiv 2608.12571](https://arxiv.org/pdf/2608.12571) (snippet-level)
- ALCE (Gao et al., 2023): even the best models lacked complete citation support about 50% of the time. — cited within [search summary](https://arxiv.org/pdf/2605.07723) (secondary)
- MiniCheck (EMNLP 2024):
  - A sentence-level grounding fact-checker; the top model, MiniCheck-FT5, has 770M parameters and is based on Flan-T5.
  - Trained on GPT-4-synthesized hard factual-error data.
  - Reaches GPT-4-level accuracy on the LLM-AggreFact benchmark of 10 datasets at about 400x lower cost, and beats prior specialized checkers by 4–10 points absolute.
  - Models and code are released.

  — [MiniCheck, ACL Anthology 2024.emnlp-main.499](https://aclanthology.org/2024.emnlp-main.499); [arXiv 2404.10774](https://arxiv.org/abs/2404.10774)
- A hybrid pipeline (retrieval + fuzzy similarity + LLM verification) reached about 80% precision detecting hallucinated references, 15–20% relative over database-only baselines (preliminary). One factuality paper used a 0.9 similarity threshold for counting a citation as matched. — [AAAI paper](https://ojs.aaai.org/index.php/AAAI/article/download/42257/46218); [arXiv 2606.21359](https://arxiv.org/pdf/2606.21359) (both snippet-level; their domain is bibliographic citations, not text spans)
- BookNLP already emits token-offset-anchored evidence (agent/patient verbs, possessions, modifiers per character), which is extractive by construction. — [BookNLP GitHub](https://www.github.com/booknlp/booknlp)

### Inferences
- **Suggested schema per attribute:** `{attribute, value, quote, doc_id, char_start, char_end, snapshot_id, method: booknlp|llm, verifier: exact|fuzzy(score)|nli(score)}`.
- Store offsets against an immutable snapshot ID so edits don't silently break links. Re-anchor citations on later snapshots by fuzzy relocation, and mark them "stale" if relocation fails.
- **Quote normalization before matching:** Unicode NFC, curly↔straight quotes, em-dash variants, and whitespace collapse. The em-dash/encoding issue is real on macOS pasteboards. Then exact substring match.
- If exact match fails, use token-level fuzzy match (e.g. normalized Levenshtein / rapidfuzz partial_ratio ≥ ~0.9) inside the same scene only. Anything lower is rejected, not "repaired".
- "Value" should be a paraphrase-free label where possible (e.g. "red hair") and must be entailed by the quote. Run MiniCheck (or a small NLI model) with premise = quote ±1 sentence and hypothesis = "<Character> has red hair." Reject if below threshold.
- Small models also misattribute *who* an attribute belongs to. Cross-check that the quote span contains a mention whose BookNLP coreference ID matches the character, or that it is in that character's dialogue.
- Keep the UI honest: show unverified items in a separate "suggestions" lane, never in the canonical sheet.

### Gaps
- No study was found that measures hallucination rates in LLM-built character sheets for fiction, or that evaluates MiniCheck on literary/figurative text. Irony, unreliable narrators, and characters' false beliefs are likely failure modes for NLI but are unmeasured here.
- MiniCheck runtime on M1 Pro (Core ML / MLX / PyTorch-MPS) was not found.

## 3. Pixel-art sprites: paper-doll compositing, licensed part kits, attribute→part mapping, SpriteKit vs SwiftUI rendering

### Takeaway
The Universal LPC Spritesheet Character Generator is the richest layered (paper-doll) kit: 64×64 frames, many body/hair/clothing layers, and per-image credits in CREDITS.csv. But it mixes CC0, CC-BY, CC-BY-SA, OGA-BY and GPL assets, so an app must ship per-asset credits and honour share-alike/GPL terms. The project itself suggests CC0/OGA-BY-only subsets for DRM'd app stores. Kenney assets are CC0 with no attribution required, which is the lowest-friction option.

On macOS, render with nearest-neighbour sampling: `SKTexture.filteringMode = .nearest` in SpriteKit, or `.resizable().interpolation(.none)` in SwiftUI. Use integer scale factors.

### Cited Findings
- **ULPC generator license terms:**
  - CC0: no attribution required.
  - CC-BY: credit authors, don't encrypt/protect.
  - CC-BY-SA: credit, no encryption/protection, derivatives under "CC-BY-SA 4.0 or later" (as stated on that page).
  - OGA-BY: credit; DRM allowed.
  - GPL: derivatives under GPL 3.0+.

  — [ULPC Generator README](https://github.com/LiberatedPixelCup/Universal-LPC-Spritesheet-Character-Generator)
- Crediting is required for every generated sprite or image except CC0. `CREDITS.csv` lists the author, license, and source URL for every image. The generator can export a CSV/text license sheet plus JSON that preserves the configuration and credits. Credits should be discoverable in-app, e.g. a Credits screen. — [ULPC Generator README](https://github.com/LiberatedPixelCup/Universal-LPC-Spritesheet-Character-Generator)
- The README says DRM clauses are unclear for Steam / iOS App Store and recommends CC0 and/or OGA-BY assets only for those platforms. Commercial use is allowed if each license's terms are followed, and compliance is the user's responsibility. — [ULPC Generator README](https://github.com/LiberatedPixelCup/Universal-LPC-Spritesheet-Character-Generator)
- **ULPC format and animations:**
  - Default frame 64×64.
  - Oversize animations at 128px and 192px (slash/thrust/walk/tools, defined in `sources/custom-animations.ts`).
  - Original LPC animations: spellcast, slash, thrust, walk, shoot, hurt, for adult male/female bases.
  - LPCE adds bow, climb, run, jump, and child/elderly bases, many not yet drawn.

  — [ULPC Generator README](https://github.com/LiberatedPixelCup/Universal-LPC-Spritesheet-Character-Generator)
- Kenney game assets are "public domain licensed (CC0)", usable commercially, and attribution is optional. The only stated ask is not to use the Kenney logo separately. — [Kenney support page](https://kenney.nl/support)
- **SpriteKit:**
  - `SKTexture.filteringMode` defaults to `.linear`, which blurs when scaled.
  - `.nearest` samples the nearest texel and gives crisp, pixelated output.
  - Known caveat: setting it on `SKEmitterNode` particle textures reportedly has no effect.

  — [Apple SKTexture.filteringMode](https://developer.apple.com/documentation/spritekit/sktexture/filteringmode); [Apple forums thread 723144](https://developer.apple.com/forums/thread/723144)
- SwiftUI `Image.Interpolation.none` means no interpolation of image data and applies with `.resizable()`. — [Apple Image.Interpolation](https://developer.apple.com/documentation/swiftui/image/interpolation)
- Pixels must align to screen pixels or scaling interpolates anyway. — [archived Stack Overflow answer](https://kiwix.lema.org/stackoverflow.com_en_all_2023-11/questions/21738771/how-to-use-pixel-art-in-an-app) (community source)

### Inferences
- **Compositing approach:** Pre-composite each character's layers once, with Core Graphics/Core Image at native 64×64 or on a CGContext with `interpolationQuality = .none`, into a cached sheet keyed by hash(attribute set). Then display.
  - SwiftUI `Canvas` + `TimelineView(.animation)` is enough for a storyboard with a few idle or walk loops.
  - SpriteKit (`SpriteView` in SwiftUI) is better if you want scene backgrounds, camera pans, or many simultaneous animated actors.
  - Draw at integer multiples (×2/×3/×4), and account for Retina backing scale (2×) so that 1 sprite pixel = N whole device pixels.
- **Attribute→part mapping:**
  - Use a closed vocabulary per slot: body/skin tone, hair style, hair colour (palette swap), torso, legs, feet, headwear, accessory, expression/emotion.
  - Map extracted, *cited* attributes through a deterministic lookup table, using synonyms → canonical value → asset ID.
  - When no citation exists, use a neutral default and visibly mark it "unspecified", e.g. a greyed slot, so the art never implies facts the text doesn't state.
  - Emotion can drive expression layers or small overlays such as emote bubbles.
  - Setting (indoor/forest/town/night) maps to a CC0 tileset background.
- **Licensing strategy for a local personal app:** Distribution triggers the obligations. If the app stays personal/unpublished, risk is minimal, but generated storyboards that are shared or exported still need the credit list.
  - Safest shippable set: CC0 (Kenney) + OGA-BY LPC subset, filtered via CREDITS.csv license column.
  - CC-BY-SA layers make composite sprites share-alike.
  - GPL layers impose GPL on the art derivative.
- The **author avatar** can be just another composited LPC/Kenney character with user-chosen parts, so no extraction is needed.

### Gaps
- The LPC style guide page (lpc.opengameart.org) returned HTTP 403. Whether *original* LPC entries are CC-BY-SA 3.0 + GPL 3.0 dual-licensed was not verified from a primary page in this session; the README speaks of CC-BY-SA 4.0+ for derivatives.
- No specific Kenney modular/paper-doll character pack was verified. Which Kenney packs offer layered, mix-and-match character parts at a size compatible with LPC 64×64 still needs checking on kenney.nl/assets.
- No benchmark comparing SpriteKit vs SwiftUI Canvas performance for small sprite counts on macOS was found.

## 4. Overnight processing on macOS (launchd, pmset wake, sleep/lid behaviour, thermal limits, background APIs, resumable jobs, diffing)

### Takeaway
A user LaunchAgent with `StartCalendarInterval` is the right trigger, but launchd cannot wake the Mac and guarantees nothing about power state. Pair it with:
- a scheduled wake (`pmset repeat wakeorpoweron`, needs root once, reportedly unreliable on Sequoia from deep idle)
- a `caffeinate -i` / IOPM power assertion while the job runs
- a catch-up design that runs on next wake or app launch

Design the job to be idempotent and checkpointed per scene, because it can be suspended mid-run in DarkWake. `BGTaskScheduler` is not a macOS API; `NSBackgroundActivityScheduler` is the in-app alternative but gives no exact timing.

### Cited Findings
- Apple's documentation: if a `StartCalendarInterval` job's time passes while the Mac is asleep, it runs on wake. If the Mac is off, it doesn't run until the next scheduled time. Other launchd job types and cron are skipped during sleep/off. — [Apple: Scheduling Timed Jobs](https://developer.apple.com/library/archive/documentation/MacOSX/Conceptual/BPSystemStartup/Chapters/ScheduledJobs.html)
- **Lid state is the variable** (developer forum thread, 2025/26, accepted answer):
  - Lid open while asleep: the job starts in DarkWake at the scheduled time, then may be suspended mid-run until full wake. Seen on macOS 12, 15 and 26.
  - Lid closed: the job doesn't run until the lid opens.
  - Desktop Macs: unknown.
  - No API lets an app detect or control DarkWake.

  — [Apple Developer Forums thread 815034](https://developer.apple.com/forums/thread/815034)
- Apple DTS (Quinn): "launchd doesn't guarantee anything about the power state of the system when it starts your job based on StartCalendarInterval". Behaviour also depends on battery vs mains, Battery settings, and pmset settings. — [thread 815034](https://developer.apple.com/forums/thread/815034)
- An Apple engineer stated launchd has never been able to wake the Mac; wakes must be scheduled separately (e.g. `IOPMSchedulePowerEvent`). A common workaround is `sudo pmset repeat wakeorpoweron MTWRFSU 02:55:00` a few minutes before the job, plus `caffeinate` to finish before sleep. — [search summary of Apple forums thread 52369 & community guides](https://developer.apple.com/forums/thread/52369); [dev.to guide](https://dev.to/arjun_adhikari_4ac4ca1052/cron-not-working-on-mac-how-to-fix-the-macos-sleep-trap-with-launchd-3l4g) (secondary; IOPMSchedulePowerEvent quote not verified on a fetched page)
- On macOS Sequoia 15.6, a user reported a `wakeorpoweron` schedule visible in `pmset -g sched` that failed to wake the Mac from deep idle. Short sleeps worked; there is no confirmed fix. — [Apple Discussions Japan](https://discussionsjapan.apple.com/thread/256125968) (single anecdotal report)
- **`NSBackgroundActivityScheduler`** (Foundation, macOS) is the in-app API for deferrable periodic work. It has interval, tolerance, QoS, and repeats settings, plus `shouldDefer`, which the handler should honour by returning `.deferred`. The system picks timing based on conditions. `BGTaskScheduler` (BackgroundTasks) is an iOS/iPadOS API, not for native macOS apps. — [Apple NSBackgroundActivityScheduler docs](https://developer.apple.com/documentation/foundation/nsbackgroundactivityscheduler). Caveat: the page content didn't render and the summary came from the fetch model's general knowledge. Treat this as unverified but consistent with Apple's long-standing API.
- **Thermal:**
  - No M1 Pro–specific sustained MLX inference benchmark was found.
  - Laptop chassis throttle under sustained load more than a Mac Studio.
  - One 2026 lab test says MLX's high GPU utilisation means higher power draw and earlier throttling.
  - Single-blog M4 Max figures: burst 103 → sustained 72 tok/s; about 45% throughput drop above about 75 W package power.
  - A generic rule of thumb is a 10–20% sustained drop versus the first minute.

  All of these are low-authority, single sources. — [Contra Collective 2026](https://contracollective.com/blog/apple-silicon-sustained-throughput-thermal-throttling-m4-m5-pro-m5-max-2026); [markaicode M4 Max benchmark](https://markaicode.com/benchmarks/ollama-deepseek-r2-m4-max-throughput-benchmark/); [technolynx](https://technolynx-site.pages.dev/post/mac-system-performance-test-ai)

### Inferences
- **Recommended trigger stack:**
  1. A user LaunchAgent (`~/Library/LaunchAgents`, `StartCalendarInterval` e.g. 02:30) runs a headless CLI from the app bundle. An app-embedded agent registered via `SMAppService.agent` avoids a hand-installed plist.
  2. An optional one-time `pmset repeat wakeorpoweron` (needs admin) at 02:25.
  3. The job holds `caffeinate -i -s` (or an `IOPMAssertionCreateWithName` PreventUserIdleSystemSleep assertion) for its duration.
  4. Gate on AC power. Skip or limit work on battery, since `pmset` assertions like `-s` only hold on AC.
  5. If missed (lid closed, off, failed wake), the app runs the batch on next launch or wake, or via `NSBackgroundActivityScheduler` with a tolerance window.
- **Lid closed:** A MacBook with the lid closed and no external display sleeps. Per the forum thread, the job then simply waits until the lid opens. Tell the user "leave lid open on power", or accept morning catch-up.
- **Resumable job design:**
  - A SQLite job table with one row per (snapshot_id, scene_id, stage), with states pending/running/done/failed, an attempt count, and the model+prompt version.
  - Make each stage idempotent and commit after each scene.
  - On start, reset stale "running" rows older than N minutes.
  - Because DarkWake can freeze the process mid-inference, never hold long transactions. Write outputs to temp then atomically rename.
- **Thermal and power throttling:**
  - Monitor `ProcessInfo.thermalState` and pause at `.serious`/`.critical`.
  - Use a 4-bit 7–9B model with a short context per scene (≤4K), so memory stays well within 16GB alongside BookNLP.
  - Expect sustained throughput below burst. An overnight window makes speed largely irrelevant, so prioritise correctness: verifier passes, NLI.
- **Diffing the day's changes:**
  - Take an end-of-day snapshot. Options: content-addressed copies in an app-managed store, or a private git repo per manuscript.
  - Compute changed scenes by hashing scene-segmented text, using a diff library such as Myers diff at paragraph level.
  - Re-run extraction only on changed scenes plus neighbours.
  - Re-anchor old citations into the new snapshot via fuzzy relocation, and flag citations whose source text was deleted as "source removed" rather than silently keeping them.

### Gaps
- `man pmset` was not fetched. Exact semantics of `repeat` vs `schedule`, the AC-only behaviour of `caffeinate -s`, and clamshell behaviour were not verified from the primary source this session.
- There are no measured M1 Pro sustained MLX tokens/sec or thermal numbers. Measure locally with `powermetrics` over 30+ minutes.
- `SMAppService` agent registration details and sandbox interaction with LaunchAgents were not researched.
- Apple's official statement of `BGTaskScheduler` platform availability was not directly verified (the documentation page did not render).
