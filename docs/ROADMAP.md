# Roadmap — v0.1 (draft, 2026-11-26)

**None of these milestones need Xcode.** Xcode only adds one optional upgrade (M9). Each milestone ends with something you can try.

| # | Milestone | What you can do at the end | Needs | Status |
|---|---|---|---|---|
| **M-pre** | **Design (now)** | Read and react to spec, habits, contract, architecture | — | ✅ drafted |
| M-pre | Claude Science answers | Remaining research questions settled | Michael relays [prompts/02-claude-science.md](../prompts/02-claude-science.md) | ⏳ |
| M-pre | Gold set | `research/gold/` holds 50–100 pieces of your prose | Michael | ⏳ |
| M-pre | Debate project located | Essay-mode function list final | Michael | ⏳ |
| **M0** | Harness (throwaway) | Run model + validator over the gold set; you mark OK/composing/wrong; thresholds get set | fixing `~/ds` venv, installing mlx-lm | — |
| **M1** | Editor shell | A calm, themeable Markdown writing app with binder, focus mode, typewriter scroll, workspaces. No AI yet. | CLT only | — |
| **M2** | Rule checks | Review mode with margin marks for the R habits (H3–H8, H10) | M1 | — |
| **M3** | Local model | LLM flags with validated options; rejection log; habit profile | M0, M2, helper | — |
| **M4** | PD library | "See it done well" passages on cards | corpus build (offline job) | — |
| **M5** | Parse checks | H1, H2, H11, H12 via the helper's parser | helper | — |
| **M6** | Overnight + notes | Nightly snapshot, cited character sheets and story notes, morning change list | BookNLP, MiniCheck | — |
| **M7** | Storyboard | Sprite tiles per scene, character sprites, author avatar | sprite kit audit (CC0/OGA-BY) | — |
| **M8** | Essay mode | Claim inventory, coverage checks, argument map (Argdown) | debate function list | — |
| M9 | (optional) In-process MLX | Helper removed for the model; single app | **Xcode** | — |

## Non-code prep we can do now, in order
1. ✅ Spec, habit catalog, suggestion contract, architecture, roadmap (this pass)
2. Michael: relay the Claude Science prompt; write or collect the gold set; locate the debate project
3. Claude: **sprite asset license audit.** List the exact Kenney CC0 packs and ULPC CC0/OGA-BY parts per slot, and the attributes (closed vocabulary) they can express.
4. Claude: **PD corpus title list.** Draft list of ~1,300 titles (fiction + essays/oratory), each passing the published ≤1930 + author died ≤1955 filter, with sources.
5. Claude: **closed vocabularies** for character, scene, and argument attributes (shared by notes, sprites, and validator C3)
6. Claude: **prompt designs** for the `edit` and `attributes` calls, with few-shot examples drawn from PD texts (not from your writing)
7. Both: a **visual mockup** of the workspace and three theme presets to react to
