# Accessibility levels

The brief picks one of `AA` (default) or `AAA`. Optional per-screen waivers with written justification are allowed. The level parameterizes the audits; nothing else.

## Level definitions

### AA (default, hard floor)

Every Phase 5 build must clear these. Phase 4 token generation also clears them — `audit_theme_contrast` fails the build if any documented `(foreground, background)` pair drops below.

| Domain          | Rule                                                                                  |
| --------------- | ------------------------------------------------------------------------------------- |
| Color contrast  | Body text ≥ 4.5:1; large text (≥18pt or ≥14pt bold) ≥ 3.0:1. UI components ≥ 3.0:1.   |
| Touch targets   | ≥ 48 dp on every interactive element (`MaterialTapTargetSize.padded` enforces).      |
| Focus indicator | Visible on every focusable widget. Stroke ≥ 2dp, contrast ≥ 3:1 against the surface.  |
| Semantics       | Icon-only controls have a `Semantics(label:…)` or `Tooltip`.                          |
| Text scaling    | UI must remain functional at 100% and 200% `MediaQuery.textScaler`.                   |
| Reduced motion  | All implicit animations collapse to `Duration.zero` when `MediaQuery.disableAnimations` is true (handled in `context.motion`). |
| Color alone     | No state or information is conveyed by color alone. Use icon + color, label + color.  |
| Forms           | Every input has an associated label. Errors announced via `Semantics(liveRegion:true)`. |
| Keyboard nav    | Every interaction reachable via keyboard or external switch. Focus order matches reading order. |

### AAA (opt-in)

Adds the following on top of AA. Some are blocking, some are warnings — Phase 4 surfaces unmet AAA targets as warnings even on AA briefs so the team can opt in incrementally.

| Domain          | Rule                                                                                  |
| --------------- | ------------------------------------------------------------------------------------- |
| Color contrast  | Body text ≥ 7:1; large text ≥ 4.5:1. (UI components stay 3:1 — WCAG 1.4.11 cap.)      |
| Touch targets   | ≥ 56 dp recommended for primary actions; ≥ 48 dp baseline still applies.              |
| Text scaling    | Functional at 200% AND no horizontal scrolling on compact form factor.                |
| Animation       | Each animation has a static fallback that conveys the same information.               |
| Audio / video   | Captions provided. Transcripts available.                                             |
| Headings        | Logical heading order (h1 → h2 → h3). The skill enforces via `Semantics(header: true)` placement and rejects skips. |
| Reading level   | Plain language; the skill flags content above grade-9 reading level (warning only).   |
| Reading aids    | High-contrast theme variant generated and selectable. (`audit_theme_contrast` always emits the high-contrast variants.) |

## Per-screen waivers

When a screen genuinely cannot meet a level, the brief may declare a waiver:

```yaml
# DESIGN_BRIEF.md frontmatter / accessibility section
accessibility:
  level: AAA
  waivers:
    - screen: lib/features/journal/widgets/timeline_chart.dart
      rule: color_alone
      reason: >
        Charted line series are distinguished by color and shape (stroke pattern + endpoint marker)
        but the legend uses color as the primary key. Adding redundant text labels to every series
        would crowd the chart. Mitigation: a "describe chart" Semantics summary read aloud on focus.
      mitigation: lib/features/journal/widgets/timeline_chart_semantics.dart
```

Waivers must include `screen`, `rule`, `reason`, `mitigation`. Phase 6 review surfaces every waiver in `DESIGN_REVIEW.md` with their justification, so the team revisits them deliberately.

The audit MCP tools accept the waivers list and skip-then-log instead of failing.

## Per-phase enforcement table

Read row × column.

|                              | Phase 4 (tokens)                                                                  | Phase 5 (build)                                                                                | Phase 6 (review)                                                                                                       |
| ---------------------------- | --------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------- |
| Color contrast               | `audit_theme_contrast` — AA blocks; AAA gaps as warnings.                         | Components inherit; widgets only stamp `ThemeExtension` colors. No raw hex permitted.          | `audit_theme_contrast` re-run on theme.dart in repo state. Captured screenshots cross-checked at light + dark.         |
| Touch targets                | n/a                                                                               | `IconButton.styleFrom(minimumSize: const Size(48,48))` registered in theme. Custom GestureDetectors must wrap in `SizedBox`. | `audit_touch_targets` AST-walks `lib/`. Failures block must-fix.                                                       |
| Focus indicators             | n/a                                                                               | M3 widgets get this for free. Custom widgets wrap in `Focus`+`FocusableActionDetector`.        | Integration test walks every focusable, captures focus-ring screenshots, verifies visibility.                          |
| Semantics                    | n/a                                                                               | Every icon-only `IconButton`, `Icon` inside `GestureDetector`, custom tap zone has a label.    | `get_widget_tree` (dart MCP) inspects each rendered screen's tree; flags missing labels on tappables.                  |
| Text scaling                 | `AppTypography.clampScaler` clamps to 0.85–2.0 by default.                        | `MaterialApp.builder` wraps `MediaQuery` to apply the clamp.                                   | Integration test runs each screen at 100%, 130%, 200% — captures all three; verifies no overflow.                       |
| Reduced motion               | `AppMotion` durations cleared to `Duration.zero` when `MediaQuery.disableAnimations`. (Handled in `context.motion` getter.) | Every implicit animation reads `context.motion.*`, never raw durations. | Integration test runs once with reduced-motion enabled; verifies no animations played, no missed transitions.          |
| Color alone                  | n/a                                                                               | Every state-color use must be paired with an icon, label, or shape. The skill's review checklist enforces. | Static review of widget tree for state-bearing widgets that only differ by color. LLM judgment + manual screenshot.    |
| Form labels                  | n/a                                                                               | `InputDecoration(labelText: ...)` mandatory on every field. `Semantics(textField: true)` for custom fields. | LLM scans every form screen; flags fields without labels.                                                              |
| Keyboard nav                 | n/a                                                                               | Use `FocusTraversalGroup` for non-default order. Test with hardware keyboard.                  | Integration test simulates keyboard tab traversal on every screen; verifies focus order matches IA flow.               |
| High-contrast variants       | `lightHighContrast` and `darkHighContrast` always generated by `color_schemes.dart`. | `MediaQuery.highContrastOf(context)` switches scheme via `AppColorSchemes.resolve`.            | Integration test runs once with high-contrast enabled; captures screenshots; cross-checks against AA AAA pairs.        |

## Audit MCP tool inputs

Both `audit_theme_contrast` and `audit_touch_targets` accept the brief's accessibility settings:

```jsonc
{
  "level": "AA",                  // or "AAA"
  "waivers": [
    {
      "path": "lib/features/journal/widgets/timeline_chart.dart",
      "reason": "Charted series differentiated by stroke pattern; semantic summary in sibling file."
    }
  ]
}
```

The orchestrator passes these in automatically based on the brief.

## Common audit recommendations

When `audit_theme_contrast` reports a near-miss, the skill prefers fixes in this order:

1. **Bump M3 `contrastLevel`** from 0.0 to 0.5 (or to 1.0). Minimal change, lifts the entire palette.
2. **Reseed** the brand color toward higher chroma + lower lightness for primary, or away for secondary. The HCT tone delta is reported.
3. **Override the failing role** with `.copyWith` after `fromSeed`. Last resort — narrows the philosophy's design freedom.

When `audit_touch_targets` reports a small target:

1. **Remove the `SizedBox`** wrapping the tappable.
2. **Set `tapTargetSize: MaterialTapTargetSize.padded`** in the button's style.
3. **Wrap in `SizedBox(width: 48, height: 48)`** (or pass via theme).
4. **Justify with a waiver** (last resort — only for verifiably non-tappable visuals miscategorized as tappable).

## When AA is not enough

Government, healthcare, finance, and accessibility-led products typically target AAA. The brief should declare it; the philosophy library notes which philosophies pair with AAA cleanly:

- AAA-friendly: Dieter Rams, Swiss / International, Scandinavian, Material You, Density-First.
- AAA-with-effort: Material You Expressive, Calm / Spatial, Editorial, Tactile / Glass.
- AAA-incompatible by default: Japanese Minimalism (negative `contrast_level` is the philosophy). The brief must override the philosophy's `contrast_level` to 0.0 or higher.

The orchestrator surfaces AAA + Japanese Minimalism as a hard conflict and asks for resolution before generating.
