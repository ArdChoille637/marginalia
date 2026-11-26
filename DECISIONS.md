# Design decisions

Newest first. Each entry gives the date, the decision, and the reason.

## 2026-11-26: Brainstorm round 2 (Michael's answers)

- **Modes:** fiction AND nonfiction/essay.
  - Fiction → sprite **storyboard** of scenes.
  - Essay → **argument map**. It brings over the core functions of the debate-analysis project, without the live-streaming and video-debate features.
  - ⚠️ No source for the debate project was found on disk (`/Volumes/ExtSSD/Claude/Projects/Debate moderation dashboard` is empty) or in past Code sessions. Michael needs to confirm which core functions to bring over. Default assumption: claim/evidence/warrant breakdown, fallacy and weak-link flagging, rebuttal/counter-claim tracking, and argument-structure visualization.
- **Avatars:** both. One sprite per character, plus an author avatar that moves through the storyboard as writing progresses.
- **Research:** run the deep sweep in this session, then write a focused follow-up prompt for Claude Science.
- **New feature: overnight processing.** A scheduled local batch job reads the day's writing and builds or updates **story notes** and **character sheets** (essay mode: claim inventory / argument notes).
  - Tension with the no-composition rule: these are *derived analysis*, not prose. Constraint: every entry must be **extractive and cited**. Each line traces back to the author's own text (character trait → quoted line + location). There are no invented backstory, suggestions, or "what could happen next."

## 2026-11-26: Brainstorm round 1

- **Hard rule:** the model writes nothing except self-contained spot corrections for a flagged span. This is enforced in code, not just in the prompt:
  1. Structured output only (constrained decoding to a schema: span, category, 2–3 replacement options, example reference).
  2. A validator rejects options that spill past the span, add new content or proper nouns, or exceed a length ratio.
  3. Public-domain examples are **retrieved from a bundled, verified PD corpus** (never from model memory), shown with the real source.
- **Not a coach:** no praise, streaks, goals, scores, or lectures. Margin marks only; one-key dismiss; categories can be muted.
- **Two-layer feedback:** deterministic linters on every keystroke (instant) + an MLX model at sentence end or on pause (tone/judgment). Loudness setting: live / on pause / on demand.
- **Habit profile:** a local record of the author's recurring patterns, used only to rank what gets flagged. It's never shown as stats.
- **Sprites:** a fixed pixel-art parts kit (paper-doll compositing) driven by extracted scene facts. No image generation.
- **GUI:** SwiftUI + TextKit 2, soft default palette, fully themeable (fonts, spacing, margins, panel layout), panels collapsible or hidden.
