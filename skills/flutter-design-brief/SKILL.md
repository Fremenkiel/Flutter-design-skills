---
name: flutter-design-brief
description: Create a Flutter mobile design brief through interactive interview, codebase exploration, and explicit choices on philosophy, accessibility level, target locales, target form factors, data source, and state management. Saved as DESIGN_BRIEF.md in .design/<feature-slug>/mobile/. Use when user wants to plan a Flutter feature, write a mobile design brief, define direction for a new app, or mentions "flutter brief", "mobile brief", or "design a Flutter feature".
---

Create a Flutter-mobile design brief through structured conversation. Run after grill-me (or after the user explicitly skips it). Output is the source of truth that every later phase reads.

## Example prompts

- "Write a brief for the journaling app onboarding"
- "I need a design brief for a Flutter pricing-watch app"
- "Brief: a mobile dashboard for site managers tracking active jobs"
- "Plan a Flutter feature: in-app messaging for our existing app"

## Process

1. **Detect or ask for the feature slug.** Short, lowercase, hyphenated, stable across phases. If `.design/` already has subfolders, list them and ask whether to add to one or create new.

2. **Explore the existing codebase** to understand the starting state. Scan for:
   - `pubspec.yaml` — Flutter version, existing UI deps (`go_router`, `flutter_riverpod`, `material_symbols_icons`, `google_fonts`, `intl`, `drift`, `http`, etc.).
   - `lib/design/` — existing token files. If present, the brief inherits the philosophy unless the user explicitly changes it.
   - `lib/app/router.dart` (or equivalent) — existing route structure.
   - `lib/main.dart` — existing `MaterialApp` config and l10n setup.
   - `assets/fixtures/` — existing data fixtures.
   - `integration_test/` — existing integration tests.
   - Any prior `.design/<slug>/mobile/` artifacts that might conflict.

   If existing components exist, treat them as the starting vocabulary. The brief should extend, not replace.

3. **Interview the user** until every section of the template can be filled with intent, not placeholder. Cover at minimum:

   - **Primary user.** Role, context of use (one-handed in line at a coffee shop? two-handed at a desk?), JTBD, motivation.
   - **Success criteria.** What does this interface do that proves it worked? Not metrics like "DAU up 5%" — observable behavior.
   - **Emotional tone.** Single adjective + supporting one (calm-and-precise, urgent-and-helpful, playful-and-quick, authoritative-and-warm).
   - **Philosophy.** Pick one from `references/philosophy-library.md` by exact name. If user is uncertain, recommend based on tone.
   - **Reference apps.** 2–4 existing apps this should feel like. 1–2 anti-references — apps it should NOT feel like.
   - **Target form factors.** Default `[compact, medium]`. Add `expanded` for tablet-first. `large` only for desktop apps with Flutter desktop.
   - **Target locales.** Default `[en]`. The skill always sets up l10n — multiple locales just means multiple `.arb` files generated.
   - **Accessibility level.** `AA` (default) or `AAA`. Surface incompatibilities with the chosen philosophy (see `references/accessibility-levels.md`).
   - **Data source.** `fixtures` (static JSON in assets) | `http_stub` (real `http` calls intercepted by `mock_client`) | `drift` (local SQL) | `none` (purely view-only feature).
   - **State management.** Default Riverpod. User can override to `bloc`, `provider`, or `change_notifier`. Phase 5 templates switch accordingly.
   - **Brand seed color.** Hex string. Optional `seed_secondary`, `seed_tertiary`. The skill validates AA contrast at Phase 4; if the seed produces a failing palette, Phase 4 surfaces the failure and asks for a different seed.
   - **Constraints.** Performance budgets (target FPS, target launch time), platform-specific requirements (iOS-only haptics? Android-only widgets?), brand-asset constraints, content sources.
   - **Out of scope.** Be specific. The brief is the contract for what *isn't* being built.

   For every question, recommend an answer based on the codebase exploration and the user's earlier responses. Walk down decision branches one by one — never batch unrelated questions.

4. **Produce the brief.** Use `templates/DESIGN_BRIEF.md.template`. Substitute the answered fields. Save to `.design/<feature-slug>/mobile/DESIGN_BRIEF.md`. Create the folder structure if it does not exist.

5. **Cross-check** the philosophy and the accessibility level against `references/accessibility-levels.md`. If incompatible (e.g., Japanese Minimalism + AAA), surface the conflict and ask the user to either change philosophy, lower accessibility, or apply a `philosophy_override` on the contrast level.

6. **Confirm with the user** by reading back the brief's six headline decisions: philosophy, seed, form factors, locales, accessibility, data source, state management. Get explicit "yes" before signing off.

## Inputs

- Conversation context (the user's stated goal).
- `pubspec.yaml`.
- `lib/design/` (if it exists).
- `references/philosophy-library.md` (skill internal — for philosophy options).
- `references/accessibility-levels.md` (skill internal — for compatibility checks).

## Outputs

- `.design/<feature-slug>/mobile/DESIGN_BRIEF.md` — the brief.
- Returns to the orchestrator: feature slug, philosophy applied, philosophy overrides (if any), accessibility level, declared form factors, declared locales, data source choice, state management choice.

## Acceptance criteria

- The brief file exists at the expected path.
- Every section in the template is filled with substantive content (no `TBD`, no placeholders).
- Philosophy is named exactly as it appears in `references/philosophy-library.md`. Improvised names are rejected.
- Accessibility level is `AA` or `AAA`.
- Form factors are a non-empty subset of `[compact, medium, expanded, large]`.
- Locales is a non-empty list with `en` always present (the default; can be removed only if explicitly justified).
- Data source is one of `fixtures`, `http_stub`, `drift`, `none`.
- State management is one of `riverpod`, `bloc`, `provider`, `change_notifier`.
- Brand seed is a valid hex color.

## Failure modes

- **Philosophy unknown** → reject; list the known philosophies.
- **Accessibility level incompatible with philosophy** → reject until the user picks a resolution.
- **Brand seed invalid** → reject and ask for a hex color.
- **Existing brief at the path** → ask whether to overwrite, append a date suffix, or pick a different feature slug.
- **No `pubspec.yaml`** → ask whether to scaffold a Flutter project first (and offer to delegate to `flutter create`); do not proceed otherwise.
