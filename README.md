# Marginalia (working title)

Native macOS writing app (SwiftUI + MLX, fully local). It's a beta reader and line editor that **never writes for you**.

**Phase:** Brainstorm ✅ → Research sweep ✅ → **Design docs v0.1 ✅ · Claude Science follow-up waiting to be relayed** → **Build: slices 1–4 done (writing shell, essay Review, claim inventory, "You also wrote about this")**

## Front door

| What | Where |
|---|---|
| **The app** (build plan, slice status, how to build) | [docs/BUILD-PLAN.md](docs/BUILD-PLAN.md) · code in [app/](app) · `/Volumes/ExtSSD/Claude/marginalia-build/Marginalia.app` |
| **Product spec** (what it does, the hard rule, modes) | [docs/SPEC.md](docs/SPEC.md) |
| Habit catalog (what gets flagged, evidence grade) | [docs/HABITS.md](docs/HABITS.md) |
| Suggestion contract + validator (how the rule is enforced) | [docs/SUGGESTION-CONTRACT.md](docs/SUGGESTION-CONTRACT.md) |
| **Workspace mockup v0.1** (live, interactive) | https://claude.ai/artifact/8Yj1UEnQZ5iTYurDMs6q6h · source in `design/mockup-v0.1/` |
| Architecture + UI workspace | [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) |
| Roadmap (no Xcode needed) | [docs/ROADMAP.md](docs/ROADMAP.md) |
| Design decisions log | [DECISIONS.md](DECISIONS.md) |
| Your gold-set prose (private, git-ignored) | `research/gold/` |
| Deep-research sweep brief (living doc) | [prompts/01-sweep-brief.md](prompts/01-sweep-brief.md) |
| Sweep report: 8 sections, 12 forced decisions, 40 open questions | [research/01-sweep-report.md](research/01-sweep-report.md) |
| Claude Science prompt v2 (paste into Claude Science) | [prompts/02-claude-science.md](prompts/02-claude-science.md) |
| Claude Science answer | `research/02-claude-science-report.md` (save it here) |
| FoundationModels probe (on this Mac) | [research/03-foundationmodels-probe.md](research/03-foundationmodels-probe.md) |
| Swift/MLX baseline sweep + cross-check | [research/04-swift-mlx-baseline-sweep.md](research/04-swift-mlx-baseline-sweep.md) · [04a cross-check](research/04a-sweep-crosscheck.md) |
| External deep-research sweep v1 + cross-check | [research/05-deep-research-sweep-v1-external.md](research/05-deep-research-sweep-v1-external.md) · [05a cross-check](research/05a-crosscheck.md) |
| MLX probes: GPU without Xcode / real Qwen3.5-4B generation | [research/06](research/06-mlx-no-xcode-probe.md) · [research/07](research/07-mlx-llm-probe.md) · [research/08 guided](research/08-mlx-guided-probe.md) |
| Sprite + corpus audit, closed vocabularies | [research/09](research/09-assets-and-corpus-audit.md) · [VOCABULARY](docs/VOCABULARY.md) · [data/](research/data/) |
| Engine prompt designs (4 calls, PD examples) | [PROMPTS](docs/PROMPTS.md) |
| Prompt test on Qwen3.5-4B, Gemma A/B, V9 same-sense check | [research/10](research/10-prompt-test.md) · [research/11](research/11-gemma-ab.md) · [research/12](research/12-v9-same-sense.md) · [research/13 essay analyzer](research/13-call6-analyze-test.md) · [research/14 pair test](research/14-call6-pair-test.md) · [research/15 cue screen](research/15-call6-cue-screen.md) · [research/16 dilemma judge](research/16-dilemma-judge.md) · [research/17 people-only dilemma](research/17-dilemma-about-people.md) · [live GUI demo](research/probes/live-demo/README.md) |
| Contradiction probe (failed, research/18) and same-topic probe (research/19, Qwen3 round) | [research/18](research/18-contradiction-probe.md) · [research/19](research/19-same-topic-probe.md) · harness [probes/contradiction](research/probes/contradiction/README.md) |
| **Next build session brief** (Opus ultracode, living doc v2 2026-12-02) | [prompts/04-next-session-brief.md](prompts/04-next-session-brief.md) |
| Gemini handoff (RETIRED 2026-12-02, Claude-only project) | [prompts/03-gemini-handoff.md](prompts/03-gemini-handoff.md) |
| Raw research notes | `research_notes/` |

## Machine

M1 Pro · 16 GB unified memory · macOS 27.3 · Swift 6.4.2 (Command Line Tools only). **All Swift, no Python.** v0 engine is Apple's on-device FoundationModels (already in the SDK). The MLX Swift upgrade needs a metallib, from a free Xcode `.xip` on developer.apple.com or a prebuilt shader file.
