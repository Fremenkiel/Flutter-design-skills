# Follow-up plan — `flutter-design-mcp`

The first cut (see `IMPLEMENTATION_PLAN.md`) shipped the spine of all three tools, the philosophy library, the templates pipeline, and an end-to-end smoke test. This document captures everything that was deliberately deferred plus the original plan's open questions, so a later session can pick up without re-deriving context.

**Total effort estimate:** ~1.5–2.5 days for a Dart-fluent engineer; ~0.5 day for an autonomous agent.

---

## What got deferred and why

Each item was deferred because:

1. The first cut needed a runnable end-to-end pipeline more than it needed any single deep sub-system.
2. The plan itself recommended deferring at least two of these (T4.4, T5.4) until the spine was in place.
3. None of the three deferred sub-systems block the other tools — each can be implemented in isolation.

---

## Tracks

### F1 — `extend-merge` for `generate_theme_data` (was T4.4)

**Status:** `overwrite_policy=extend` currently falls through to `force` and emits a warning. See `lib/tools/generate_theme_data.dart` `// TODO(extend-merge):`.

**Why it matters:** The orchestrator's default policy is `extend`. As-is it silently destroys hand-edited `ThemeExtension` registrations and any `ColorScheme.copyWith` overrides a previous run produced. Tolerable for a fresh project; lossy for any project that's already shipped tokens.

**What "extend" must preserve:**

- Existing `ThemeExtension<T>` registrations the user has hand-added (e.g., a custom `AppMotionExtension` not in the philosophy).
- `ColorScheme.copyWith(...)` calls layered on top of `ColorScheme.fromSeed(...)` for role overrides.
- Hand-tuned widening of a scale step (`AppSpacing.xxxxl = 96` when the philosophy stops at `xxxl`) — preserve as a comment + the new value if the philosophy now defines it, otherwise keep the user's value verbatim.
- Imports the user added (e.g., `package:google_fonts/google_fonts.dart`) — don't strip on regen.

**What "extend" must replace:**

- The brand-seed driven blocks (`AppPalette.brandSeed`, `ColorScheme.fromSeed(seedColor: ...)`).
- The philosophy-driven scale values when the philosophy itself changed (philosophy version bump or different name in brief).
- The header comments (philosophy applied / brand seed / etc.) — these are derived facts, never hand-edited.

**Approach:**

Two viable strategies; pick one and document the choice in `tools/generate_theme_data.md`:

#### F1a — section markers in templates (recommended)

Wrap every regenerable block in templates with markers:

```dart
// ───── BEGIN GENERATED: spacing ─────
abstract final class AppSpacing { /* ... */ }
// ───── END GENERATED: spacing ─────
```

`extend` parses the existing file, replaces matched sections, leaves everything else verbatim. Section names are stable and documented; new sections in a newer template version land at the end of the file with a `// ADDED BY MIGRATION` comment so reviewers see them.

Pros: no AST work; reliable; the markers are self-documenting.

Cons: existing files written before markers existed need a one-time migration. Provide a `--migrate-from-force` flag that wraps every known section.

#### F1b — analyzer-based AST diff

Parse old + new with `package:analyzer`, walk both, replace declarations whose names match (`AppSpacing`, `AppRadius`, etc.), preserve the rest.

Pros: no source markup; handles arbitrary user edits.

Cons: a lot of analyzer plumbing; brittle when the user renames a top-level class; slow.

#### Tasks

1. **F1.1** Decide between F1a and F1b. Update `tools/generate_theme_data.md` with the choice + section list.
2. **F1.2** If F1a: add markers to all five `.template` files. Add a fixture old-file that has hand-edits between markers; assert the merge preserves them.
3. **F1.3** Implement merge in a new `lib/support/extend_merge.dart`; unit-test the section parser.
4. **F1.4** Wire the merge into `GenerateThemeDataTool` behind `policy == 'extend'`.
5. **F1.5** Add `test/tools/generate_theme_data_extend_test.dart` covering: hand-edit preserved, philosophy bump replaces scale, new section added at end, malformed marker raises.
6. **F1.6** Remove the `TODO(extend-merge)` warning.

**Verification:** `dart test test/tools/generate_theme_data_extend_test.dart` green; existing tests still green.

---

### F2 — `theme.dart` parsing for `audit_theme_contrast` (was T5.4)

**Status:** `target.theme_path` returns an explicit "not yet implemented" error. Only `target.light` / `target.dark` JSON works. See `lib/tools/audit_theme_contrast.dart`.

**Why it matters:** The Phase 6 review pass should be able to point at `lib/design/theme.dart` and get a contrast verdict without the orchestrator hand-deriving the ColorScheme map. The current workaround forces every caller to spin up a Flutter VM or replicate the M3 algorithm in JSON.

**Approach:**

Use `material_color_utilities` (already a dep) so we can resolve `ColorScheme.fromSeed(...)` *without* a Flutter runtime. The parser:

1. Open `theme.dart` via `package:analyzer`.
2. Find imports → locate `color_schemes.dart` in the same directory.
3. In `color_schemes.dart`, find `AppColorSchemes.light` / `.dark` / `.lightHighContrast` / `.darkHighContrast`.
4. Resolve the `ColorScheme.fromSeed(seedColor: ..., brightness: ..., contrastLevel: ...)` arguments — the seed will be `AppPalette.brandSeed` which traces back to `Color(0xFFRRGGBB)` in `design_tokens.dart`.
5. Hand the seed + brightness + contrastLevel to `material_color_utilities`'s `Scheme.<variant>From(...)` and pull every documented role.
6. Return a `Map<String, int>` per brightness, ready for the existing pair iterator.

**Tasks:**

1. **F2.1** Build `lib/support/theme_dart_parser.dart` with `Future<Map<String, Map<String, int>>> resolve(String themePath)`.
2. **F2.2** Verify `material_color_utilities` exposes the M3 dynamic scheme generation on its public API at the version pinned in `pubspec.yaml`. If not, walk the seed → tones manually.
3. **F2.3** Wire the parser into `AuditThemeContrastTool` behind `target.theme_path`.
4. **F2.4** Add an integration test: run T7.1's E2E pipeline, then call `audit_theme_contrast` against the freshly generated `theme.dart`. Expect `status: pass` for Calm/Spatial.
5. **F2.5** Update `tools/audit_theme_contrast.md` to remove the deferral note.

**Verification:** end-to-end test extended to include a contrast pass; `dart test` green.

---

### F3 — theme-default resolution for `audit_touch_targets` (was T6.3)

**Status:** `WidgetScanner` trusts that Material buttons hit 48dp by virtue of their theme default. It does not actually open `theme.dart` to verify the project's `IconButtonTheme` (etc.) hasn't been overridden to `tapTargetSize: shrinkWrap` or a smaller `minimumSize`. See `lib/support/widget_scanner.dart`.

**Why it matters:** The plan's `Density-First` philosophy bakes `button_min_height: 40` into the YAML — the generated theme will set `MinimumSize(40, 40)`, which is *below* 48dp. Today the audit silently passes those buttons because it never reads the theme. False negatives are the worst outcome for an accessibility tool.

**Approach:**

Reuse F2's parser (or a sibling). Add `lib/support/theme_defaults.dart`:

```dart
class ThemeDefaults {
  final double iconButtonMinDp;
  final double filledButtonMinDp;
  final double iconButtonTapTargetSize;  // 48 if `padded`, child-size if `shrinkWrap`
  // ...
}

Future<ThemeDefaults> from(String themePath);
```

Pass `ThemeDefaults` into `WidgetScanner.scanFile`. When a Material button has no explicit constraints, look up its theme default; if it's `< minDp`, emit `fail` (not silently pass).

**Tasks:**

1. **F3.1** Build `lib/support/theme_defaults.dart` reading the named-theme blocks (`IconButtonThemeData(...)`, `FilledButtonThemeData(...)`, etc.).
2. **F3.2** Add `themeDefaults` argument to `WidgetScanner.scanFile`. When present, replace the "trust theme" heuristic with the actual values.
3. **F3.3** Add `theme_path` argument to `audit_touch_targets`. When the path is set, parse defaults once and pass through.
4. **F3.4** Test: a Density-First-themed project with a default `IconButton` should now `fail` at 48dp.
5. **F3.5** When `theme_path` is absent, behavior stays as today (assumed-pass for Material buttons) — `unverified` is too noisy as the default.

**Verification:** new fixture project + `theme.dart` with shrunken theme defaults → `audit_touch_targets` reports `fail`.

---

### F4 — Flutter compile-validation in CI (open question #3)

**Status:** CI today is pure-Dart. `dart format`, `dart analyze`, `dart test` all green; but `dart` alone cannot catch Flutter-specific compile errors in the generated tokens (e.g., a template typo that produces `IconButton(minimumSize: 48)` — invalid because `minimumSize` expects a `Size`, not a number).

**Why it matters:** Templates evolve. The generator's tests render templates and sniff for `{{` markers but don't compile them. A Flutter-stage CI job is the cheapest way to catch template regressions before they ship.

**Approach:**

Add a second job to `.github/workflows/mcp-ci.yaml`:

1. Set up Flutter (e.g. `subosito/flutter-action@v2`).
2. Spin up a throwaway Flutter project (`flutter create _ci_target`).
3. Copy `test/fixtures/briefs/calm-spatial.md` into `_ci_target/.design/sample/mobile/DESIGN_BRIEF.md`.
4. Run `dart run mcp/flutter-design-mcp/bin/server.dart` in a one-shot mode — or call the tool class directly via a small CI script.
5. `cd _ci_target && flutter analyze` — must be clean.

**Tasks:**

1. **F4.1** Decide whether the MCP server itself supports a "one-shot" CLI mode (e.g. `dart run bin/server.dart --once generate_theme_data --brief ...`). If not, ship a thin `bin/cli.dart` for CI to call.
2. **F4.2** Add the second CI job. Keep it `continue-on-error: true` for the first PR until template stabilizes.
3. **F4.3** Once green for two weeks, flip to required.

**Verification:** CI green on a feature branch that touches a template; intentionally break a template → CI fails.

---

### F5 — extend-merge tracking for the philosophy library itself (latent)

**Status:** Not in the original plan, surfaced while writing F1.

**Why it matters:** When a philosophy gets a new field (e.g. add `aesthetic.haptics: standard | rich`), every downstream `theme.dart` is missing that block. F1's extend-merge handles the *value* drift; it doesn't handle *schema* drift.

**Approach:** when the YAML's `$version` bumps, the generator emits a one-time migration scaffold per output file (`// MIGRATION: <version> added haptics; review block below`) and the developer hand-confirms.

**Tasks:**

1. **F5.1** Add `$version` reading + comparison in `PhilosophyLibrary`.
2. **F5.2** When the brief's recorded library version diverges from the live YAML, emit a migration warning in `generate_theme_data` output.

Defer this until F1 is in place — without extend-merge, schema-drift handling is moot.

---

## Out of scope / explicitly NOT planned here

- **`screenshot_route` tool.** Already covered by `flutter_driver` + `integration_test`; rejected in the original `README.md`.
- **`extract_tokens_from_figma` tool.** A separate plugin if ever needed.
- **Dynamic-color (Material You wallpaper) integration.** Lives in app code, not in the tokens this plugin generates.
- **Hot-reload of philosophy YAML changes during a server session.** Single-process server reload is a tooling niche we don't need to solve.

---

## Dependency map

```
F1 (extend-merge) — independent.
F2 (theme.dart parser) — independent of F1; unblocks F3.
F3 (theme-default resolver) — depends on F2's parser.
F4 (Flutter CI) — independent.
F5 (schema-version migration) — depends on F1.
```

`F1`, `F2`, `F4` are pickable in any order. `F3` waits on `F2`. `F5` waits on `F1`.

---

## Effort breakdown

| Track | Tasks | Est. effort (hours) |
|-------|-------|---------------------|
| F1 — extend-merge | 6 | 6 |
| F2 — theme.dart parser | 5 | 4 |
| F3 — theme-default resolver | 5 | 3 |
| F4 — Flutter CI | 3 | 2 |
| F5 — schema migration | 2 | 1 |
| **Total** | **21** | **~16h** |

---

## Pickup checklist for the next session

- [ ] Read `IMPLEMENTATION_PLAN.md` for context on what's already built.
- [ ] Run `dart test` from `mcp/flutter-design-mcp/` — confirm 63 tests still green before touching anything.
- [ ] Pick one of F1 / F2 / F4 (independent tracks).
- [ ] Open the matching spec in `tools/*.md` and update it as the implementation lands — specs win over plans (per IMPLEMENTATION_PLAN.md ground rule).
