---
name: flutter-brief-to-tasks
description: Break a Flutter design brief and IA into ordered, vertical-slice build tasks. Each task ships structure + styling + interaction in one increment. Tasks are ordered by dependency, visual priority, and risk. Saved as TASKS.md in .design/<feature-slug>/mobile/. Use when user wants to plan the Flutter build, create tasks from brief, decide build order, or mentions "flutter tasks", "task breakdown", or "what to build first".
---

Turn a design brief and IA into an ordered, buildable task list. Each task is a vertical slice: a piece of UI plus its interaction plus its tests, built and verified as a unit. This is what Phase 5's build subagent works through.

## Example prompts

- "Break the brief into tasks"
- "What should I build first?"
- "Create a task list from the brief and IA"
- "Plan the build order for the journaling app"

## Process

1. **Read the brief and IA.** Required: `.design/<feature-slug>/mobile/DESIGN_BRIEF.md` and `.design/<feature-slug>/mobile/INFORMATION_ARCHITECTURE.md`. Also check whether `lib/design/` already exists (Phase 4 done) so tokens-related tasks can be skipped or marked done.

2. **Explore the existing codebase** to understand what's already built. Scan for:
   - `lib/widgets/`, `lib/components/`, `lib/features/*/widgets/` — list every component by name.
   - `lib/features/*/screens/` — existing screens.
   - `lib/data/repositories/` — existing repositories.
   - `lib/providers/` or `lib/state/` — existing providers (Riverpod, Bloc, etc.).
   - `assets/fixtures/` — existing fixture data.
   - `pubspec.yaml` — existing UI / animation / icon deps.
   - `integration_test/` — existing tests.
   - Classify each relevant existing component as: **reuse as-is** | **needs modification** | **does not exist**. Only the latter two yield tasks.

3. **Apply the vertical-slice rule.** Each task must include structure (widget tree), styling (token usage), interaction (state changes, transitions), and a meaningful test. Reject pseudo-tasks like "set up the layout" or "build the HTML" — those aren't slices.

4. **Order tasks** by:
   - **Foundation first** — anything every screen depends on:
     - `pubspec.yaml` updates (deps for state mgmt, routing, l10n, data source).
     - `flutter-setup-localization` invocation (l10n is on by default).
     - `flutter-setup-declarative-routing` invocation (`go_router` from the IA's navigation graph).
     - `flutter-apply-architecture-best-practices` invocation (UI/Logic/Data folder structure).
     - Adaptive shell scaffold (bottom-nav vs nav-rail) per IA's shell architecture.
   - **Core data plumbing next** — repositories + providers + fixtures, per the brief's data source choice. Tested with strict TDD.
   - **Highest-frequency screen first** — per IA's frequency rank. The "where the user spends 80% of their time" screen is built first so the philosophy can be validated before everything else gets stamped with it.
   - **Risk-first within each tier** — the screen with the most novel interaction (custom gesture, complex animation, dynamic chart) goes before generic list screens. Catches problems early.
   - **States after structure** — every data-driven screen ships its empty / loading / error states as the immediate follow-up to its data-loaded state. Both built in the same task.
   - **Responsive adaptation per declared form factor** — only for declared factors. A `[compact]`-only brief skips medium/expanded tasks.
   - **Accessibility pass last** — semantic labels, focus order, text-scale verification.
   - **Integration test** — last task before review. One test that walks the entire IA.

5. **Tier per task** — explicitly tag each task with TDD intensity:
   - **`[TDD]`** — repositories, providers, parsers, validators, formatters, mappers. Strict red-green-refactor.
   - **`[CO-GEN]`** — stateful interactive widgets (forms, sliders, sheets), screens with state-driven UI changes. Co-generate code + meaningful test.
   - **`[CO-GEN-NO-TEST]`** — pure layout/decoration widgets. Tested only via integration_test.
   - **`[INT-TEST]`** — the whole-IA walking integration test.

6. **Reference reuse** — for each task, list:
   - **Reuses** existing components / providers / tokens.
   - **Modifies** which existing files.
   - **Creates** which new files (path-level).

7. **Save the task list** as `.design/<feature-slug>/mobile/TASKS.md` using `templates/TASKS.md.template`.

8. **Read back the task counts to the user** by tier and section. Confirm before exiting.

## Inputs

- `.design/<feature-slug>/mobile/DESIGN_BRIEF.md`.
- `.design/<feature-slug>/mobile/INFORMATION_ARCHITECTURE.md`.
- `lib/`, `assets/`, `pubspec.yaml`, `integration_test/`.

## Outputs

- `.design/<feature-slug>/mobile/TASKS.md`.
- Returns: total task count, count by section (Foundation / Data / Core UI / States / Responsive / Accessibility / Integration), count by tier.

## Acceptance criteria

- Tasks file exists at the expected path.
- Every task has: name, description, tier tag, reuse/modify/create section.
- Tasks are ordered by the rules above (foundation → data → highest-frequency → risk-first → states → responsive → a11y → integration).
- No task is "set up X" without a verifiable outcome.
- The integration test task references every screen in the IA's screen inventory.
- Foundation tasks always include l10n setup, routing setup, and architecture setup (in that order).
- The first non-foundation, non-data task is the highest-frequency screen per the IA.
- The total task count is reasonable for one Phase 5 session — typically 20–50. Larger task lists should be split into named milestones the orchestrator can checkpoint between.

## Failure modes

- **Brief or IA missing** → reject; point to the appropriate skill.
- **State management in brief differs from existing project** (e.g., brief says Riverpod, project has Bloc) → surface conflict; ask user to resolve.
- **Existing TASKS.md** → ask: overwrite / append / new slug.
- **IA inconsistent with code** (e.g., IA references `lib/features/journal/` but it doesn't exist) → log as a "create new" task; do not block.
