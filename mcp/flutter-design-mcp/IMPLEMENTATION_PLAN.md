# Implementation plan — `flutter-design-mcp`

A self-contained, executable plan for implementing the three MCP tools whose specs already live in `tools/*.md`. Hand this file to a fresh engineer or agent; they should be able to build the package end-to-end without re-reading the rest of the plugin.

**Total effort estimate:** 2–4 days of focused work for a Dart-fluent engineer; ~1 day for a capable autonomous agent.

---

## Context

The `flutter-design` plugin currently contains three MCP tool **specifications** (input/output JSON schemas, Dart pseudo-code, failure modes) but no runnable implementation. The skills reference these tools by name; without the implementation they are guidance-only.

This plan delivers:

- A Dart package at `~/flutter-design/mcp/flutter-design-mcp/` exposing three MCP tools over stdio.
- A YAML mirror of `references/philosophy-library.md` so the generator can read it programmatically.
- Tests covering the contrast math, the touch-target AST walker, and the template renderer.
- An MCP config snippet ready to paste into `~/.claude/settings.json`.

The plan **does not** modify any existing SKILL.md, template, or reference doc. Those are the contract; this is the implementation behind them.

---

## Prerequisites

A new client should have, before starting:

- **Dart SDK ≥ 3.4** (`dart --version` to confirm).
- **Flutter SDK ≥ 3.22** (only needed for `audit_touch_targets`'s analyzer integration tests; the server itself doesn't depend on Flutter).
- Read access to the repo at `~/flutter-design/`.
- Read these three specs, in order, before writing code:
  1. [`README.md`](README.md) — the server's role and dependency list.
  2. [`tools/generate_theme_data.md`](tools/generate_theme_data.md).
  3. [`tools/audit_theme_contrast.md`](tools/audit_theme_contrast.md).
  4. [`tools/audit_touch_targets.md`](tools/audit_touch_targets.md).
  5. Skim [`../../references/philosophy-library.md`](../../references/philosophy-library.md) — the data the generator transforms.
  6. Skim [`../../templates/design_tokens.dart.template`](../../templates/design_tokens.dart.template) and `theme.dart.template` to see the substitution markers (`{{...}}`).

The specs are the source of truth. If this plan and a spec disagree, the **spec wins** — file an update to this plan.

---

## Architecture

Final package layout:

```
mcp/flutter-design-mcp/
├── pubspec.yaml
├── analysis_options.yaml
├── README.md                          (exists)
├── IMPLEMENTATION_PLAN.md             (this file)
├── tools/                             (specs — already exist; do not modify)
│   ├── generate_theme_data.md
│   ├── audit_theme_contrast.md
│   └── audit_touch_targets.md
├── bin/
│   └── server.dart                    ← MCP stdio entrypoint, registers 3 tools
├── lib/
│   ├── flutter_design_mcp.dart        ← public re-exports (rare; mostly internal)
│   ├── tools/
│   │   ├── generate_theme_data.dart
│   │   ├── audit_theme_contrast.dart
│   │   └── audit_touch_targets.dart
│   └── support/
│       ├── brief_parser.dart          ← reads DESIGN_BRIEF.md
│       ├── philosophy_library.dart    ← typed model + YAML loader
│       ├── template_renderer.dart     ← {{...}} substitution
│       ├── contrast_math.dart         ← WCAG 2.1 luminance + ratio
│       ├── contrast_pairs.dart        ← documented role pairs (fixed)
│       ├── theme_dart_parser.dart     ← analyzer-based theme.dart reader
│       └── widget_scanner.dart        ← analyzer-based touch-target scanner
└── test/
    ├── support/
    │   ├── brief_parser_test.dart
    │   ├── philosophy_library_test.dart
    │   ├── template_renderer_test.dart
    │   ├── contrast_math_test.dart
    │   └── widget_scanner_test.dart
    ├── tools/
    │   ├── generate_theme_data_test.dart
    │   ├── audit_theme_contrast_test.dart
    │   └── audit_touch_targets_test.dart
    └── fixtures/
        ├── briefs/
        │   ├── calm-spatial.md
        │   ├── density-first.md
        │   └── invalid-missing-philosophy.md
        ├── widgets/
        │   ├── shrunken_icon_button.dart
        │   ├── compliant_icon_button.dart
        │   └── unverified_gesture_detector.dart
        └── color_schemes/
            ├── passes_aa.json
            └── fails_aa.json
```

Plus, in the repo's `references/`:

```
references/
├── philosophy-library.md       (exists — human-readable, do not modify)
└── philosophy-library.yaml     ← NEW: machine-readable mirror
```

---

## Dependency map (task ordering)

```
T1 (skeleton)
   └─ T2 (YAML mirror)
       └─ T3.1 (philosophy_library.dart)
           └─ T4 (generate_theme_data)
               └─ T7 (wire-up)
   └─ T3.2 (contrast_math) ─┬─ T5 (audit_theme_contrast)
                            │       └─ T7
   └─ T3.3 (template_renderer) ─ T4
   └─ T3.4 (brief_parser) ─ T4 + T5
   └─ T3.5 (widget_scanner) ─ T6 (audit_touch_targets)
                                  └─ T7
```

Tracks T3.1–T3.5 are independent and can be done in parallel after T1. T4, T5, T6 are independent after their support deps are done. T7 is the integration wire-up at the end.

---

## Tasks

Each task has a tier tag (same scheme as the plugin's TASKS.md template):

- `[TDD]` — strict red-green-refactor. Logic.
- `[CO-GEN]` — write code + meaningful test together.
- `[CO-GEN-NO-TEST]` — write code; no test (config / scaffolding / wiring).

After every task: run `dart format .`, `dart analyze`, `dart test`. All three must be clean before moving on.

---

### T1 — Project skeleton

#### T1.1 `pubspec.yaml` `[CO-GEN-NO-TEST]`

Create `pubspec.yaml`:

```yaml
name: flutter_design_mcp
description: MCP server exposing theme generation, contrast audit, and touch-target audit tools for the flutter-design plugin.
version: 0.1.0
publish_to: none

environment:
  sdk: '>=3.4.0 <4.0.0'

dependencies:
  dart_mcp: ^0.4.0       # confirm exact version against ../../mcp/dart-ai/pkgs/dart_mcp
  analyzer: ^7.0.0
  material_color_utilities: ^0.11.0
  yaml: ^3.1.2
  path: ^1.9.0
  args: ^2.5.0

dev_dependencies:
  test: ^1.25.0
  lints: ^5.0.0
```

**Verification:** `dart pub get` succeeds.

> **Open question for the new client:** confirm whether to depend on `package:dart_mcp` from pub.dev or path-depend on `../../../mcp/dart-ai/pkgs/dart_mcp_server`. The repo vendors the latter; pub.dev is cleaner if the API is stable. Stop and ask the orchestrator if unclear.

#### T1.2 `analysis_options.yaml` `[CO-GEN-NO-TEST]`

```yaml
include: package:lints/recommended.yaml

analyzer:
  language:
    strict-casts: true
    strict-inference: true
    strict-raw-types: true

linter:
  rules:
    - prefer_final_locals
    - prefer_const_constructors
    - require_trailing_commas
```

**Verification:** `dart analyze` runs (will be clean — no source yet).

#### T1.3 `bin/server.dart` skeleton `[CO-GEN-NO-TEST]`

Create a minimal MCP server that starts, registers no tools, and accepts stdio messages.

```dart
import 'package:dart_mcp/server.dart';
import 'package:flutter_design_mcp/tools/generate_theme_data.dart';
import 'package:flutter_design_mcp/tools/audit_theme_contrast.dart';
import 'package:flutter_design_mcp/tools/audit_touch_targets.dart';

Future<void> main(List<String> args) async {
  final server = McpServer(
    name: 'flutter-design-mcp',
    version: '0.1.0',
  );

  // Tools registered as their implementations land:
  // server.registerTool(GenerateThemeDataTool());
  // server.registerTool(AuditThemeContrastTool());
  // server.registerTool(AuditTouchTargetsTool());

  await server.serve();
}
```

**Verification:**

```bash
dart run bin/server.dart < /dev/null
# exits cleanly (no infinite block since stdin closed)
```

#### T1.4 Smoke test `[TDD]`

`test/server_smoke_test.dart` — confirm the server constructs without throwing.

**Verification:** `dart test` green.

---

### T2 — YAML mirror of `philosophy-library.md`

#### T2.1 Schema design `[CO-GEN-NO-TEST]`

Define the shape. Suggested schema (place the doc inline in `philosophy-library.yaml`'s top comment):

```yaml
# philosophy-library.yaml — machine-readable mirror of philosophy-library.md.
# Adding a philosophy: also update philosophy-library.md (human-readable source).
# The two MUST stay in sync. CI should diff their philosophy lists.
$version: 1
philosophies:
  - name: "Dieter Rams"                    # exact, case-sensitive
    spacing:
      base_dp: 8
      curve: balanced
      values: { xxs: 2, xs: 4, sm: 8, md: 12, lg: 16, xl: 24, xxl: 32, xxxl: 48 }
    radius:
      profile: sharp
      values: { xs: 0, sm: 2, md: 4, lg: 6, xl: 8 }
    motion:
      durations_ms: { instant: 50, fast: 120, standard: 200, slow: 320, expressive: 500 }
      curves:
        standard: Easing.standard
        emphasized: Easing.standard          # Rams uses standard everywhere
        emphasized_accelerate: Easing.standard
        emphasized_decelerate: Easing.standard
        legacy: Easing.legacy
    elevation:
      profile: flat
      values: [0, 0.5, 1, 1.5, 2, 3]
    typography:
      display: { family: "Inter", weight: w500, tracking: -0.01 }
      body: { family: "Inter", weight: w400, tracking: 0 }
      mono: null
    color:
      contrast_level: 0.0
    density:
      visual: standard
    components:
      app_bar_center_title: false
      button_radius_token: sm
      button_min_height: 48
      card_elevation_token: level0
      card_outline: hairline
      nav_bar_height: 80
      nav_label_behavior: alwaysShow
      page_transition_android: ZoomPageTransitionsBuilder
      splash_factory: InkSparkle
    aesthetic:
      neutral_chroma: 0.4
      shadows: flat
      glass: disabled
    mobile_rating: strong
```

#### T2.2 Translate the .md to .yaml `[CO-GEN-NO-TEST]`

Translate all 12 philosophies from `references/philosophy-library.md` into `references/philosophy-library.yaml`. Preserve every dimension. The .md remains the human-readable source; the .yaml is what code reads.

**Verification:** the YAML parses (`yaml: ^3.1.2`'s `loadYaml`) without exception. (Real schema validation lands in T3.1.)

#### T2.3 Sync test `[TDD]`

`test/support/philosophy_library_sync_test.dart` — read both `philosophy-library.md` (regex out the `### <Name>` headings) and `philosophy-library.yaml`, assert the philosophy name lists match exactly. Future-proofs against drift.

**Verification:** `dart test` green.

---

### T3 — Shared support code

Each can be done in parallel after T1.

#### T3.1 `philosophy_library.dart` `[TDD]`

`lib/support/philosophy_library.dart`:

- `class Philosophy` — typed model: name, spacing, radius, motion, elevation, typography, color, density, components, aesthetic, mobileRating.
- `class PhilosophyLibrary` — singleton; loads `philosophy-library.yaml` lazily (on first call) and exposes:
  - `static Philosophy resolve(String name)` — exact-match lookup.
  - `static List<String> get knownNames`.
  - `static int contrastLevelForAccessibility(Philosophy p, String level)` — `'AA' → p.color.contrastLevel`; `'AAA' → max(0.5, p.color.contrastLevel + 0.5)`.

Tests:

- All 12 philosophies load.
- `resolve('Calm/Spatial')` returns expected spacing/motion deltas.
- `resolve('NotARealPhilosophy')` throws `UnknownPhilosophyException` listing known names.
- `contrastLevelForAccessibility` upgrades correctly per level.

**Verification:** `dart test test/support/philosophy_library_test.dart` green.

#### T3.2 `contrast_math.dart` `[TDD]`

`lib/support/contrast_math.dart`:

- `double relativeLuminance(int rgb)` — WCAG 2.1 formula. Take a 24-bit color int, return luminance.
- `double ratio(int a, int b)` — return WCAG ratio (1.0..21.0).
- `double ratioHex(String aHex, String bHex)` — convenience.

Tests with known reference values:

- `ratio(0xFFFFFF, 0x000000)` ≈ 21.0 (max).
- `ratio(0xFFFFFF, 0xFFFFFF)` == 1.0 (min).
- `ratio(0x767676, 0xFFFFFF)` ≈ 4.54 (right at AA body edge).
- Five more sample pairs from WebAIM's contrast checker.

**Verification:** `dart test test/support/contrast_math_test.dart` green.

#### T3.3 `template_renderer.dart` `[TDD]`

`lib/support/template_renderer.dart`:

- `class TemplateRenderer` — given a template string with `{{KEY}}` markers and a `Map<String, String> values`, return the substituted string.
- Strict mode (default): unknown keys raise `MissingTemplateValueException`.
- Loose mode (opt-in via constructor flag): unknown keys remain literal `{{KEY}}` (useful for partial render previews).
- `static String renderFile(String templatePath, Map<String, String> values)` — read + render.

Tests:

- Single substitution.
- Multiple substitutions.
- Substitution where the value contains `{{` (must not be re-processed).
- Strict mode raises on unknown key.
- Loose mode preserves unknown key.
- Empty template returns empty string.

**Verification:** `dart test test/support/template_renderer_test.dart` green.

#### T3.4 `brief_parser.dart` `[TDD]`

`lib/support/brief_parser.dart`:

- `class Brief` — typed model: featureSlug, philosophy, philosophyOverrides (map), seedColor, seedSecondary, seedTertiary, accessibilityLevel, accessibilityWaivers, formFactors (list), locales, dataSource, stateMgmt, dynamicColor (bool).
- `class BriefParser` — `static Future<Brief> parse(String briefPath)`.
- Reads the `DESIGN_BRIEF.md.template`-shaped sections. Use a tolerant parser (Markdown structure is loose); look for the explicit "Aesthetic direction", "Engineering choices", "Accessibility" headings and extract the documented bullet keys.
- Throws `BriefParseException` with field name on missing required fields.

Tests:

- `test/fixtures/briefs/calm-spatial.md` parses cleanly.
- `test/fixtures/briefs/invalid-missing-philosophy.md` throws with `philosophy` named.
- Optional fields (`seedSecondary`) parse to `null` when absent.
- Accessibility waivers list parses correctly.

**Verification:** `dart test test/support/brief_parser_test.dart` green.

#### T3.5 `widget_scanner.dart` `[TDD]`

`lib/support/widget_scanner.dart`:

- `class WidgetScanner` — `Future<List<Finding>> scanFile(String path, {required double minDp, required ThemeContext themeContext})`.
- Internal `class TappableVisitor extends RecursiveAstVisitor<void>` — walks every `InstanceCreationExpression` and `MethodInvocation`.
- Detects tappable widgets per the spec's list (IconButton, GestureDetector with onTap, InkWell with onTap, etc.).
- Resolves declared size by walking parent constraints (SizedBox/ConstrainedBox) and reading `styleFrom(minimumSize:, tapTargetSize:)`.
- Falls back to "unverified" when constraints are dynamic (`Expanded`, `Flexible`, `LayoutBuilder`).
- Returns `Finding` objects per the spec's output schema.

Tests:

- `test/fixtures/widgets/shrunken_icon_button.dart` produces one `fail` finding at the right line.
- `test/fixtures/widgets/compliant_icon_button.dart` produces zero findings.
- `test/fixtures/widgets/unverified_gesture_detector.dart` produces one `unverified` finding.

**Verification:** `dart test test/support/widget_scanner_test.dart` green.

---

### T4 — `generate_theme_data` tool

After T1, T2, T3.1, T3.3, T3.4 done.

#### T4.1 Tool class scaffold `[CO-GEN-NO-TEST]`

`lib/tools/generate_theme_data.dart` — class extends MCP tool base. Wire empty `call()` returning a placeholder result.

Register in `bin/server.dart`. Smoke-test that listing the server's tools now includes `generate_theme_data`.

#### T4.2 Resolve plugin root `[CO-GEN-NO-TEST]`

The tool needs to find the `templates/` directory. Approach: accept an optional `plugin_root` argument in the tool input (default: walk up from `Platform.script` looking for `templates/`). Easier to test.

#### T4.3 Wire pipeline end-to-end `[CO-GEN]`

In `call()`:

1. Parse brief via `BriefParser.parse(input.briefPath)`.
2. Resolve philosophy via `PhilosophyLibrary.resolve(brief.philosophy)`. Apply `philosophyOverrides` (one-key-at-a-time map merge).
3. Build the `Map<String, String>` substitution values from the philosophy.
4. Render each of the 5 templates via `TemplateRenderer.renderFile(...)`.
5. Apply `overwrite_policy`:
   - `fail` — if any output exists, return `status: skipped` with the conflicting path.
   - `extend` — if `design_tokens.dart` exists, attempt section-merge (this is non-trivial; see T4.4).
   - `force` — overwrite unconditionally.
6. If `dry_run: false`, write each file. Run `dart format <output_dir>`.
7. Return the result struct.

Tests:

- Full generation against `test/fixtures/briefs/calm-spatial.md` produces 5 files at the expected paths, byte-for-byte stable across runs.
- `dry_run: true` returns previews without writing.
- `overwrite_policy: fail` aborts when output exists.

**Verification:** `dart test test/tools/generate_theme_data_test.dart` green.

#### T4.4 Extend-merge for existing files `[TDD]`

The `extend` policy needs to:

- Read existing file.
- Detect existing `ThemeExtension` registrations and `ColorScheme` static refs.
- Add missing brightness variants without touching the existing ones.
- Add new ThemeExtensions if the philosophy added one (e.g., glass).
- Never *narrow* a scale (if the existing `AppSpacing` had `xxxxl: 96`, the new gen must preserve it as a comment if the philosophy doesn't define it).

This is the most complex sub-task. **Recommendation:** ship T4.3 with `extend` falling back to `force` + a warning, and tackle real extend-merge in a follow-up. Mark with a `// TODO(extend-merge):` and a tracking line in this plan.

**Verification:** `dart test test/tools/generate_theme_data_extend_test.dart` (when implemented) green.

---

### T5 — `audit_theme_contrast` tool

After T1, T3.2 done.

#### T5.1 Tool class scaffold `[CO-GEN-NO-TEST]`

`lib/tools/audit_theme_contrast.dart` — class scaffold + register in `bin/server.dart`.

#### T5.2 Documented pairs constant `[CO-GEN-NO-TEST]`

`lib/support/contrast_pairs.dart` — fixed list per the spec's documented-pairs table. Includes the WCAG target levels (AA body / AA large / AAA body / AAA large / UI component).

#### T5.3 ColorScheme JSON target acceptance `[CO-GEN]`

When input is `{ light: {...hex map}, dark: {...hex map} }`, parse directly. Validate every documented role is present; throw on missing.

Tests:

- `test/fixtures/color_schemes/passes_aa.json` returns `status: pass`.
- `test/fixtures/color_schemes/fails_aa.json` returns `status: fail` with specific failing pair.

#### T5.4 `theme.dart` parsing `[CO-GEN]`

`lib/support/theme_dart_parser.dart` — given `theme.dart` path:

1. Use the analyzer to find imports → locate `color_schemes.dart`.
2. In `color_schemes.dart`, find `AppColorSchemes.light` / `.dark` field initializers.
3. Resolve the `ColorScheme.fromSeed(seedColor: ..., brightness: ..., contrastLevel: ...)` arguments.
4. Use `material_color_utilities` to derive the actual ColorScheme map without spinning up Flutter.
5. Return the resolved color map for each brightness.

Tests:

- Parse the bundled template-substituted form (run T4 first to generate a real theme.dart in a fixture project).
- Confirm derived colors match a known reference.

**Verification:** integration test green.

#### T5.5 Pair iteration + ratio computation `[TDD]`

For each documented pair × each brightness × each variant: compute ratio via `ContrastMath.ratio`. Build `Result` list.

#### T5.6 Status aggregation `[TDD]`

- Collect pass/warn/fail counts.
- `status: 'pass'` if all pairs pass at the requested level.
- `status: 'warn'` if pairs pass at requested level but at least one AAA gap exists when level == AA.
- `status: 'fail'` if any pair fails at requested level.
- `fail_on_warnings: true` flips warn → fail.

#### T5.7 Recommendation engine `[TDD]`

Per the spec's "Recommendation engine" section. Heuristics:

- `Reseed` when ≥ 3 pairs of the same role family fail.
- `Bump contrastLevel` when the failure margin is small (< 0.3 ratio) and would clear at `+0.5`.
- `Override role` when failure is isolated.
- `Use container variant` when text-on-color fails but text-on-container passes.

Tests with synthetic schemes designed to trigger each.

**Verification:** `dart test test/tools/audit_theme_contrast_test.dart` green.

---

### T6 — `audit_touch_targets` tool

After T1, T3.5 done.

#### T6.1 Tool class scaffold `[CO-GEN-NO-TEST]`

`lib/tools/audit_touch_targets.dart` — register in `bin/server.dart`.

#### T6.2 Wire to WidgetScanner `[CO-GEN]`

`call()`:

1. Resolve `paths` to a list of `.dart` files (recursive under directories).
2. Apply waivers (skip files matched by a waiver, log them as `waived`).
3. For each file, instantiate a fresh `WidgetScanner` and collect findings.
4. Apply `include_unverified` filter.
5. Aggregate summary counts.
6. Return.

Tests with the fixture widgets from T3.5.

#### T6.3 Theme-default resolution `[CO-GEN]`

When a tappable doesn't declare a size locally but inherits from theme defaults, `audit_touch_targets` needs to read `lib/design/theme.dart` and confirm the relevant `*Theme` block sets `tapTargetSize: padded` or `minimumSize: Size(48, 48)`.

Approach: when scanning, accept a `themeDartPath` arg. Pre-parse it once via `theme_dart_parser.dart` (build on T5.4) into a `ThemeDefaults` struct. Pass to `WidgetScanner.scanFile`.

If `theme.dart` is absent, treat all theme-defaulted tappables as `unverified` (don't fail).

**Verification:** `dart test test/tools/audit_touch_targets_test.dart` green.

---

### T7 — Wire-up + verification

#### T7.1 End-to-end smoke test `[CO-GEN]`

Create a fixture Flutter project under `test/fixtures/sample_project/` with:

- A minimal brief at `.design/sample/mobile/DESIGN_BRIEF.md` (Calm/Spatial philosophy).
- An empty `lib/`.

Test (`test/end_to_end_test.dart`):

1. Call `generate_theme_data` against the fixture brief. Confirm 5 files written under `test/fixtures/sample_project/lib/design/`.
2. Call `audit_theme_contrast` against the generated `theme.dart`. Expect `status: pass` (Calm/Spatial passes AA at default contrast level).
3. Add a known-bad widget (`shrunken_icon_button.dart`) to `lib/`. Call `audit_touch_targets`. Expect `status: fail`.

**Verification:** `dart test test/end_to_end_test.dart` green.

#### T7.2 Update plugin README `[CO-GEN-NO-TEST]`

Edit `~/flutter-design/README.md`:

- Remove the `(when MCP tools are implemented)` caveat in the verification section.
- Add a "Running the MCP server" subsection with the install snippet (T7.4 below).

#### T7.3 GitHub Actions CI `[CO-GEN-NO-TEST]`

Create `.github/workflows/mcp-ci.yaml` at the repo root:

```yaml
name: MCP CI
on: [push, pull_request]
jobs:
  build:
    runs-on: ubuntu-latest
    defaults:
      run:
        working-directory: mcp/flutter-design-mcp
    steps:
      - uses: actions/checkout@v4
      - uses: dart-lang/setup-dart@v1
      - run: dart pub get
      - run: dart format --set-exit-if-changed .
      - run: dart analyze --fatal-infos
      - run: dart test
```

Plus a separate job that runs `dart run /Users/.../tool/dart_skills_lint/bin/cli.dart` against `skills/` — borrow from the existing repo's lint setup.

**Verification:** push to a branch; CI green.

#### T7.4 MCP install snippet `[CO-GEN-NO-TEST]`

Add to `mcp/flutter-design-mcp/README.md`:

```jsonc
// ~/.claude/settings.json (Claude Code MCP config)
{
  "mcpServers": {
    "flutter-design": {
      "command": "dart",
      "args": [
        "run",
        "/Users/<you>/flutter-design/mcp/flutter-design-mcp/bin/server.dart"
      ]
    }
  }
}
```

Plus a one-line check the user can run after install:

```bash
# Start Claude Code, then in a session, query the MCP tool catalogue.
# All three tool names should appear in the listing.
```

---

## Definition of done

The implementation ships when **all** of the following pass:

- [ ] `dart pub get` clean.
- [ ] `dart format --set-exit-if-changed .` clean.
- [ ] `dart analyze --fatal-infos` clean.
- [ ] `dart test` green — every test file listed above passes.
- [ ] End-to-end smoke (T7.1) green.
- [ ] Plugin README updated (T7.2) — caveat removed.
- [ ] CI green on a feature branch.
- [ ] Manual verification: register the MCP server in Claude Code, start a session, confirm the three tool names appear in the tool catalogue.
- [ ] Manual verification: run `/flutter-design-tokens` end-to-end on a real brief, confirm tokens written deterministically.

Optional but recommended:

- [ ] Extend-merge in `generate_theme_data` (T4.4) implemented.
- [ ] CI also runs against a vendored `flutter` toolchain to validate the generated tokens compile (currently `dart` alone won't catch Flutter-specific compile errors in the templates).

---

## Open questions for the new client

Stop and ask the orchestrator (or repo owner) before guessing:

1. **`dart_mcp` source.** pub.dev or path-dep on the vendored `mcp/dart-ai/pkgs/dart_mcp`? See T1.1.
2. **Template path resolution.** Where does the tool find `~/flutter-design/templates/` at runtime — env var, Platform.script walk-up, or required `plugin_root` argument? Recommendation in T4.2 is the argument; confirm.
3. **`flutter` dependency.** Should the MCP server's tests pull in a Flutter toolchain to validate the generated tokens compile, or stay pure-Dart? Pure-Dart is simpler; Flutter validation is more honest. Recommendation: skip Flutter for now; add a separate `mcp-flutter-validation-ci.yaml` job later.
4. **Philosophy YAML location.** Currently planned at `references/philosophy-library.yaml` (sibling to the `.md`). Confirm — alternatively could live at `mcp/flutter-design-mcp/lib/data/philosophy-library.yaml` (next to the code that reads it). Recommendation: keep at the references root so it's discoverable without entering the MCP package.
5. **Extend-merge complexity.** T4.4 is the hardest sub-task. Ship `force`-as-default for the first cut?

---

## Estimated effort breakdown

| Track | Tasks | Est. effort (hours) |
|-------|-------|---------------------|
| T1 — Skeleton | 4 | 1 |
| T2 — YAML mirror | 3 | 2 (mostly translating 12 philosophies) |
| T3 — Support code | 5 | 6 (TDD-heavy) |
| T4 — generate_theme_data | 4 | 4 (excluding extend-merge) |
| T5 — audit_theme_contrast | 7 | 5 |
| T6 — audit_touch_targets | 3 | 4 (analyzer work is finicky) |
| T7 — Wire-up & CI | 4 | 2 |
| **Total** | **30** | **~24h** |

Add ~6h for extend-merge if T4.4 is in scope from the start. Add ~4h buffer for the analyzer / dart_mcp version surprises.

---

## Reporting back

When the implementation is shipped, the new client should respond with:

1. The set of tasks completed (and any deferred to a follow-up).
2. CI status URL.
3. Confirmation that the three tools appear in the Claude Code tool catalogue when the MCP config is loaded.
4. One end-to-end demo: a fresh brief → `generate_theme_data` → `audit_theme_contrast` → all green.

Anything that didn't work or needed clarification should be added to the **Open questions** section above so the next person doesn't re-discover it.
