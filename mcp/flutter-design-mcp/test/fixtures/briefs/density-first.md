# Design Brief: Sample Trader

**Feature slug:** `trader`
**Created:** 2026-05-01
**Status:** Draft
**Owner:** sample

## Aesthetic direction

- **Philosophy:** `Density-First` — see `references/philosophy-library.md`.
- **Tone:** fast, terse
- **Reference apps:** Robinhood, Bloomberg
- **Anti-references:** Headspace, Calm
- **Brand seed color:** `#0F1B2A`
- **Optional secondary seed:** `#1A4FBC`
- **Optional tertiary seed:** `null`
- **Philosophy overrides:** density.visual: compact (already compact; tightened further for tablet)
- **Dynamic color (Android 12+):** false

## Engineering choices

- **State management:** `bloc` — one of `riverpod` (default) | `bloc` | `provider` | `change_notifier`.
- **Routing:** `go_router` (always).
- **Localization:** on (always). Locales: `en, de`.
- **Data source:** `http_stub` — one of `fixtures` | `http_stub` | `drift` | `none`.
- **HTTP client:** `package:http` with `MockInterceptor` (when `data_source = http_stub`).
- **Form factors:** `compact, medium, expanded` — non-empty subset of `[compact, medium, expanded, large]`.
- **Adaptive shell:** `nav-rail`.

## Accessibility

- **Level:** `AAA` — `AA` (default) or `AAA`.
- **Touch target minimum:** `44` dp (default 48).
- **Reduced motion:** always honored.
- **High contrast:** always generated; switched at runtime via `MediaQuery.highContrastOf`.
- **Per-screen waivers:**

  ```yaml
  - screen: lib/features/trader/widgets/tick_dot.dart
    rule: touch_target_minimum
    reason: decorative dot, not tappable
    mitigation: parent row provides 48dp tap zone
  ```
