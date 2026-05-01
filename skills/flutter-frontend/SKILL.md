---
name: flutter-frontend
description: Build the full Flutter vertical slice from the brief, IA, tokens, and tasks — every screen, every state (empty/loading/error), routing via go_router, state management via Riverpod (or brief override), l10n on by default, adaptive shells per declared form factors, tiered TDD per task. Invoked as a subagent by flutter-design-flow's Phase 5. Use when user runs the full flow's build phase, says "build the slice", "implement TASKS.md", "ship the vertical slice", or "build the Flutter feature".
---

Build the working Flutter vertical slice. Invoked by `flutter-design-flow` as a subagent under the contract in that orchestrator's SKILL.md. May also be invoked directly when a user wants to build from a complete brief + IA + tokens + tasks set.

## Example prompts

- "Build the slice from the tasks"
- "Implement TASKS.md for the journaling feature"
- "Ship the Flutter vertical slice"
- "Phase 5 build for this feature"

## Process

This skill is procedural and disciplined. Walk through each phase in order; do not skip; do not improvise.

1. **Verify inputs.** The four inputs from the orchestrator's contract must all exist:
   - `.design/<slug>/mobile/DESIGN_BRIEF.md`
   - `.design/<slug>/mobile/INFORMATION_ARCHITECTURE.md`
   - `lib/design/{design_tokens,color_schemes,typography,theme,context_extensions}.dart`
   - `.design/<slug>/mobile/TASKS.md`

   If any is missing, STOP and report back to the orchestrator. Do not proceed.

2. **Run `pub get`** and capture the baseline. `flutter pub get`. If any dep is incompatible, surface and stop. (Use `dart-resolve-package-conflicts` skill for assistance.)

3. **Update `pubspec.yaml`** for the brief's choices, in this order:
   - Add `flutter_localizations` + `intl` (always).
   - Add the chosen state management package + its codegen counterpart:
     - Riverpod: `flutter_riverpod`, `riverpod_annotation`, `riverpod_generator`, `build_runner`, `custom_lint`, `riverpod_lint`.
     - Bloc: `flutter_bloc`, `equatable`.
     - Provider: `provider`.
     - ChangeNotifier: nothing extra (it's in `flutter`).
   - Add `go_router` ≥ 14.0.
   - Add per data source: `http` + the brief's mock client choice; or `drift` + `sqlite3_flutter_libs` + `path_provider` + `path`; or nothing for `fixtures` / `none`.
   - Add `material_symbols_icons` (consistent icon set across philosophies).
   - Add `flutter_native_splash` for splash configuration.

   Run `flutter pub get`.

4. **Generate l10n scaffolding.** Invoke the `flutter-setup-localization` skill. It produces `l10n.yaml`, `lib/l10n/app_en.arb`, plus an `app_<locale>.arb` for every additional locale in the brief. Wire `localizationsDelegates` and `supportedLocales` into `MaterialApp.router`.

5. **Set up the router.** Invoke the `flutter-setup-declarative-routing` skill with the IA's navigation graph as input. Produces `lib/app/router.dart` with:
   - `GoRouter` instance.
   - Top-level `StatefulShellRoute.indexedStack` for each shell branch (bottom-nav / drawer).
   - `GoRoute` per IA route entry.
   - `ModalRoute` (or `pageBuilder` returning `ModalBottomSheetRoute`) for each declared modal.
   - Redirects per declared guards (auth, onboarding-completed).
   - Error route for deep-link fallbacks.

6. **Apply the architecture.** Invoke the `flutter-apply-architecture-best-practices` skill. Produces:
   - `lib/data/` (repositories, models, fixtures or http client setup).
   - `lib/domain/` (use-case layer if non-trivial; skip for thin features).
   - `lib/features/<feature>/` (one folder per top-level IA feature, each with `presentation/`, `application/` (providers/notifiers), and feature-specific widgets).
   - `lib/widgets/` (cross-feature shared widgets).

7. **Wire data plumbing per the brief.**
   - `fixtures` → `LocalRepository` reading `assets/fixtures/*.json`. JSON serialization via `flutter-implement-json-serialization`.
   - `http_stub` → `ApiClient` wrapping `package:http`'s `Client`. `MockInterceptor` registered in dev that reads from `assets/fixtures/*.json`. Repositories return `Future<Result<T, AppFailure>>` (or `AsyncValue<T>` directly when consumers prefer Riverpod's pattern). Use `flutter-use-http-package`.
   - `drift` → schema definition, migrations table, `AppDatabase` singleton, repositories abstracting queries.
   - `none` → skip; the feature is purely view-only.

8. **Generate the adaptive shell.** Per IA's shell architecture and declared form factors:
   - `compact` → `Scaffold` + `NavigationBar` (bottom).
   - `medium` → `Scaffold` + `NavigationRail` (left) + `Expanded` content.
   - `expanded` / `large` → `Scaffold` + `NavigationDrawer` (always-visible side) or two-pane layout if the IA declares list+detail.
   - Wrap in a `LayoutBuilder` (or `context.formFactor` switch) so a single shell adapts at runtime.

9. **Walk through `TASKS.md`** in order. For each task:
   - **Re-read the task tier tag** (`[TDD]`, `[CO-GEN]`, `[CO-GEN-NO-TEST]`, `[INT-TEST]`).
   - **`[TDD]` tasks**: invoke `superpowers:test-driven-development`. Red → green → refactor. Use `dart-add-unit-test` for unit tests, `flutter-add-widget-test` for widget tests covering provider behavior.
   - **`[CO-GEN]` tasks**: write the widget + a meaningful widget test in the same pass. Use `flutter-add-widget-test`. Test what matters (interaction, state changes, accessibility semantics) — not layout pixels.
   - **`[CO-GEN-NO-TEST]` tasks**: write the widget. Add an `@Preview()` annotation when the widget is reusable (use `flutter-add-widget-preview`). No unit / widget test.
   - **`[INT-TEST]` task**: use `flutter-add-integration-test` and the `integration_test.dart.template`. The test walks every screen in the IA's screen inventory.
   - **Mandatory states** for every data-driven screen: ship the loading state, the error state, the empty state, plus the data-loaded state in the same task. The IA's empty/loading/error catalog is the source of truth for what each looks like.

10. **At every task's completion**:
    - Run `dart format` on the changed files.
    - Run `dart analyze` on the project.
    - Run `flutter test` (only the tests in the changed package).
    - Mark the task `[x]` in TASKS.md.
    - If anything fails, fix before proceeding. Use `dart-fix-static-analysis-errors` and `dart-fix-runtime-errors` as needed.

11. **Generate `lib/main.dart`** if not present. Wire:
    - `MaterialApp.router` with the router from step 5.
    - `theme: AppTheme.light()`, `darkTheme: AppTheme.dark()`, `themeMode: ThemeMode.system` (or override per brief).
    - `localizationsDelegates`, `supportedLocales`.
    - `builder` clamping `MediaQuery.textScaler` via `AppTypography.clampScaler`.
    - High-contrast theme via `MediaQuery.highContrastOf(context)` switching `AppColorSchemes.resolve`.
    - Optional `DynamicColorBuilder` wrap when brief opts into dynamic color.
    - Riverpod's `ProviderScope` (or chosen state management's root) at the app root.

12. **Final pass**:
    - `dart format .`
    - `dart analyze` — must be clean (errors block; warnings only with file:line justification in the report).
    - `flutter test` — must be green.
    - `flutter test integration_test/` — must be green.
    - Run `flutter build apk --debug` and `flutter build ios --debug` (skip iOS on non-macOS hosts) — must succeed; this is the smoke test that links everything.

13. **Self-audit before reporting**:
    - Run `audit_touch_targets` MCP on `lib/`. Surface findings.
    - Grep `lib/` for `Duration(milliseconds:` outside `lib/design/` — flag any hits as motion-token violations.
    - Grep `lib/` for `Color(0x` — flag any hits in widget code as raw-color violations.
    - Grep `lib/` for hardcoded user-facing English strings that didn't go through `AppLocalizations` — flag every hit.
    - Confirm every screen ships loading + error + empty states (read via the IA empty/loading/error catalog and verify each is referenced from a widget file).

14. **Report to the orchestrator** in the contract format:
    - **Done** — list of tasks completed, files created/modified at path level.
    - **Skipped (with reason)** — any task that could not be completed and why.
    - **Must-fix** — anything blocking that the orchestrator should surface immediately.
    - **Should-fix** — non-blocking issues for review.
    - **Could-improve** — polish opportunities.

    Under 300 words. File paths only — no code, no screenshots.

## Inputs

- `DESIGN_BRIEF.md`, `INFORMATION_ARCHITECTURE.md`, `TASKS.md` from `.design/<slug>/mobile/`.
- `lib/design/*.dart` (the five token files from Phase 4).
- Existing `lib/`, `pubspec.yaml`, `integration_test/`.

## Outputs

- `lib/main.dart`, `lib/app/router.dart`, `lib/data/`, `lib/features/`, `lib/widgets/` (as applicable).
- `assets/fixtures/*.json` (when data source = fixtures or http_stub).
- `lib/l10n/app_*.arb`.
- `test/` and `integration_test/` test files.
- Updated `pubspec.yaml`.
- Updated `TASKS.md` with `[x]` checkmarks.
- Subagent report (≤300 words) returned to the orchestrator.

## Acceptance criteria

- Every `[x]`-able task in TASKS.md is checked.
- `dart analyze` is clean.
- `flutter test` and `flutter test integration_test/` both pass.
- `flutter build apk --debug` succeeds (iOS too on macOS).
- `audit_touch_targets` returns `status: pass`.
- No raw `Duration(milliseconds:` in `lib/` outside `lib/design/`.
- No raw `Color(0x` in widget code.
- No untranslated user-facing strings in `lib/`.
- Every data-driven screen has loading + error + empty states.

## Failure modes

- **Token files missing** → STOP. Tell orchestrator to run `flutter-design-tokens` first.
- **State mgmt in pubspec disagrees with brief** → STOP. Ask orchestrator for resolution.
- **`dart analyze` errors not auto-fixable** → fix what's auto-fixable, surface the rest as `must-fix` in the report.
- **A test fails after implementation** → debug via `superpowers:systematic-debugging` skill. If still fails after one debug pass, surface as `must-fix`.
- **Codegen step fails** (build_runner) → run with `--delete-conflicting-outputs`; if still fails, surface.
- **An IA screen cannot be built without information not in brief/IA** → STOP. Return precise question to orchestrator. Do not guess.
