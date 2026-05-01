---
name: flutter-design-tokens
description: Generate the five-file Material 3 token system for a Flutter mobile app — design_tokens.dart, color_schemes.dart, typography.dart, theme.dart, context_extensions.dart — derived from the design brief's philosophy, seed color, accessibility level, and form factors. Light and dark modes mandatory. AA contrast hard floor; AAA gaps surfaced as warnings. Use when starting a new Flutter project, establishing a visual system, setting up Material 3 theming, or mentions "flutter tokens", "theme.dart", "ColorScheme", "Material 3 setup", or "Flutter design system".
---

Generate the foundational design-token system for a Flutter mobile app. Run after the design brief and before any widget code. Every widget written after this references these tokens; nothing hardcodes a value.

## Example prompts

- "Set up Flutter design tokens for this project"
- "Generate Material 3 tokens with a Calm/Spatial philosophy"
- "I need theme.dart and a token system before I start building"
- "Create tokens that match the brief"

## What this produces

Five files under `lib/design/`:

| File                       | Role                                                                                                                                                |
| -------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------- |
| `design_tokens.dart`       | Raw values (palette seeds) + every `ThemeExtension<T>` (spacing, radius, motion, elevation, breakpoints, shadows, glass).                           |
| `color_schemes.dart`       | Light/dark `ColorScheme.fromSeed` builders. Per-philosophy contrast level. Optional secondary/tertiary seeds.                                       |
| `typography.dart`          | `TextTheme` with display + body font separation. Type ramp per philosophy. Text-scale clamping.                                                     |
| `theme.dart`               | `AppTheme.light()` and `AppTheme.dark()` composing `ColorScheme` + `TextTheme` + every `ThemeExtension`. Per-philosophy component-theme overrides.  |
| `context_extensions.dart`  | `BuildContext` extensions for ergonomic access: `context.spacing.md`, `context.motion.standard`, `context.colors.primary`, `context.radius.lg`.     |

## Inputs

Read these before generating:

1. `.design/<feature-slug>/mobile/DESIGN_BRIEF.md` — required.
   - `aesthetic.philosophy` (named — see `references/philosophy-library.md`).
   - `aesthetic.seed_color` (hex). Optional `seed_secondary`, `seed_tertiary`.
   - `accessibility.level` (`AA` default | `AAA`).
   - `form_factors` (default `[compact, medium]`).
   - `target_locales` (drives whether `Directionality.rtl` overrides are needed).
2. `pubspec.yaml` — to confirm Flutter 3.x, detect existing `flutter_localizations`, detect any pre-existing theme code that must be honored.
3. `lib/design/` (if it already exists) — to extend rather than overwrite.

If multiple feature subfolders exist under `.design/`, ask the user which feature is current. If no brief exists, refuse and ask the user to run `flutter-design-brief` first; do not invent a philosophy or a seed.

## Outputs

Write the five files under `lib/design/`. Do not write to `.design/`.

If the project already has any of the five files, **extend** them instead of replacing. Specifically:
- Existing `ColorScheme`s — add the missing brightness, do not overwrite.
- Existing `ThemeExtension`s — extend the scale; never narrow it.
- Existing `TextTheme` — preserve font choices unless the brief explicitly changes them.

Surface every overwrite candidate to the user before writing.

## Process

1. **Read the brief.** Confirm the philosophy, seed color, accessibility level, and form factors. If any field is missing or ambiguous, stop and ask.

2. **Look up the philosophy's token deltas** in `references/philosophy-library.md`. Each philosophy declares:
   - Spacing scale (4pt vs 8pt base, multiplier curve).
   - Radius scale (sharp vs medium vs pill).
   - Motion profile (durations + curves; M3 `Easing` vs philosophy override).
   - Elevation stance (flat vs M3-default vs heavy).
   - Type ramp (display/body font families, weights, ramp ratio).
   - ColorScheme contrast level (M3 default / medium / high).
   - Density (`VisualDensity`).
   - Component overrides (e.g., Brutalist: `cardTheme.shape = RoundedRectangleBorder(borderRadius: BorderRadius.zero)`).

3. **Derive the `ColorScheme`** for both brightnesses using `ColorScheme.fromSeed(seedColor: ..., brightness: ..., contrastLevel: ...)`. Optionally pass `secondary` and `tertiary` seed colors. **Do not** invert manually.

4. **Run `audit_theme_contrast`** (MCP tool) on the derived schemes against the brief's accessibility level. If AA fails on any documented pair (`onPrimary` on `primary`, `onSurface` on `surface`, `onSurfaceVariant` on `surfaceVariant`, `onError` on `error`, `outline` on `surface`, etc.), do not write the file. Surface the failure with a recommendation:
   - Reseed with a darker/lighter brand color.
   - Bump `contrastLevel` to medium or high.
   - Override the failing role explicitly.

5. **Generate `design_tokens.dart`** from the templates at `plugins/flutter-design/templates/design_tokens.dart.template`. Substitute philosophy values for spacing, radius, motion, elevation, breakpoints, shadows.

6. **Generate `typography.dart`** from the typography template. Pull display + body fonts from the philosophy. Use `google_fonts` only if the brief opts in; otherwise document the local-fonts setup in `pubspec.yaml`.

7. **Generate `color_schemes.dart`** from the color-schemes template. Wrap the `fromSeed` calls; expose both static `light` and `dark` `ColorScheme` constants.

8. **Generate `theme.dart`** from the theme template. Compose `ThemeData.light()` / `.dark()`:
   - `useMaterial3: true`.
   - `colorScheme: AppColorSchemes.light` / `dark`.
   - `textTheme: AppTypography.textTheme`.
   - `extensions: [AppSpacing.standard, AppRadius..., AppMotion..., AppElevation..., AppBreakpoints..., AppShadows..., AppGlassTokens...]`.
   - `visualDensity` per philosophy.
   - Component themes per philosophy (`cardTheme`, `elevatedButtonTheme`, `filledButtonTheme`, `outlinedButtonTheme`, `textButtonTheme`, `iconButtonTheme`, `navigationBarTheme`, `navigationRailTheme`, `appBarTheme`, `bottomSheetTheme`, `dialogTheme`, `chipTheme`, `inputDecorationTheme`, `progressIndicatorTheme`, `sliderTheme`, `switchTheme`, `dividerTheme`, `snackBarTheme`).
   - `pageTransitionsTheme` aligned with the philosophy's motion profile.
   - `splashFactory` (`InkSparkle.splashFactory` for M3 default; `NoSplash.splashFactory` for Density-First; `InkRipple.splashFactory` for legacy).

9. **Generate `context_extensions.dart`** from the extensions template. Expose:
   - `context.spacing` → `AppSpacing`.
   - `context.radius` → `AppRadius`.
   - `context.motion` → `AppMotion`.
   - `context.elevation` → `AppElevation`.
   - `context.breakpoints` → `AppBreakpoints`.
   - `context.shadows` → `AppShadows`.
   - `context.glass` → `AppGlassTokens` (only if philosophy uses glass).
   - `context.colors` → `ColorScheme` (shorthand for `Theme.of(context).colorScheme`).
   - `context.text` → `TextTheme` (shorthand).
   - `context.isCompact / isMedium / isExpanded / isLarge` — bool helpers reading the active breakpoint from `MediaQuery`.

10. **Run `dart format`** on every generated file.

11. **Run `dart analyze`** on `lib/design/`. Resolve any error before declaring success.

12. **Report back** with: files written, philosophy applied, ColorScheme contrast audit summary, AAA gaps (if any) surfaced as warnings, any overwrites made.

## Acceptance criteria

- All five files exist under `lib/design/`.
- `dart analyze` is clean on `lib/design/`.
- `audit_theme_contrast` passes the brief's accessibility floor.
- Both `Brightness.light` and `Brightness.dark` are generated and pass the same audits.
- Every `ThemeExtension` registers a working `lerp` and `copyWith` (the templates handle this; verify the substitution did not break the pattern).
- `BuildContext` extensions resolve at runtime (the orchestrator may smoke-test by writing a one-line `assert(context.spacing.md == 12)` in a generated test; if it fails, the extensions are misregistered).
- The generated `theme.dart` is the *only* import any feature widget needs to consume the design system.

## Failure modes

- **Brief missing or ambiguous** → stop, ask. Do not invent.
- **AA contrast fails after audit** → stop, surface failing pairs with the philosophy-aware recommendation. Do not write files.
- **Existing tokens detected and would conflict** → list the conflicts, ask before overwriting.
- **`google_fonts` declared but offline** → fall back to a local font; warn but do not block.
- **Philosophy unknown** → reject. The library is closed; new philosophies are added by editing `references/philosophy-library.md`, not by improvising.
