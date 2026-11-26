# Marginalia (working title)

Native macOS writing app (SwiftUI + MLX, fully local). It's a beta reader and line editor that **never writes for you**.

**Phase:** Brainstorm ✅ → Deep research sweep ✅ → **Claude Science follow-up (prompt ready, waiting on Michael to relay it)** → Build

## Front door

| What | Where |
|---|---|
| Design decisions so far | [DECISIONS.md](DECISIONS.md) |
| Deep-research sweep brief (living doc) | [prompts/01-sweep-brief.md](prompts/01-sweep-brief.md) |
| Sweep report: 8 sections, 12 forced decisions, 40 open questions | [research/01-sweep-report.md](research/01-sweep-report.md) |
| Claude Science prompt v1 (paste into Claude Science) | [prompts/02-claude-science.md](prompts/02-claude-science.md) |
| Claude Science answer | `research/02-claude-science-report.md` (save it here) |
| Raw research notes | `research_notes/` |

## Machine

M1 Pro · 16 GB unified memory · macOS 27.3 · Swift 6.4.2 (Command Line Tools only; **full Xcode is not installed**, and MLX-Swift likely needs it for Metal shaders).
