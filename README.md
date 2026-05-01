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

## Verifying the install

```bash
# Lint every SKILL.md against the agent-skills spec.
dart run dart_skills_lint --skills-directory plugins/flutter-design/skills

# (When MCP tools are implemented) start the server and query its tool catalogue.
dart run plugins/flutter-design/mcp/flutter-design-mcp/bin/server.dart
```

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
