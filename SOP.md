# Standard Operating Procedure — flutter-design

How to take a Flutter mobile feature from blank page to ship-ready vertical slice using this plugin. Human-facing companion to the agent-only `SKILL.md` files.

This SOP is *what to do*; the SKILL.md files are *what the agent does*. They mirror each other intentionally — if you ever spot a divergence, fix the SKILL first (it's load-bearing) and update this SOP to match.

---

## When to run this flow

Use the full flow when:
- Starting a new Flutter feature from a clear product intent and no existing scaffolding.
- Adding a feature that lives in its own area of the IA (a separate tab, a major modal, an onboarding stack).
- Significantly redesigning an existing feature where the philosophy / IA / tokens are all in question.

Use a single phase skill when:
- Only one piece is in question (`/flutter-design-tokens` to swap a philosophy; `/flutter-design-review` to QA before ship).
- Iterating on a brief without re-running the build.

Use a different tool when:
- The feature is mostly backend / data-pipeline work — pick the right backend skill, not this one.
- The change is bug-fix sized — read the brief for context but skip the orchestrator.

---

## Phase 1 — Alignment (Grill Me)

**Goal:** end with a shared mental model so the brief writes itself.

**Time:** 10–30 minutes.

**Output:** none on disk; alignment lives in conversation context for Phase 2.

### What to expect

The orchestrator launches `grill-me` with your stated goal. It walks one decision at a time, top-down. Every question carries a recommended answer with reasoning so you can answer fast (just confirm) or push back (override). Decisions made early constrain later questions, so the tree narrows quickly.

Common decisions resolved here:
- Audience and JTBD.
- Emotional tone.
- Reference apps + anti-references.
- Form factors targeted.
- Accessibility level.
- Data source choice.
- Brand seed color.
- Out-of-scope guardrails.

### Skip when

You already have a written brief from a previous session, OR you're confident in every dimension and want to type the brief directly. The orchestrator will ask before invoking `grill-me`.

### Heuristic for stopping

You should be able to predict, with confidence, what the brief will say in every section. If you can't, keep grilling.

---

## Phase 2 — Design Brief

**Goal:** turn the alignment into a single source of truth.

**Time:** 15–45 minutes.

**Output:** `.design/<slug>/mobile/DESIGN_BRIEF.md`.

### What to expect

The orchestrator invokes `flutter-design-brief`. It re-asks for any decisions that were not pinned in Phase 1, fills the brief template, and reads the headline decisions back to you for sign-off.

The brief enforces:
- **Philosophy** must come from `references/philosophy-library.md`. No improvising.
- **Accessibility level** is `AA` (default) or `AAA` (opt-in). The orchestrator surfaces incompatibilities (e.g., AAA + Japanese Minimalism) and asks for resolution.
- **Form factors** is a non-empty subset of `[compact, medium, expanded, large]`.
- **Locales** always includes `en` unless explicitly removed.
- **Data source** is one of `fixtures`, `http_stub`, `drift`, `none`.
- **State management** defaults to Riverpod; can be overridden to `bloc`, `provider`, `change_notifier`.

### Skip when

A brief already exists at `.design/<slug>/mobile/DESIGN_BRIEF.md` and is current. The orchestrator detects this and offers to skip.

### Heuristic for stopping

The brief reads coherently end-to-end. There are no `TBD`s. You can name the philosophy, seed color, accessibility level, form factors, locales, data source, and state management without flipping back.

---

## Phase 3 — Information Architecture

**Goal:** define the structural skeleton that every other phase depends on.

**Time:** 30–90 minutes (longer for first-time users; faster once the mobile IA shape is familiar).

**Output:** `.design/<slug>/mobile/INFORMATION_ARCHITECTURE.md`.

### What to expect

The orchestrator invokes `flutter-information-architecture`. The mobile IA template is **not** the web sitemap — see `references/material-3-rules.md` for the contrast. Sections you'll fill in:
- Shell architecture (bottom-nav / drawer / nav-rail / none) per form factor.
- Navigation graph (every route, every modal, every redirect — `go_router`-shaped).
- Screen inventory ranked by frequency.
- Critical user flows with system-back semantics.
- Modal vs route decisions.
- Deep link map.
- Form-factor adaptation per declared factor.
- Gesture map.
- Onboarding stack (separate from main shell).
- Focus modes (full-bleed screens).
- Naming conventions (UI glossary).
- Empty / loading / error catalog per data-driven screen.

### Skip when

A current IA exists, OR you're building a single component (no navigation involved). The orchestrator detects.

### Heuristic for stopping

You can answer "what happens when the user taps system back from screen X?" for every screen X.
You can list every modal and every dialog without thinking.
You know which screens reorganize at the medium breakpoint vs which inherit compact.

### Common pitfalls

- **Bottom-nav with 6+ destinations.** Use a drawer or rail. The orchestrator rejects ≥ 6.
- **Modals presented as routes.** Modal sheets are a *route* in `go_router`'s mental model — but they have different `pageBuilder`s. The IA must declare the presentation explicitly.
- **Skipping the empty/loading/error catalog because "it's obvious".** It isn't, and Phase 5 needs it as input.
- **No deep-link fallback.** Deep links to deleted entities, deep links when signed out — both need explicit fallbacks.

---

## Phase 4 — Design Tokens

**Goal:** generate the five-file Material 3 token system from the brief.

**Time:** 5–10 minutes (mostly waiting on `dart format` and `dart analyze`).

**Output:** `lib/design/{design_tokens, color_schemes, typography, theme, context_extensions}.dart`.

### What to expect

The orchestrator invokes `flutter-design-tokens`, which calls the `generate_theme_data` MCP tool. The MCP reads the brief, looks up the philosophy in the library, derives `ColorScheme.fromSeed` for both brightnesses, runs `audit_theme_contrast` on the result, and writes the five files (or surfaces a contrast failure).

After generation:
- `dart format` runs on the new files.
- `dart analyze` confirms no errors.
- `audit_theme_contrast` is run a second time against the on-disk theme to confirm.

### What you do

Probably nothing. This phase is mostly mechanical. Watch the contrast audit summary — if AAA gaps appear and you've targeted AA, decide whether to bump `contrastLevel`, reseed, or accept the gap.

### When to re-run

Brief changes that affect tokens: philosophy change, seed-color change, accessibility-level change, form-factor change. Just run `/flutter-design-tokens` directly.

### Heuristic for stopping

The five files exist. `dart analyze` is clean. `audit_theme_contrast` says `pass` (or `warn` with AAA gaps you've explicitly accepted).

---

## Phase 5 — Brief to Tasks

**Goal:** order the work so the build phase doesn't drift.

**Time:** 10–20 minutes.

**Output:** `.design/<slug>/mobile/TASKS.md`.

### What to expect

The orchestrator invokes `flutter-brief-to-tasks`. It produces an ordered, vertical-slice task list. The order is opinionated: foundation → data → highest-frequency screen first → risk-first → states → responsive → accessibility → integration test. Every task has a tier tag (`[TDD]`, `[CO-GEN]`, `[CO-GEN-NO-TEST]`, `[INT-TEST]`) so the build subagent knows the testing intensity.

### What you do

Read the task list. Push back on ordering if your project has external constraints the orchestrator doesn't know about. Adjust task scope if any single task feels too large for one session.

### Heuristic for stopping

Total tasks: typically 20–50. If it's 100+, break the IA into named milestones and re-task per milestone.
The first non-foundation task is the highest-frequency screen — confirm.
Every data-driven screen has an explicit task per state (loading, error, empty).

---

## Phase 6 — Build (subagent)

**Goal:** ship the runnable vertical slice.

**Time:** 1–3 hours of compute (the subagent is fast, but the slice is real code).

**Output:** working `lib/`, `test/`, `integration_test/`, `assets/fixtures/` (when applicable), `pubspec.yaml`. `TASKS.md` updated with `[x]` checkmarks.

### What to expect

The orchestrator dispatches the build subagent with the contract from `flutter-design-flow/SKILL.md`. The subagent:
1. Verifies inputs.
2. Updates `pubspec.yaml`.
3. Sets up l10n, routing, architecture.
4. Wires the data layer per the brief.
5. Generates the adaptive shell.
6. Walks `TASKS.md` in order, applying the tier-appropriate test discipline per task.
7. Runs the final pass (`dart format`, `dart analyze`, `flutter test`, `flutter test integration_test/`, `flutter build apk/ios --debug`).
8. Self-audits via `audit_touch_targets`, motion-token grep, raw-color grep, hardcoded-string grep, and state-coverage check.
9. Reports back in ≤300 words.

### What you do

Wait. You'll see periodic progress messages from the orchestrator if the subagent surfaces something. When the report comes in, read the must-fix list. If empty, move on. If not, decide whether to fix manually or re-dispatch the build subagent with the must-fix items as a tightened scope.

### Heuristic for stopping

`dart analyze` clean. `flutter test` and `flutter test integration_test/` both green. `flutter build apk --debug` succeeds. `audit_touch_targets` passes. The four greps return no hits.

### Common pitfalls

- **State-management mismatch.** If the project has Bloc and the brief says Riverpod (or vice versa), the subagent stops and asks. Resolve before re-dispatching.
- **Codegen failures.** Riverpod's `riverpod_generator` and `build_runner` need a clean `pub get` first. The subagent runs `--delete-conflicting-outputs` on second attempt.
- **Loading state without async behavior.** If a screen reads from fixtures (synchronous), the loading state never renders unless artificially delayed. Decide: artificial delay for design review purposes, or skip the loading state for fixture-based screens (and document the waiver).

---

## Phase 7 — Review (subagent, on request)

**Goal:** prioritized must-fix / should-fix / could-improve list, traceable to evidence.

**Time:** 30–90 minutes of compute (screenshot capture is the long part).

**Output:** `.design/<slug>/mobile/DESIGN_REVIEW.md` + `.design/<slug>/mobile/screenshots/*.png`.

### What to expect

Run `/flutter-design-review` (separate from Phase 6 — does not auto-run after build). The orchestrator dispatches the review subagent. The subagent:
1. Verifies inputs (brief, IA, tokens, built code, integration test).
2. Runs static audits first (cheap, deterministic).
3. Captures component screenshots from `widget_preview`.
4. Captures screen screenshots from the integration_test pass — every screen × every form factor × light/dark × 100/130/200% text scale + reduced-motion + high-contrast variants.
5. Inspects the widget tree for semantic labels.
6. Analyzes each screenshot against the brief.
7. Composes `DESIGN_REVIEW.md` with sections: Summary, Static audits, Screenshots Captured, Must Fix, Should Fix, Could Improve, What Works Well, Brief & IA cross-references, Waivers, Performance, Next steps.

### What you do

Read the review. The "What Works Well" section is real and important — it's where you learn what to preserve. The "Must Fix" section blocks ship. The "Should Fix" and "Could Improve" lists are negotiable; you decide what makes the cut for this slice vs the next.

### Re-dispatching after must-fix

When you've addressed must-fix items, re-run `/flutter-design-review`. It re-captures screenshots and re-runs audits. If the must-fix list is now empty, you're done.

### Heuristic for stopping

`Must Fix: 0` in the review. Or, every must-fix item has been explicitly waived in the brief with written justification.

---

## Resuming mid-flow

The orchestrator scans `.design/` for prior artifacts on every invocation. If a feature folder exists with some artifacts:
- Lists what was completed.
- Asks which feature to resume (when multiple).
- Resumes from the next incomplete phase.

Brief / IA changes mid-flow invalidate downstream artifacts:
- Brief change → re-run tokens, brief-to-tasks, and build.
- IA change → re-run brief-to-tasks and build.
- Token change → re-run build (selectively, per the changed component theme).

---

## Single-skill invocation

Each phase skill works standalone. Useful patterns:

| Goal                                       | Run                                                                    |
| ------------------------------------------ | ---------------------------------------------------------------------- |
| Set up tokens for an existing project      | `/flutter-design-tokens` after writing a minimal brief.                |
| QA an existing build                       | `/flutter-design-review` (provided brief and IA exist).                |
| Re-think the IA without redoing the brief  | `/flutter-information-architecture` — preserves the brief, re-tasks.   |
| Add a single new screen to an existing slice | Update IA manually, re-run `/flutter-brief-to-tasks` for delta tasks, run `/flutter-frontend` for the new tasks only. |

---

## Verifying the install

```bash
# Lint every SKILL.md against the agent-skills spec.
dart run dart_skills_lint --skills-directory plugins/flutter-design/skills

# (When MCP server is implemented) sanity-check the server starts.
dart run plugins/flutter-design/mcp/flutter-design-mcp/bin/server.dart --probe
```

---

## Maintenance

- **Adding a philosophy** → edit `references/philosophy-library.md`. The library is closed; the LLM does not improvise. Add full token deltas (every dimension), the mobile rating, and at least one reference app for the philosophy.
- **Updating M3 rules** → edit `references/material-3-rules.md`. Mention which Flutter version (Flutter 4.x?) introduced any new APIs being referenced.
- **Adding a new MCP tool** → add a spec under `mcp/flutter-design-mcp/tools/<tool>.md`, implement under `lib/tools/<tool>.dart`, register in `bin/server.dart`. Keep the spec and impl synchronized.
- **Adding a new template** → put it in `templates/`. The skill that consumes it should reference it by relative path.

---

## When this SOP is wrong

Trust the SKILL.md files over this document. The agent runs from those; if behavior diverges from this SOP, the SOP is stale. File an update, fix the divergence, move on.
