# On-device LLM options for a native macOS line-editor (MLX, M1 Pro 16 GB, CLT-only)

Research date: 2026-11-26. Target box verified locally: Apple M1 Pro, 16 GB (17179869184 bytes), macOS 27.3 (Darwin 27.3.0), Swift 6.4.2, `xcode-select -p` = /Library/Developer/CommandLineTools.

## 1. Which open-weight ~1–9B instruct models are best at line-level editing judgment? Licenses? GEC/editing benchmarks?

### Takeaway
I found no 2025–2026 benchmark that tests 3–4B models on BEA-2019/JFLEG under current conditions. The best published numbers for 8–9B instruct models show they over-correct by default; they get close to dedicated GEC systems only with edit-level voting or ranking. Qwen3.5-4B (Apache-2.0, Feb 2026) is the strongest-documented small candidate. Qwen3-8B / Qwen3.5-9B is the step up. Either way the app should keep edits minimal by design: span-level JSON, several samples, then voting.

### Cited Findings
- **Over-correction is the main failure mode for general-purpose LLMs on grammatical error correction (GEC).** In a 2026 paper, 8–9B instruct models with greedy decoding scored BEA-2019 F0.5: gemma-2-9b-it 59.5, Llama-3.1-8B-Instruct 54.0, Qwen3-8B 56.3. JFLEG GLEU: 62.6 / 36.2 / 58.9 — [Edit-level Majority Voting (arXiv 2605.13624)](https://arxiv.org/html/2605.13624)
- **Edit-level majority voting raises these scores without any training.** It samples several outputs and keeps only the edits that appear in at least τ of them. With voting, BEA-2019 F0.5 went to Qwen3-8B 68.7, gemma-2-9b-it 64.0, Llama-3.1-8B 63.1. Qwen3-8B+voting came within about 2 points of GECToR (bert-base) at 70.0. A fine-tuned GEC model (EPO, Llama2-7B) reached 74.6. For Llama-3.1-8B on CWEB-G, F0.5 rose 14 points, driven by higher precision — [arXiv 2605.13624](https://arxiv.org/html/2605.13624)
- **The two benchmarks reward different things.** BEA-2019 scores minimal edits. JFLEG also accepts fluency rewrites. An earlier analysis found the BEA-2019 scorer penalizes edits humans accept, while JFLEG's multiple references track human judgment better — [GPT-3 GEC analysis (arXiv 2303.14342)](https://arxiv.org/html/2303.14342v1)
- **Very small, older models are weak at GEC.** A 2026 study (GPT-2, Gemma 2B, TinyLlama 1.1B, GPT-Neo-125M) found small language models "far behind" GPT-3.5/4 on grammar correction. Average small-model F0.5 on JFLEG was about 5, and fine-tuning barely changed it. Secondary listings quote conflicting figures (e.g. 71.24 F0.5 on BEA-2019, which looks like a GECToR baseline), so check the paper before relying on any number — [arXiv 2601.03874](https://arxiv.org/pdf/2601.03874); [ResearchGate listing](https://www.researchgate.net/publication/399559646_Evaluating_Small_Decoder-Only_Language_Models_for_Grammar_Correction_and_Text_Simplification)
- **There is also work on adapting LLMs for minimal-edit GEC** — [arXiv 2506.13148](https://arxiv.org/pdf/2506.13148) (I did not read it in depth)
- **Qwen3.5-4B model card facts:**
  - License Apache-2.0; released Feb 2026.
  - 4B language model; HF metadata shows 5B including the vision encoder.
  - Hybrid architecture: Gated DeltaNet linear-attention layers plus 1-in-4 gated full-attention layers, 32 layers total.
  - 262K native context.
  - Thinking is ON by default. Disable it with `chat_template_kwargs: {enable_thinking: false}`; the `/no_think` soft switch from Qwen3 is no longer supported.
  - Scores: IFEval 89.8, IFBench 59.2, MMLU-Pro 79.1.
  - [Qwen/Qwen3.5-4B model card](https://huggingface.co/Qwen/Qwen3.5-4B)
- **A 9B sibling exists.** Qwen3.5-9B 4-bit MLX builds exist (lmstudio-community build used in M1 Pro benchmarks) — [kapitsa PR #86](https://github.com/nace-ai/kapitsa/pull/86)
- **Apple's own comparison of its on-device model.** The ~3B Apple Foundation Model is "competitive with Qwen-3-4B and Gemma-3-4B in English" and "performs favorably against Qwen-2.5-3B" (qualitative, no numbers) — [Apple ML Research, 2025 foundation model updates](https://machinelearning.apple.com/research/apple-foundation-models-2025-updates)

### Inferences
- **The editor's design matches what the evidence says works.** The UI shows spans with 2–3 options, never full rewrites. That is the "edit-level" framing, and it is where LLM precision is most controllable. Run N=3–5 samples at low temperature and keep only spans flagged by at least k samples. This ports the majority-voting precision gain directly to "flag-a-span" mode.
- **Ranking for a 16 GB M1 Pro (judgment, not benchmarked by me):**
  - (a) Qwen3.5-4B 4-bit, non-thinking mode: default. Apache-2.0, strong instruction-following.
  - (b) Qwen3-8B or Qwen3.5-9B 4-bit: quality tier. Fits, but tight; see section 2.
  - (c) Apple's on-device FM: zero-download baseline.
  - Other plausible candidates I did not verify this session: Gemma 3 4B / Gemma 3n (Gemma Terms of Use, not OSI), Llama 3.2 3B (Llama Community License), Phi-4-mini (believed MIT), IBM Granite (believed Apache-2.0), SmolLM3-3B (believed Apache-2.0). Confirm licenses on the HF cards before shipping.
- **For a style editor, BEA-2019 F0.5 is the better proxy for "don't over-edit"** (precision-weighted, minimal edits). JFLEG is the better proxy for fluency suggestions. Tone, concision and hedging have no standard benchmark, so a small in-house eval set will be needed.

### Gaps
- **No 2025–2026 BEA-2019/JFLEG/EditEval/CoEdIT results for Qwen3.5-4B, Gemma 3 4B, Phi-4-mini or Llama 3.2 3B.** Searches returned only 8–12B results. CoEdIT (Grammarly's Flan-T5 instruction-tuned editing model and dataset) and EditEval were not retrieved in this session. Their relevance as an eval set for tone/concision/clarity is likely high but unverified here.
- **The mlx-community repos were not individually checked.** Exact repo names such as `mlx-community/Qwen3.5-4B-4bit` and `-8bit` are unverified.
- **Licenses not verified this session:** Gemma, Llama, Phi, Granite, SmolLM.

## 2. Realistic tokens/s and TTFT on M1 Pro 16 GB (3–4B vs 7–9B, 4-bit); memory headroom

### Takeaway
On an M1 Pro 16 GB, stock mlx-lm decodes at about 46 tok/s for Qwen3.5-4B 4-bit and about 30 tok/s for Qwen3.5-9B 4-bit. Prefill runs at roughly 280–300 tok/s (4B) and roughly 160–170 tok/s (9B). Peak memory is about 4.4–7.2 GB for 4B and 7–9.6 GB for 9B. A 4B model leaves comfortable headroom next to an app. A 9B model is feasible but contends with everything else in 16 GB.

### Cited Findings
- **Qwen3.5-4B 4-bit decode speed on M1 Pro 16 GB, same protocol across engines:**

  | Engine | Decode tok/s |
  |---|---|
  | mlx-lm | 46.4 |
  | LM Studio | 47.3 |
  | oMLX | 54.6 |
  | Ollama MLX runner | 55.3 |
  | mlx-serve | 62.3 |
  | Kapitsa | 85.5 |

  — [kapitsa PR #66/#75](https://github.com/nace-ai/kapitsa/pull/75)
- **Qwen3.5-4B, Oct 2026 run with 4K and 16K prompts:**

  | Engine | Decode tok/s | Prefill tok/s (4K / 16K) | Follow-up turn latency | Peak memory |
  |---|---|---|---|---|
  | Rapid-MLX 0.16.3 | 51.5–55.1 | 284 / 286 | 0.76 s | 7.2 GB |
  | Kapitsa | 78–89 | ~302 | 0.11–0.15 s | 4.4 GB |

  — [kapitsa PR #86](https://github.com/nace-ai/kapitsa/pull/86)
- **Qwen3.5-9B 4-bit (lmstudio-community MLX):**

  | Engine | Decode tok/s | Prefill tok/s (4K / 16K) | Follow-up turn latency | Peak memory |
  |---|---|---|---|---|
  | mlx-lm 0.32.2 | 29.7–31.2 | 170 / 165 | 0.59–0.71 s | 9.6 GB |
  | mlx-serve (MTP speculative) | 37.4–37.9 | 159 / refused (own memory check) | 0.79 s | 7.0 GB |
  | Kapitsa + DFlash drafter | 47–54 | — | — | 7.8 GB |

  — [kapitsa PR #86](https://github.com/nace-ai/kapitsa/pull/86)
- **Caveat on the kapitsa numbers:** they are single-author, single-machine, self-published benchmarks; TTFT is not reported; quant configs differ by engine — [kapitsa PR #86](https://github.com/nace-ai/kapitsa/pull/86)
- **Independent run:** qwen3.5:4b-mlx on M1 Pro 16 GB: 42.2 tok/s, **TTFT 4.4 s** (prompt size unknown) — [MetriLLM result](https://metrillm.dev/result/018305c7-9409-4033-8e5a-80a086f5ad50)
- **8B-class proxy:** Qwen3-VL-8B 4-bit on M1 Pro (16-core GPU): about 31.6 tok/s at 1K context and 22.6 tok/s at 8K context — [oMLX benchmark](https://omlx.ai/benchmarks/performance/747litp5)
- **Apple's on-device model:** 2-bit QAT weights, 8-bit KV cache, and KV sharing between blocks that cuts KV memory 37.5% and improves TTFT — [Apple ML Research](https://machinelearning.apple.com/research/apple-foundation-models-2025-updates). About 30 tok/s is reported on iPhone 15/16 Pro by secondary blogs; sources conflict on which device. No Mac/M1 numbers were found — [search summary sources: dev.to](https://dev.to/arshtechpro/apples-foundation-models-framework-run-ai-on-device-with-just-a-few-lines-of-swift-lbp)

### Inferences
- **Per-span latency budget.** A JSON reply for one sentence carries 2–3 options per span, roughly 80–200 output tokens. At about 46 tok/s (4B, mlx-lm) that is roughly 2–4 s per sentence. At about 30 tok/s (9B) it is roughly 3–7 s. Prefill for a ~500-token instruction plus context costs about 1.7 s (4B) or about 3 s (9B) when the cache is cold, and a fraction of that with prefix reuse (section 6).
- **Memory budget.** On 16 GB, macOS plus a SwiftUI app plus a browser realistically leaves about 8–10 GB for the model. 4B 4-bit (~2.5–3 GB of weights) is safe. 8/9B 4-bit (~5 GB weights, 7–9.6 GB peak) risks memory pressure or swap, and Metal working-set limits may bite (exact limit unverified). 8-bit 4B (~4.5 GB) is a viable quality/speed middle ground.
- **Throughput can also come from the engine.** Speculative decoding (MTP/DFlash) gave +25–70% on the 9B. That is available in some sidecar servers, not verified in mlx-swift-lm.

### Gaps
- No controlled TTFT numbers for short (≤1K) prompts on M1 Pro.
- No measured numbers for 8-bit 4B on M1 Pro.
- No measured Foundation Models throughput on M1-class Macs.
- The Metal `recommendedMaxWorkingSetSize` on a 16 GB M1 Pro was not verified.
- I did not run local benchmarks. mlx-lm is not installed in ~/ds, and the venv's python symlink points at a removed uv interpreter.

## 3. mlx-swift / mlx-swift-lm state (2025–2026); can it build with SwiftPM + Command Line Tools only?

### Takeaway
**No, not out of the box.** The mlx-swift README states that SwiftPM on the command line cannot build the Metal shaders and the final build "has to be done via Xcode" (xcodebuild). I verified on this Mac that the Command Line Tools have no `metal` compiler and no `xcodebuild`. The library itself is mature and well-featured: mlx-swift-lm 3.x adds MLXGuidedGeneration (JSON Schema/EBNF constrained decoding) and an MLXFoundationModels bridge. The CLT-only path needs a workaround: ship a prebuilt `mlx.metallib`, or install Xcode / the Metal toolchain.

### Cited Findings
- **mlx-swift README on the build limitation:** "SwiftPM (command line) cannot build the Metal shaders so the ultimate build has to be done via Xcode." It adds that xcodebuild can do command-line builds (e.g. `xcodebuild test -scheme mlx-swift-Package -destination 'platform=OS X'`), and that submodules must be initialized first with `git submodule update --init --recursive` — [ml-explore/mlx-swift README](https://github.com/ml-explore/mlx-swift)
- **The metallib is looked up by a fixed filename.** mlx-swift's Package.swift defines `METAL_PATH` as `"default.metallib"` — [mlx-swift Package.swift](https://fr.github.com/ml-explore/mlx-swift/blob/main/Package.swift)
- **The CMake build is an alternative,** using CMake + Ninja with the Metal backend on by default on macOS — [mlx-swift README](https://github.com/ml-explore/mlx-swift); [mattt/mlx-swift fork](https://github.com/mattt/mlx-swift)
- **Local verification (this machine, 2026-11-26):**
  - `xcrun -f metal` → "unable to find utility 'metal'"
  - `xcrun -f xcodebuild` → not found
  - Swift 6.4.2, target arm64-apple-macosx27.3.0
  - The pip wheel ships a prebuilt shader library at `~/ds/lib/python3.12/site-packages/mlx/lib/mlx.metallib` (mlx 0.32.0 + mlx_metal 0.32.0 installed).
- **mlx-swift-lm (current main = 3.x, install `.upToNextMinor(from: "3.32.3")`):**
  - Products: MLXLLM, MLXLMCommon, MLXVLM, MLXEmbedders, MLXGuidedGeneration ("Grammar-constrained generation (JSON Schema or EBNF) for any MLX model"), MLXFoundationModels (a bridge to `FoundationModels.LanguageModel`, which "Requires the macOS/iOS/visionOS 27.0 SDK"), and MLXHuggingFace macros.
  - Dependencies: swift-huggingface ≥0.9.0 and swift-transformers ≥1.3.0.
  - Supports LoRA/full fine-tuning.
  - [ml-explore/mlx-swift-lm README](https://github.com/ml-explore/mlx-swift-lm)
- **ChatSession** is the recommended high-level API and "manages the KV cache for you" — [mlx-swift-lm docs (Algolia DocSearch)](https://docsearch.algolia.com/mcp/docs/repo/ml-explore/mlx-swift-lm). The releases list includes "Add structured ChatSession continuation" (PR #313) — [mlx-swift-lm releases](https://github.com/ml-explore/mlx-swift-lm/releases)

### Inferences
- **Workaround A (most likely to work; UNVERIFIED for mlx-swift).** Build with `swift build` (compiles the C++/Swift; shaders are skipped). Then copy a version-matched `mlx.metallib` from the `mlx-metal` pip wheel next to the executable, or into the app bundle as `default.metallib`. MLX core searches colocated and bundle paths for the metallib. Risk: the wheel's mlx core version must exactly match the mlx C++ submodule commit pinned by the mlx-swift release. A mismatch means missing or renamed kernels and runtime crashes. Pin both.
- **Workaround B.** Install only the Metal toolchain: since Xcode 26 the Metal compiler has been a separate downloadable component. That requires xcodebuild, i.e. Xcode, so it is probably not possible with CLT alone (unverified). Or install full Xcode once, just for building.
- **Workaround C.** Use the CMake build of mlx-swift, which invokes `xcrun metal`. That fails here too unless the metal compiler is present.
- **Workaround D (sidecar).** Avoid the issue entirely with a Python mlx-lm sidecar. The pip wheel ships a prebuilt metallib, so no shader compilation is needed (section 4).
- **Bottom line:** for a CLT-only environment, the cheapest robust path is a sidecar for v0, or a one-time Xcode install if a pure-Swift single binary is required.

### Gaps
- I did not find a GitHub issue that confirms (or refutes) the "copy pip mlx.metallib next to a `swift build` binary" trick with current mlx-swift.
- Whether the macOS 27 CLT can fetch the Metal toolchain without Xcode is unverified.
- mlx-swift's latest version tag and minimum macOS were not stated on the fetched README (README example still says `from: "0.10.0"`, which is stale).

## 4. Alternatives: Apple Foundation Models, llama.cpp, MLX-Python sidecar

### Takeaway
- **Apple Foundation Models:** the lowest-friction option. No model download, @Generable constrained decoding guaranteed by the OS, and a plain Swift API that should need no Metal compilation. Its limits are a 4,096-token on-device context and a ~3B 2-bit model, with editing quality untested.
- **llama.cpp:** builds with CMake/CLT and offers mature GBNF/JSON-schema grammars. Whether its Metal shaders compile at runtime from embedded source (so no offline metallib is needed) is unverified here.
- **mlx-lm Python sidecar:** sidesteps the shader issue, but stock `mlx_lm.server` reportedly ignores `response_format`.

### Cited Findings
- **Apple on-device model, per Apple ML Research** ([source](https://machinelearning.apple.com/research/apple-foundation-models-2025-updates)):
  - ~3B parameters, 2-bit QAT weights.
  - @Generable guided generation: the framework injects the response format into the prompt, and an OS daemon applies constrained decoding plus speculative decoding.
  - Tool protocol; rank-32 adapters, which must be retrained for every base-model version.
  - 15 languages.
- **WWDC25 session:** guided generation "fundamentally guarantees structural correctness using a technique called constrained decoding" — [WWDC25 session 286](https://developer.apple.com/videos/play/wwdc2025/286/?time=175)
- **On-device context window is 4,096 tokens per session,** shared by instructions, prompts, tools and responses (secondary sources). Since iOS 26.4 apps can read the size at runtime — [dev.to explainer](https://dev.to/arshtechpro/apples-foundation-models-framework-run-ai-on-device-with-just-a-few-lines-of-swift-lbp); [blakecrosley.com](https://blakecrosley.com/blog/apple-foundation-models-framework)
- **WWDC26 (June 2026) announcements:**
  - The framework is going open source, with a utilities package updated between OS releases — [Apple WWDC26 session 241](https://developer.apple.com/videos/play/wwdc2026/241/)
  - The on-device model is now multimodal (image input).
  - A new `LanguageModel` protocol for third-party providers (Gemini preview).
  - PrivateCloudComputeLanguageModel with 32K context and reasoning.
  - Built-in tools, an Evaluations framework, a Python SDK and an `fm` CLI.
  - The last five points come from secondary coverage — [daily.dev](https://daily.dev/posts/w3jcwwzir); [fonearena](https://www.fonearena.com/blog/484623/apple-wwdc26-foundation-models-gemini-support-xcode-27-agentic-coding-tools.html); [dev.to WWDC26](https://dev.to/hariharanjagan/whats-new-in-apples-foundation-models-framework-at-wwdc-2026-5227)
- **MLX models can run behind the Foundation Models API.** mlx-swift-lm's MLXFoundationModels bridges MLX models into `LanguageModelSession` and supports `@Generable` via MLXGuidedGeneration (needs the 27.0 SDK) — [mlx-swift-lm README](https://github.com/ml-explore/mlx-swift-lm)
- **Availability** is limited to Apple-Intelligence-eligible devices. No source in this session stated the M1 minimum explicitly — [blakecrosley.com](https://blakecrosley.com/blog/apple-foundation-models-framework)
- **mlx-lm sidecar:**
  - A third-party PR reports that `mlx_lm.server` never reads `response_format`, so typed calls come back as prose — [agency-lang PR #1112](https://github.com/egonSchiele/agency-lang/pull/1112). A blog reports the same silent fallback — [contracollective blog](https://contracollective.com/blog/structured-json-output-grammar-constrained-decoding-m5-max-mlx-2026). Both are unofficial and unverified against current source.
  - MLX servers that do support JSON-schema `response_format`:
    - mlx-vlm (also does automatic prefix caching) — [mlx-vlm PyPI](https://pypi.org/project/mlx-vlm/)
    - mlx-openai-server (with `--prompt-cache-size`) — [PyPI](https://pypi.org/project/mlx-openai-server/)
    - vllm-mlx (lm-format-enforcer, prefix caching, paged KV) — [GitHub](https://github.com/waybarrios/vllm-mlx)
    - mlx-optiq (drop-in for mlx_lm.server; prefix cache inherited from mlx-lm, on by default) — [mlx-optiq docs](https://mlx-optiq.com/docs/serve)
    - LM Studio (MLX engine with structured output) — [LM Studio structured output docs](https://lmstudio.ai/docs/advanced/structured-output)

### Inferences
- **Foundation Models is the ideal "tier 0" on this Mac** (macOS 27.3, M1 Pro is believed Apple-Intelligence-eligible, unverified here).
  - **For:** zero download, zero memory cost to the app (the model lives in a system daemon), and guaranteed-valid @Generable structs (e.g. `struct SpanEdit { range; category; options: [String] }`).
  - **Against:** a 4K context forbids sending the whole document. Send the sentence plus a short local window. Quality on nuanced tone and hedging is unknown, and there is no sampling control comparable to MLX.
  - Whether the FoundationModels framework links fine with `swift build` under CLT is not verified, but it is a system framework and needs no Metal compilation, so it is likely OK.
- **Sidecar pattern.** A Swift app spawns `python -m mlx_lm server` (or mlx-openai-server / LM Studio headless) on localhost and talks to it over HTTP. This is the fastest way to start under CLT-only and gives prompt caching and grammar backends for free. Costs: a Python runtime dependency and process management. The user already runs headless LM Studio for another project (PicoBridge), which is a precedent.

### Gaps
- I found no source confirming FoundationModels availability or performance on M1-generation Macs specifically.
- I did not verify that the FoundationModels on-device context is still 4,096 on macOS 27.
- llama.cpp Swift bindings, runtime Metal compilation under CLT, and GBNF reliability were not researched in this session (tool budget).

## 5. Constrained / grammar-guided JSON decoding (Swift MLX or sidecar); reliability with small models

### Takeaway
Constrained decoding is now available natively in Swift: mlx-swift-lm's MLXGuidedGeneration supports JSON Schema and EBNF, and Foundation Models offers @Generable. On the Python side the documented route is a logits processor backed by llguidance, XGrammar or Outlines. Do not rely on `response_format` in stock mlx_lm.server.

### Cited Findings
- **mlx-swift-lm:** MLXGuidedGeneration is "a standalone primitive that constrains any MLX model's output to a schema" (JSON Schema or EBNF) — [mlx-swift-lm README](https://github.com/ml-explore/mlx-swift-lm)
- **Outlines on MLX** uses mlx_lm's `generate_step` logits processors to mask logits. The Outlines llguidance backend lists MLX-LM as a supported model type with a JSON-schema processor factory — [Outlines llguidance backend docs](https://dottxt-ai.github.io/outlines/main/api_reference/backends/llguidance)
- **The llguidance Python package has an `llguidance.mlx` module.** A Rust MLX port masks disallowed tokens to −inf via llguidance — [mlxrs structured.rs](https://docs.rs/crate/mlxrs/0.1.0/source/src/lm/structured.rs)
- **XGrammar supports Apple Silicon** with cheap mask computation (a May 2026 blog; secondary source) — [contracollective blog](https://contracollective.com/blog/structured-json-output-grammar-constrained-decoding-m5-max-mlx-2026). XGrammar paper: [arXiv 2411.15100](https://arxiv.org/html/2411.15100v2)
- **A community Swift structured-output package exists** — [gmh5225/mlx-swift-structured](https://github.com/gmh5225/mlx-swift-structured) (not evaluated)
- **XGrammar and llguidance both support rollback for speculative decoding** — [TensorRT-LLM blog](https://nvidia.github.io/TensorRT-LLM/1.3.0rc22/blogs/tech_blog/blog12_Combining_Guided_Decoding_and_Speculative_Decoding.html)

### Inferences
- **Grammar constraints guarantee syntax, not content.** For span-flagging, the schema should constrain:
  - (a) `category` to an enum (tone | concision | clarity | hedging);
  - (b) `options` to minItems 2 / maxItems 3;
  - (c) `span` as an exact quoted substring (verify app-side with string search) rather than character offsets, which small models get wrong.
- **Leave reasoning out of the schema.** Turn off Qwen3.5 thinking mode, or the grammar will fight the `<think>` block. Avoid a "rationale" field before the options unless it is short and capped.
- **The "never compose new prose" guardrail cannot be enforced by a grammar.** Enforce it app-side: reject an option whose edit distance from the span exceeds a ratio, or which adds new sentences.

### Gaps
- No quantitative reliability numbers (schema-valid rate, quality degradation under constraints) for 3–4B models under constrained decoding.
- No benchmark of MLXGuidedGeneration's overhead.

## 6. Prompt/KV-cache reuse for many short per-sentence calls over the same document

### Takeaway
All three stacks support prefix/KV reuse: mlx-swift-lm via ChatSession plus a saved prompt cache, mlx-lm and its derivative servers via prefix caching, and Foundation Models implicitly per session. The right structure is a fixed system prompt plus a document-context prefix computed once, then a per-sentence suffix. Reuse drops follow-up latency from multi-second cold prefill to sub-second.

### Cited Findings
- **mlx-swift-lm:** ChatSession maintains history and manages the KV cache — [mlx-swift-lm docs](https://docsearch.algolia.com/mcp/docs/repo/ml-explore/mlx-swift-lm). A third-party port documents `ChatSession.saveCache(to:)` for prefilling and saving a prompt cache, and notes rotating-cache metadata is not compatible across mlx-swift-lm / mlx-lm / mlxrs — [mlxrs prompt cache source](https://docs.rs/crate/mlxrs/0.1.0/source/src/lm/cache/prompt.rs). mlxrs does incremental prefill when a new prompt starts with the cached tokens — [mlxrs session.rs](https://docs.rs/crate/mlxrs/0.1.0/source/src/lm/session.rs)
- **Measured "follow-up" latency** on an M1 Pro with 4K–16K context reused: 0.11–0.81 s (4B) and 0.18–0.79 s (9B) depending on engine, versus about 14 s / about 25 s cold prefill of 4K tokens at ~290 / ~165 tok/s — [kapitsa PR #86](https://github.com/nace-ai/kapitsa/pull/86) (latencies quoted; cold-prefill times are my arithmetic from the quoted prefill rates)
- **mlx-optiq:** prefix cache inherited from mlx-lm, on by default — [mlx-optiq](https://mlx-optiq.com/docs/serve). mlx-vlm offers automatic prefix caching — [mlx-vlm PyPI](https://pypi.org/project/mlx-vlm/)
- **Foundation Models:** the 4,096-token budget covers instructions, prompts, tool definitions and responses for the whole session — [dev.to](https://dev.to/arshtechpro/apples-foundation-models-framework-run-ai-on-device-with-just-a-few-lines-of-swift-lbp)

### Inferences
- **Do not use a single growing ChatSession per document.** History would accumulate every prior sentence's answers. Instead, prefill a cache for `[system prompt + style guide + doc summary/paragraph]` once, then for each sentence clone or restore that cache and append only the sentence. In Python, mlx-lm's prompt-cache APIs do this (`make_prompt_cache` / `cache_prompt` exist in mlx-lm per training knowledge, unverified this session).
- **The Qwen3.5 hybrid architecture changes the cache math.** Gated DeltaNet layers carry recurrent state rather than a growing KV, which keeps memory low. But "trim cache back to the prefix" may not work like plain KV truncation; it needs snapshot/restore instead. This is unverified and should be tested.
- **Foundation Models:** create a fresh `LanguageModelSession` per paragraph with short instructions (to stay under 4K), and prewarm it. Prewarm API behavior was not verified this session.

### Gaps
- I did not read ChatSession.swift or the MLXGuidedGeneration source to confirm cache cloning/restoring or compatibility with constrained decoding.
- No source on whether Foundation Models reuses a KV prefix across `respond` calls within a session (internal behavior is undocumented in the fetched sources).
- No measured per-sentence end-to-end latency with a warm prefix cache for short (~500-token) prefixes.
