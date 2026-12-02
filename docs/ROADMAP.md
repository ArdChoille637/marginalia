# Roadmap — v0.2 (draft, 2026-11-26)

**All Swift, no Python.** No milestone needs Xcode: MLX Swift is proven to build with Command Line Tools (research/06). Each milestone ends with something you can try.

| # | Milestone | What you can do at the end | Needs | Status |
|---|---|---|---|---|
| **M-pre** | **Design (now)** | Read and react to spec, habits, contract, architecture | — | ✅ drafted |
| M-pre | Claude Science answers | Remaining research questions settled | Michael relays [prompts/02-claude-science.md](../prompts/02-claude-science.md) | ⏳ |
| M-pre | Gold set | `research/gold/` holds 50–100 pieces of your prose | Michael | ⏳ |
| M-pre | Debate project located | Essay-mode function list final (SPEC §3.3) | Michael | ✅ 2026-11-26 (plan in Knowledge vault; no code existed) |
| **M0** | Harness (Swift CLI) | First, confirm FoundationModels runs on this M1 Pro. Then run it + the validator over the gold set; you mark OK/composing/wrong; thresholds get set | CLT only | — |
| **M1** | Editor shell | A calm, themeable Markdown writing app with binder, focus mode, typewriter scroll, workspaces. No AI yet. | CLT only | — |
| **M2** | Rule checks | Review mode with margin marks for the R habits (H3–H8, H10) | M1 | — |
| **M3** | Local model | LLM flags with validated options; rejection log; habit profile | M0, M2; MLX Swift (Qwen3.5-4B) main, FoundationModels fallback | — |
| **M4** | PD library | "See it done well" passages on cards | corpus build (offline job) | — |
| **M5** | Grammar-pattern checks | H1, H2, H11, H12 via NaturalLanguage POS heuristics + model confirmation | NaturalLanguage | — |
| **M6** | Overnight + notes | Nightly snapshot, cited character sheets and story notes, morning change list | NL names + conservative attribution, engine `entail` | — |
| **M7** | Storyboard | Sprite tiles per scene, character sprites, author avatar | sprite kit audit (CC0/OGA-BY) | — |
| **M8** | Essay mode | Claim inventory (type/stance), Lead Analyst fallacy verdicts (Call 6 + second-pass judge + PD definition table), local contradiction finder, Toulmin argument map (Argdown), metrics logging | Call 6 tested on PD oratory | — |
| **P2** | Phase 2: monthly recap | Opt-in month-end recap built on the metrics log, with game elements; never in the writing view | metrics log from M3+ | — |
| M9 | ~~MLX Swift back end~~ → moved into M3 | MLX works without Xcode (research/06) | — | ✅ unblocked |
| P-fp | **Proposed (prep 2026-12-01, docs/FICTION-POETRY-PREP.md):** rhyme dictionary + meter/beat visualizer (CMUdict, no model) | Michael: OK on CMUdict download and its licence check | — | prep only |
| P-fp | **Proposed:** fiction beta reader (cited reactions, no rewrites, per scene) | probe P3/P4 first; Michael: decisions 3–4 | — | prep only |

## Non-code prep we can do now, in order
1. ✅ Spec, habit catalog, suggestion contract, architecture, roadmap (this pass)
2. Michael: relay the Claude Science prompt; write or collect the gold set; ~~locate the debate project~~ (found)
3. ✅ Claude: **sprite asset license audit** → research/09 §1–2 (11,628 of 13,915 LPC parts usable; Kenney packs listed). List the exact Kenney CC0 packs and ULPC CC0/OGA-BY parts per slot, and the attributes (closed vocabulary) they can express.
4. ✅ (first pass) Claude: **PD corpus title list** → research/data/se-pd-filter.tsv: 696 PASS, 503 CHECK (mostly missing pub year), 349 FAIL. Draft list of ~1,300 titles (fiction + essays/oratory), each passing the published ≤1930 + author died ≤1955 filter, with sources.
5. ✅ (v0.1) Claude: **closed vocabularies** → docs/VOCABULARY.md for character, scene, and argument attributes (shared by notes, sprites, and validator C3)
6. ✅ (v0.1) Claude: **prompt designs** → docs/PROMPTS.md (v0.2: all examples mined; 31 verified PD sentences) for the `edit` and `attributes` calls, with few-shot examples drawn from PD texts (not from your writing)
7. ✅ **Visual mockup** of the workspace + four theme presets (live link in README); waiting on Michael's reactions

## Change log
| Version | Date | Change |
|---|---|---|
| 0.3 | 2026-12-01 | Proposed rows for fiction beta reader, rhyme dictionary, meter/beat visualizers (prep only, docs/FICTION-POETRY-PREP.md) |
| 0.2 | 2026-11-26 | Swift-native: Python helper removed; FoundationModels is the v0 engine; MLX Swift = M9 |
| 0.1 | 2026-11-26 | First roadmap |
