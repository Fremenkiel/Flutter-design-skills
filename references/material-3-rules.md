# Material 3 rules (mobile)

The non-negotiable Material 3 rules every phase of `flutter-design-flow` enforces. Imported by every SKILL.md that touches design system code.

## Color

### Use `ColorScheme.fromSeed` — not hand-rolled color sets

```dart
// ✓ Idiomatic M3.
final scheme = ColorScheme.fromSeed(
  seedColor: brandSeed,
  brightness: Brightness.light,
  contrastLevel: 0.0, // -1.0..1.0
);

// ✗ Throws away M3's tonal palette derivation.
final scheme = ColorScheme.light().copyWith(
  primary: Color(0xFF1A73E8),
  onPrimary: Color(0xFFFFFFFF),
  // ...
);
```

`fromSeed` derives the entire 30+ role palette via the HCT color space. Hand-rolling produces inconsistent tones that look fine on the seed pair and break on the variants.

### Use semantic roles, never raw hex, in widget code

```dart
// ✓ Reads from theme; switches with brightness automatically.
Container(color: context.colors.surfaceContainerHigh)

// ✗ Will not switch in dark mode and bypasses dynamic color.
Container(color: const Color(0xFFF5F5F5))
```

The thirty-plus roles (`surface`, `surfaceContainer`, `surfaceContainerLow`, `surfaceContainerHigh`, `surfaceContainerHighest`, `primary`, `primaryContainer`, `onPrimary`, `onPrimaryContainer`, `secondary`, `secondaryContainer`, …, `outline`, `outlineVariant`) cover every case. If you can't express a need with them, the need is wrong — promote it to a `ThemeExtension` semantic.

### Dynamic color (Android 12+)

When the project's brief opts in (`color.dynamic_color: true`), wrap `MaterialApp` with `DynamicColorBuilder`:

```dart
DynamicColorBuilder(
  builder: (lightDynamic, darkDynamic) {
    final lightScheme = lightDynamic?.harmonized() ?? AppColorSchemes.light;
    final darkScheme = darkDynamic?.harmonized() ?? AppColorSchemes.dark;
    return MaterialApp(theme: AppTheme.from(lightScheme), darkTheme: AppTheme.from(darkScheme));
  },
);
```

The brand seed becomes the *fallback* for non-dynamic-capable platforms. iOS and pre-Android-12 always get the brand-derived scheme.

## Type

The M3 type scale is fifteen roles in five categories: display / headline / title / body / label, each in large / medium / small. Every role has a defined size, weight, tracking, and line-height. Generated `typography.dart` follows this exactly; do not invent new roles.

| When to use         | Role                              |
| ------------------- | --------------------------------- |
| Hero number, splash | `displayLarge` / `displayMedium`  |
| Screen title (rare) | `headlineLarge` / `headlineMedium`|
| Section head        | `titleLarge`                      |
| Card head, dialog title | `titleMedium`                 |
| List item title     | `titleSmall`                      |
| Body copy           | `bodyLarge` / `bodyMedium`        |
| Caption, metadata   | `bodySmall`                       |
| Button label        | `labelLarge`                      |
| Tab, chip label     | `labelMedium`                     |
| Tiny label          | `labelSmall`                      |

Never set `fontSize:` directly on a `Text` widget for chrome. The exception is content (e.g., a user-set heading size) — those need fluid type respect anyway.

## Components

### Use the M3 widget; don't reinvent

`FilledButton`, `FilledButton.tonal`, `ElevatedButton`, `OutlinedButton`, `TextButton`, `IconButton`, `SegmentedButton`, `Chip` family, `NavigationBar`, `NavigationRail`, `Drawer`, `BottomSheet`, `DialogTheme`, `Card`, `Badge`, `Switch`, `Checkbox`, `Radio`, `Slider`, `ProgressIndicator`, `Snackbar`, `BottomAppBar`, `SearchBar`, `MenuAnchor`, `ListTile` cover 95% of UI.

The remaining 5% — custom hero, custom illustration, custom shader — go in `lib/features/<x>/widgets/` and consume tokens. They never bypass `ThemeData`.

### Button hierarchy (per M3 spec)

| Use | Widget |
| --- | ------ |
| Highest emphasis | `FilledButton` |
| High emphasis | `FilledButton.tonal` |
| Medium emphasis | `ElevatedButton` (when surface needs to lift) or `OutlinedButton` |
| Low emphasis | `TextButton` |
| Icon-only | `IconButton.filled` / `IconButton.filledTonal` / `IconButton.outlined` / `IconButton` |

One filled button per screen unless the screen has truly two equal primary actions.

### Touch targets

48dp minimum. Use `MaterialTapTargetSize.padded` to enforce automatically:

```dart
IconButton(
  onPressed: ...,
  icon: const Icon(Icons.close),
  // padded brings the tap area to 48x48 even if the icon is smaller.
  // The skill's theme template sets this default; override only with explicit reason.
)
```

Lists: rows tappable in entirety, not just the trailing chevron. `ListTile` handles this for free.

### Shape

M3 components have a *shape system* — small / medium / large / extra-large / full. Generated tokens map to it:

| M3 shape         | `AppRadius` token |
| ---------------- | ----------------- |
| extra-small      | `xs`              |
| small            | `sm`              |
| medium           | `md`              |
| large            | `lg`              |
| extra-large      | `xl`              |
| full (pill)      | `full`            |

The component theme overrides registered in `theme.dart` map widgets to the right tier. Don't set `RoundedRectangleBorder` ad-hoc — read from `context.radius.*`.

## Motion

M3 publishes `Easing.standard`, `Easing.emphasized`, `Easing.emphasizedAccelerate`, `Easing.emphasizedDecelerate`, `Easing.legacy`. Use them. See `motion-vocabulary.md` for which to use when.

```dart
// ✓ Idiomatic M3 implicit animation.
AnimatedContainer(
  duration: context.motion.standard,
  curve: context.motion.curveStandard,
  ...
)

// ✗ Magic numbers; not philosophy-aware.
AnimatedContainer(
  duration: const Duration(milliseconds: 250),
  curve: Curves.easeInOut,
  ...
)
```

## Elevation

M3 prefers **tonal elevation** (`surfaceTint` over surface) to shadows. The five surface roles (`surfaceContainerLowest` through `surfaceContainerHighest`) map to elevation levels 0–5.

Shadow stays an option for philosophies that want it (Tactile/Glass, Brutalist), via `AppShadows`. Default philosophies write `AppShadows.flat` and rely on tonal alone.

```dart
// ✓ Tonal elevation — chooses the right tinted surface for the level.
Material(
  type: MaterialType.canvas,
  color: context.colors.surfaceContainerHigh,
  elevation: context.elevation.level3,
  child: ...,
)

// ✗ Hard-coded shadow that won't adapt to dark mode or philosophy.
Container(
  decoration: BoxDecoration(
    boxShadow: const [BoxShadow(blurRadius: 8, color: Color(0x1A000000))],
  ),
  child: ...,
)
```

## Layout — window size classes

M3 defines four classes; they match `AppBreakpoints`:

| Class      | Width range  | Form factor                                  |
| ---------- | ------------ | -------------------------------------------- |
| compact    | 0–599 dp     | phone portrait                               |
| medium     | 600–839 dp   | phone landscape, small foldable, small tablet |
| expanded   | 840–1199 dp  | tablet, foldable unfolded                    |
| large      | 1200+ dp     | desktop                                      |

Phase 5 generates an adaptive shell only for breakpoints declared in the brief. Default `[compact, medium]`. Foldable handling reads `MediaQueryData.displayFeatures` to detect a hinge and split content with `TwoPane`-style layouts when present.

## Splash & state layers

M3 uses tinted state layers for hover / focus / pressed / dragged. `InkWell` and built-in M3 widgets handle this for free; the theme's `splashFactory` controls feel:

| Philosophy              | `splashFactory`                  |
| ----------------------- | -------------------------------- |
| M3 default              | `InkSparkle.splashFactory`       |
| Calm / Spatial, Editorial | `InkRipple.splashFactory`      |
| Density-First, Brutalist | `NoSplash.splashFactory`        |
| Tactile / Glass         | `InkRipple.splashFactory` over a translucent state-layer |

## Accessibility (M3-specific)

- **Min touch target 48dp** — enforced by `audit_touch_targets`.
- **Focus indicators** — every focusable widget shows a 2dp focus ring colored from `colorScheme.primary`. M3 components do this automatically; custom widgets must wrap in `Focus` + `FocusableActionDetector`.
- **Semantic labels** — every icon-only widget needs `Semantics(label: …)` or a `Tooltip` (which provides one). Phase 6 review checks via the widget tree.
- **Live regions** — error states announced via `AnnotatedRegion<SystemUiOverlayStyle>` is for system chrome; for content updates use `Semantics(liveRegion: true)`.

## Don'ts

- **Don't `useMaterial3: false`.** Phase 4 always generates with M3. If a brief truly demands legacy Material 2, this skill refuses and points to a separate workflow.
- **Don't import `package:flutter/cupertino.dart`** for primary chrome on a Material 3 app. Use `Theme.of(context).platform` to swap *interactions* (e.g., `CupertinoPageRoute` on iOS) but never the *components*. Phase 5 wires `CupertinoPageTransitionsBuilder` via `pageTransitionsTheme` to feel native without forking the widget set.
- **Don't override more than 5–8 component themes.** If a philosophy demands more, the wrong philosophy was chosen.
- **Don't bypass `ThemeData.extensions`.** Every custom token must register; widgets read via `context.*`. Reading raw constants is a smell.
