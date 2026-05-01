# flutter-design

End-to-end design-to-build skillset for Material 3 Flutter mobile apps. Takes a feature from blank page through brief, IA, design tokens, scaffolded vertical slice, and ruthless review — without drifting into generic AI-Material aesthetics.

Mirrors the existing web `design-flow` skillset, retuned for mobile primitives (bottom nav, modal sheets, system back, gestures, form-factor adaptation, M3 motion, named-philosophy aesthetics expressed via `ThemeExtension`).

## When to use

- "Design a Flutter app for X from scratch"
- "Run the full mobile design flow"
- "Take this feature through brief → tokens → build → review"
- "Set up Material 3 tokens that feel like [philosophy]"

If you only need a single phase (just tokens, just a review), invoke that skill directly: `/flutter-design-tokens`, `/flutter-design-review`, etc.

## What's in the slice (this commit)

This repository currently contains the **highest-leverage subset** of the full skillset, intended for shape review before the rest is generated. The full plan (17 files, 7 skills, 3 MCP tools, 9 templates, plus persona prompt and CLAUDE.md template) is summarized below; what's present today is **bolded**.

### Skills

- **`flutter-design-flow`** — orchestrator. Hybrid dispatch: inline for design phases (1–4), subagents for build/review (5–6).
- `flutter-design-brief` — Phase 2. Mobile-shaped brief (data source, accessibility level, target locales, target form factors, philosophy).
- `flutter-information-architecture` — Phase 3. Mobile-native IA: shell architecture, navigation graph, modal vs route, deep links, gesture map, focus modes.
- **`flutter-design-tokens`** — Phase 4. Generates the 5-file token system (`design_tokens.dart`, `color_schemes.dart`, `typography.dart`, `theme.dart`, `context_extensions.dart`) from brief + philosophy.
- `flutter-brief-to-tasks` — Phase 5 prep. Splits brief + IA into ordered, vertical-slice tasks.
- `flutter-frontend` — Phase 5. Spawns build subagent. Scaffolds `go_router` from the IA, wires Riverpod, sets up l10n by default, ships every screen with loading/error/empty states, adapts to declared form factors. TDD tiered (strict for logic, co-gen for stateful interactive widgets, integration_test always).
- `flutter-design-review` — Phase 6. Spawns review subagent. Hybrid widget-preview + integration_test screencap pass at every form factor, light/dark, 100%/130%/200% text scales. Plus static audits via the MCP tools below.

### MCP tools (Dart, sibling to `dart_mcp_server`)

- **`generate_theme_data`** — takes brief + philosophy + seeds, emits the 5-file token output deterministically.
- **`audit_theme_contrast`** — parses `theme.dart`, runs WCAG AA/AAA contrast math on every `ColorScheme` pair, returns failures with token names.
- **`audit_touch_targets`** — static-analyzes widget code for `IconButton`/`GestureDetector`/`InkWell` minimum sizes (48dp default; brief-configurable).

### Templates

- **`design_tokens.dart.template`** — raw values + `ThemeExtension`s for spacing, radius, motion, elevation, breakpoints, shadows, glass.
- **`color_schemes.dart.template`** — light/dark `ColorScheme` builders with M3 contrast-level support.
- **`typography.dart.template`** — `TextTheme` with display + body font separation, AAA-bound text scaling.
- **`theme.dart.template`** — composes `ThemeData.light()` / `.dark()` with all extensions and per-philosophy component overrides.
- **`context_extensions.dart.template`** — `context.spacing.md` / `context.motion.standard` / `context.colors.primary` ergonomic accessors.
- `integration_test.dart.template` — IA-walking screen-by-screen test for Phase 6 review.
- `DESIGN_BRIEF.md.template` — mobile brief sections.
- `INFORMATION_ARCHITECTURE.md.template` — mobile IA sections.
- `TASKS.md.template`, `DESIGN_REVIEW.md.template`.

### Other deliverables

- `SOP.md` — workflow standard operating procedure (human-facing).
- `CLAUDE.md` — project-bias template for Flutter repos.
- `prompts/persona.md` — portable persona prompt (non-Claude-Code surfaces).

## Project artifacts

Per-feature design artifacts land at `.design/<feature-slug>/mobile/` to coexist with web design artifacts at `.design/<feature-slug>/web/`. The slug is short, lowercase, hyphenated, and stable across phases.

```
.design/
└── <feature-slug>/
    ├── mobile/
    │   ├── DESIGN_BRIEF.md
    │   ├── INFORMATION_ARCHITECTURE.md
    │   ├── TASKS.md
    │   ├── DESIGN_REVIEW.md
    │   └── screenshots/
    │       ├── home-compact-light.png
    │       ├── home-compact-dark.png
    │       ├── home-medium-light.png
    │       └── ...
    └── web/                  ← optional, for projects with both surfaces
```

## Opinions, in one place

- **Aesthetic:** Material 3 base (`useMaterial3: true`, `ColorScheme.fromSeed`). Philosophy library applied via `ThemeExtension<T>` deltas. No Cupertino-strict mode.
- **State management:** Riverpod (`flutter_riverpod` + `riverpod_generator` + `riverpod_annotation`). Brief override switches to Bloc / Provider / `ChangeNotifier`.
- **Routing:** `go_router`, scaffolded directly from the IA's navigation graph.
- **Localization:** `flutter_localizations` + `intl` + `app_en.arb` on by default.
- **Data:** brief picks fixtures / stubbed HTTP (`mock_client`) / `drift`. Loading/error/empty states are mandatory per data-driven screen.
- **TDD:** tiered. Strict red-green-refactor for repositories, providers, parsers, validators, formatters, mappers. Co-gen tests for stateful interactive widgets. No widget tests for pure layout/decoration. Integration test always.
- **Accessibility:** brief-driven, AA hard floor by default, AAA opt-in, per-screen waivers with justification. `audit_theme_contrast` enforces the floor mechanically.
- **Form factors:** brief-driven, default `[compact, medium]`. Foldable, expanded, and large opt-in.
- **Motion:** M3 `Easing` and `Durations` are the default. Per-philosophy overrides live in `AppMotion` (a `ThemeExtension`). All implicit animations respect `MediaQuery.disableAnimations`.

## Installation

### Prerequisites

- **Dart SDK ≥ 3.4** (`dart --version`).
- **Flutter SDK ≥ 3.22** (only required at the host project's runtime; the MCP server itself is pure Dart).
- **Claude Code CLI** with MCP support (`claude mcp list` should run).

### 1. Get the plugin

```bash
git clone https://github.com/<owner>/flutter-design.git ~/flutter-design
```

Replace the path if you'd rather check it out elsewhere — every command below substitutes the location into a single template string.

### 2. Build the MCP server

```bash
cd ~/flutter-design/mcp/flutter-design-mcp
dart pub get
dart test          # 63 tests; all green confirms the install is sane
```

### 3. Install as a Claude Code plugin (global, user scope)

The repo ships its own marketplace manifest (`.claude-plugin/marketplace.json`) and plugin manifest (`.claude-plugin/plugin.json`). Register the marketplace, then install the plugin:

```bash
claude plugin marketplace add ~/flutter-design
claude plugin install flutter-design@flutter-design-local
```

Verify:

```bash
claude plugin list | grep -A 3 flutter-design
# ❯ flutter-design@flutter-design-local
#   Version: 0.1.0
#   Scope: user
#   Status: ✔ enabled

claude mcp list | grep flutter-design
# flutter-design: dart run …server.dart - ✓ Connected
```

This single install gives you:

- **Skills** — `/flutter-design-flow`, `/flutter-design-tokens`, `/flutter-design-review`, etc., available in any project.
- **MCP server** — `generate_theme_data`, `audit_theme_contrast`, `audit_touch_targets` auto-started when a session needs them (config lives in `.mcp.json` at the plugin root).
- **Templates + references** — the philosophy library and the five `.template` files the generator renders.

### 4. Lint the skills (optional)

```bash
dart run dart_skills_lint --skills-directory ~/flutter-design/skills
```

### Uninstall

```bash
claude plugin disable flutter-design@flutter-design-local
claude plugin marketplace remove flutter-design-local
```

---

## Usage — step-by-step on a real Flutter project

The plugin orchestrates a full design-to-build flow. The first time through, follow it end-to-end; later you can invoke individual phases directly.

### Step 1 — open the Flutter project

```bash
cd ~/projects/my-flutter-app
claude
```

The plugin assumes a standard Flutter layout (`pubspec.yaml`, `lib/`, `test/`).

### Step 2 — kick off the flow

In the Claude session:

```
/flutter-design-flow
```

This is the orchestrator. It walks Phases 2 → 6 (brief → IA → tokens → build → review). For a focused subset, invoke individual phases:

| You want | Slash command |
|----------|---------------|
| Just the brief | `/flutter-design-brief` |
| Just the IA | `/flutter-information-architecture` |
| Just regenerate tokens | `/flutter-design-tokens` |
| Just the audit pass | `/flutter-design-review` |

### Step 3 — author the brief

Phase 2 produces `.design/<feature-slug>/mobile/DESIGN_BRIEF.md`. Claude asks for:

- The feature name + one-line problem.
- Target users + form factors (`compact`, `medium`, `expanded`, `large`).
- Aesthetic philosophy — pick exactly one from the library (`Calm / Spatial`, `Density-First`, `Material You`, etc. — see the bottom of this file or `references/philosophy-library.md`).
- Brand seed color (and optional secondary/tertiary).
- Accessibility level (`AA` default, `AAA` opt-in) + touch-target minimum (default 48dp).
- State management, data source, locales.

Iterate with Claude until the brief reads true. The brief is the contract every later phase obeys.

### Step 4 — generate tokens

```
/flutter-design-tokens
```

Under the hood this calls the MCP `generate_theme_data` tool, which:

1. Parses `DESIGN_BRIEF.md`.
2. Resolves the philosophy from `references/philosophy-library.yaml`.
3. Renders five files into `lib/design/`:
   - `design_tokens.dart` — raw values + `ThemeExtension`s.
   - `color_schemes.dart` — light + dark `ColorScheme.fromSeed`.
   - `typography.dart` — `TextTheme` per philosophy.
   - `theme.dart` — composed `ThemeData`.
   - `context_extensions.dart` — `context.spacing.md` ergonomics.
4. Runs `dart format` so output is byte-stable across runs.

Wire the theme into `MaterialApp`:

```dart
import 'package:my_app/design/theme.dart';

return MaterialApp(
  theme: AppTheme.light(),
  darkTheme: AppTheme.dark(),
  // ...
);
```

### Step 5 — audit the tokens

After tokens land, `/flutter-design-tokens` automatically runs `audit_theme_contrast` against the generated `ColorScheme`. Expect `status: pass` for any philosophy except deliberately-low-contrast ones (`Japanese Minimalism` at AAA strict will warn).

If something fails, Claude surfaces the failing pair + a recommendation (reseed, bump `contrastLevel`, or override the role) and re-runs.

### Step 6 — build the slice

```
/flutter-frontend
```

Phase 5. Spawns a build subagent that scaffolds `go_router` from the IA, wires Riverpod, sets up `flutter_localizations`, and ships every screen with loading / error / empty states. TDD-tiered: strict for repos/providers/parsers, co-gen for stateful widgets, integration tests always.

### Step 7 — review

```
/flutter-design-review
```

Phase 6. Spawns a review subagent that:

- Captures screenshots at every form factor × light/dark × text-scale combination from the brief.
- Calls `audit_touch_targets` to flag any `IconButton` / `GestureDetector` / `InkWell` smaller than the brief's minimum.
- Re-runs `audit_theme_contrast`.
- Writes findings to `.design/<feature-slug>/mobile/DESIGN_REVIEW.md` with a "Must fix" / "Should fix" / "Nit" split.

### Calling MCP tools directly (optional, advanced)

The three tools are also callable from inside any Claude session via the standard MCP plumbing — useful when you want to audit a theme that wasn't generated through this flow:

```
Use the audit_theme_contrast tool with target.light = {…hex map…} and target.dark = {…hex map…} at level AA.
```

```
Use the audit_touch_targets tool with paths = ["lib/features/journal"] and minimum_dp = 48.
```

### Troubleshooting

- **`claude mcp list` shows `✗ Failed to connect`.** Run `dart run ~/flutter-design/mcp/flutter-design-mcp/bin/server.dart < /dev/null` directly — if it errors, the issue is in the server (file an issue with the stack trace). If it exits cleanly, the issue is in the Claude Code config; remove and re-add: `claude mcp remove flutter-design --scope user && claude mcp add flutter-design --scope user -- dart run ...`.
- **Tokens regen produces a diff every time.** Likely your editor is auto-formatting differently from `dart format`. The MCP tool runs `dart format` on every output; configure your editor to match.
- **Generated `theme.dart` won't compile.** Run `flutter pub get` in your project; the templates assume Material 3 (`flutter ≥ 3.22`).

## Philosophies supported

Inherited from the web `frontend-design` library:
Dieter Rams · Swiss / International · Brutalist · Editorial · Japanese Minimalism · Scandinavian · Material You

Mobile-native additions (this skill):
- **Material You Expressive** — full M3 expressive: dynamic color, large-radius springy components, motion-forward.
- **Calm / Spatial** — generous whitespace, single hero per screen, soft motion, low chroma. (Things 3, Headspace, Oak.)
- **Density-First** — info-rich, tabular, high-contrast, fast. (Robinhood, Trading 212, Bloomberg.)
- **Storytelling** — full-bleed illustrations, one-thought-per-screen, swipe-as-narrative. (Duolingo onboarding, Calm, Pi.)
- **Tactile / Glass** — translucent surfaces, parallax, depth via blur, premium feel. (Apple Music, Arc Search.)

Each philosophy declares: seed color stance, neutral-tint stance, type ramp, radius scale, motion profile, elevation/shadow stance, density, gesture vocabulary, mobile-strong / mobile-weak rating.
