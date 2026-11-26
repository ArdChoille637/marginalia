# Marginalia (working title)

Native macOS writing app (SwiftUI + MLX, fully local). It's a beta reader and line editor that **never writes for you**.

**Phase:** 1 of 3 — Brainstorm ✅ → **Deep research sweep (in progress)** → Claude Science follow-up prompt → Build

## Front door

| What | Where |
|---|---|
| Design decisions so far | [DECISIONS.md](DECISIONS.md) |
| Deep-research sweep brief (living doc) | [prompts/01-sweep-brief.md](prompts/01-sweep-brief.md) |
| Sweep report (output) | `research/` (lands here) |
| Claude Science prompt (living doc) | `prompts/02-claude-science.md` (after the sweep) |

## Machine

M1 Pro · 16 GB unified memory · macOS 27.3 · Swift 6.4.2 (Command Line Tools only; **full Xcode is not installed**, and MLX-Swift likely needs it for Metal shaders).
