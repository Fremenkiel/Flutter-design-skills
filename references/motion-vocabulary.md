# Motion vocabulary

How motion is named, generated, and reviewed in the flutter-design plugin. The default vocabulary is Material 3's `Easing` + `Durations`. Per-philosophy overrides live in `AppMotion` (a `ThemeExtension`). Every implicit animation must respect `MediaQuery.disableAnimations`.

## Five durations, named by intent

`AppMotion` exposes five durations. Widgets always reference them by name, never by milliseconds.

| Token       | Default (M3) | Use for                                                                       |
| ----------- | ------------ | ----------------------------------------------------------------------------- |
| `instant`   | 50 ms        | Hover state-layer fade-in, ripple. Imperceptible-but-felt.                    |
| `fast`      | 150 ms       | Icon swaps, small fades, badge pulses, chip ripples.                          |
| `standard`  | 250 ms       | Page transitions, sheet enter/exit, card morphs, hero starts.                 |
| `slow`      | 400 ms       | Emphasis transitions, hero crossfades, primary-action confirm transitions.    |
| `expressive`| 600 ms       | Onboarding, celebration moments, decorative reveals, illustrative motion.    |

Per-philosophy values shift these. Density-First runs faster (instant 30 / fast 100 / standard 160). Storytelling runs slower (instant 60 / fast 200 / standard 400 / slow 700 / expressive 1100). Calm/Spatial sits between Storytelling and M3 default with deceleration emphasis.

## Five curves, mapped to M3

`AppMotion` exposes the five M3 curves verbatim:

| Token                       | M3 source                       | Use for                                                                  |
| --------------------------- | ------------------------------- | ------------------------------------------------------------------------ |
| `curveStandard`             | `Easing.standard`               | Default for any animation when no narrative role applies.                |
| `curveEmphasized`           | `Easing.emphasized`             | Primary user-initiated transitions: page, hero, sheet, dialog.           |
| `curveEmphasizedAccelerate` | `Easing.emphasizedAccelerate`   | Exits — element leaving the viewport (sheet dismiss, dialog close).      |
| `curveEmphasizedDecelerate` | `Easing.emphasizedDecelerate`   | Entrances — element arriving (sheet open, snackbar in).                  |
| `curveLegacy`               | `Easing.legacy`                 | Backwards-compat with Material 2 widgets. Avoid; use only when forced.   |

Brutalist substitutes `Curves.linear` for `curveStandard` (no easing). Storytelling substitutes a custom spring (`SpringSimulation`-driven) for `curveEmphasized` on hero illustrations.

## Reduced motion

`MediaQuery.disableAnimations` is the OS signal. `context.motion` reads it and collapses every duration to `Duration.zero`:

```dart
extension on BuildContext {
  AppMotion get motion {
    final base = Theme.of(this).extension<AppMotion>()!;
    if (!MediaQuery.disableAnimationsOf(this)) return base;
    return base.copyWith(
      instant: Duration.zero,
      fast: Duration.zero,
      standard: Duration.zero,
      slow: Duration.zero,
      expressive: Duration.zero,
    );
  }
}
```

Curves remain unchanged so any animation that bypasses durations (rare) still has the right shape.

**Phase 5 build rule:** every `AnimatedFoo`, `Hero`, custom `AnimationController` must read `context.motion.*`, never `const Duration(milliseconds: ...)`. Phase 6 review's static audit greps for raw `Duration(milliseconds:` in `lib/` and flags every hit.

## When to use which curve / duration

A practical lookup. Always read tokens; this table is the *authoring intent*.

| Action                                | Duration   | Curve                          |
| ------------------------------------- | ---------- | ------------------------------ |
| Touch ripple on press                 | `instant`  | `curveStandard`                |
| Icon swap when state toggles          | `fast`     | `curveStandard`                |
| Chip select / deselect                | `fast`     | `curveStandard`                |
| Snackbar enter                        | `standard` | `curveEmphasizedDecelerate`    |
| Snackbar exit                         | `fast`     | `curveEmphasizedAccelerate`    |
| Modal sheet enter                     | `standard` | `curveEmphasizedDecelerate`    |
| Modal sheet exit                      | `fast`     | `curveEmphasizedAccelerate`    |
| Dialog enter                          | `standard` | `curveEmphasizedDecelerate`    |
| Page transition (push)                | `standard` | `curveEmphasized`              |
| Page transition (pop)                 | `standard` | `curveEmphasized`              |
| Hero crossfade                        | `slow`     | `curveEmphasized`              |
| FAB hide on scroll                    | `fast`     | `curveStandard`                |
| Bottom-nav indicator slide            | `fast`     | `curveStandard`                |
| Onboarding card-to-card               | `slow`     | `curveEmphasized`              |
| Illustration reveal on screen entry   | `expressive` | philosophy-dependent         |
| Loading skeleton shimmer              | `expressive` × 1.5, repeating | `curveStandard`  |
| Pull-to-refresh trigger               | `standard` | `curveStandard`                |

## Page transitions

Set globally in `theme.dart` via `pageTransitionsTheme`. The skill picks the builder per philosophy + platform:

| Philosophy           | Android transition                            | iOS transition (always)              |
| -------------------- | --------------------------------------------- | ------------------------------------ |
| Material You         | `ZoomPageTransitionsBuilder()`                | `CupertinoPageTransitionsBuilder()`  |
| Material You Expressive | `PredictiveBackPageTransitionsBuilder()`   | `CupertinoPageTransitionsBuilder()`  |
| Calm / Spatial       | `FadeForwardsPageTransitionsBuilder()`        | `CupertinoPageTransitionsBuilder()`  |
| Editorial            | `FadeForwardsPageTransitionsBuilder()`        | `CupertinoPageTransitionsBuilder()`  |
| Density-First        | `OpenUpwardsPageTransitionsBuilder()`         | `CupertinoPageTransitionsBuilder()`  |
| Brutalist            | `_NoTransitionPageTransitionsBuilder()` (custom; cuts hard) | `CupertinoPageTransitionsBuilder()` |
| Storytelling         | `SharedAxisPageTransitionsBuilder.horizontal` | `CupertinoPageTransitionsBuilder()`  |
| Tactile / Glass      | `ZoomPageTransitionsBuilder()` with reduced scale | `CupertinoPageTransitionsBuilder()` |
| Default fallback     | `ZoomPageTransitionsBuilder()`                | `CupertinoPageTransitionsBuilder()`  |

The skill registers `CupertinoPageTransitionsBuilder` on `iOS` and `macOS` always — this lets the same Material widget set feel native on iOS without forking to Cupertino widgets. (See `material-3-rules.md`.)

## Hero transitions

Hero transitions on mobile are powerful but often mis-applied. Rules:

1. **Reserve for genuine continuity** — list-item → detail page, avatar → full profile. Not for arbitrary cross-screen color matches.
2. **One hero per transition.** Multiple heroes flighting at once produce visual chaos.
3. **`flightShuttleBuilder`** for any hero where the source and destination shapes differ. Default flight is a translate-only.
4. **Shape-aware** — when source is a circle and destination is a rectangle, animate the radius. The skill exposes `radiusTween(from, to)` helpers in `context_extensions.dart` (added when at least one philosophy declares `expressive` radius).
5. **Reduced motion** — replace hero with crossfade. The skill's `Hero` wrapper handles this.

## Implicit vs explicit

| Use implicit (`AnimatedFoo`)                 | Use explicit (`AnimationController`)                              |
| -------------------------------------------- | ----------------------------------------------------------------- |
| State-driven property changes (color, size, opacity) | Multi-stage sequences (drag-then-spring-then-snap)        |
| Token swaps when philosophy switches         | Continuous gestures (drag-to-dismiss)                             |
| Text scaling animations                      | Loops (shimmers, pulses)                                          |
| Card hover / press                           | Coordinated multi-widget animations (staggered list reveal)       |

Implicit animations are easier to maintain and respect tokens by construction. Reach for explicit only when implicit can't express the timing.

## Spring physics

Storytelling and Material You Expressive use spring-physics curves. The skill exposes:

```dart
// In design_tokens.dart for philosophies that use spring:
static SpringDescription get heroSpring => const SpringDescription(
  mass: 1.0,
  stiffness: 380,
  damping: 28,
);
```

Springs do not compose with implicit animations directly. Wrap in `SpringSimulation` + `AnimationController`. The skill provides a `SpringTransition` widget in `lib/design/transitions/spring_transition.dart` when the philosophy needs it.

## Don'ts

- **Don't use `Curves.bounceOut`** unless the philosophy explicitly opts in (none currently do). Bounces feel cartoonish and clash with Material 3's restraint.
- **Don't animate color via `lerp` for theme switching** — let M3 handle theme transitions through `AnimatedTheme`.
- **Don't run animations longer than 600 ms** for routine transitions. Beyond that the user perceives lag, not motion.
- **Don't stack multiple emphasized animations** on the same screen-entry. Pick one hero; everything else uses `standard`.
- **Don't ignore `disableAnimations`.** Phase 6 fails the build if any animated widget bypasses `context.motion`.
