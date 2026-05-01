# Tool: `audit_theme_contrast`

Parses a generated `theme.dart` (or directly accepts a `ColorScheme`-shaped JSON), computes WCAG 2.1 contrast ratios for every documented `(foreground, background)` pair across both brightnesses, and reports failures.

Replaces "I eyeballed the screenshot and it looks fine" with deterministic luminance math. Runs in milliseconds; cost is trivial; reliability is ~100%.

## When the orchestrator calls it

- **Phase 4** (after `generate_theme_data` writes the five files) — to validate the generation against the brief's accessibility floor before declaring tokens complete.
- **Phase 6** (review) — as part of the static audit pass, against the on-disk theme.

## Documented pairs (audited every run)

For each brightness:

| Foreground role         | Background role            | WCAG target (body / large)               |
| ----------------------- | -------------------------- | ---------------------------------------- |
| `onPrimary`             | `primary`                  | AA: 4.5/3, AAA: 7/4.5                    |
| `onPrimaryContainer`    | `primaryContainer`         | AA: 4.5/3, AAA: 7/4.5                    |
| `onSecondary`           | `secondary`                | AA: 4.5/3, AAA: 7/4.5                    |
| `onSecondaryContainer`  | `secondaryContainer`       | AA: 4.5/3, AAA: 7/4.5                    |
| `onTertiary`            | `tertiary`                 | AA: 4.5/3, AAA: 7/4.5                    |
| `onTertiaryContainer`   | `tertiaryContainer`        | AA: 4.5/3, AAA: 7/4.5                    |
| `onSurface`             | `surface`                  | AA: 4.5/3, AAA: 7/4.5                    |
| `onSurfaceVariant`      | `surface`                  | AA: 4.5/3, AAA: 7/4.5                    |
| `onSurfaceVariant`      | `surfaceVariant`           | AA: 4.5/3, AAA: 7/4.5                    |
| `onError`               | `error`                    | AA: 4.5/3, AAA: 7/4.5                    |
| `onErrorContainer`      | `errorContainer`           | AA: 4.5/3, AAA: 7/4.5                    |
| `onInverseSurface`      | `inverseSurface`           | AA: 4.5/3, AAA: 7/4.5                    |
| `outline`               | `surface`                  | UI component contrast: 3.0 (WCAG 1.4.11) |
| `outlineVariant`        | `surface`                  | UI component contrast: 3.0 (WCAG 1.4.11) |
| `inversePrimary`        | `inverseSurface`           | UI component contrast: 3.0               |

The pair list is fixed in `lib/support/contrast_pairs.dart` to keep behavior reproducible across server versions.

## Input schema

```json
{
  "$schema": "http://json-schema.org/draft-07/schema#",
  "type": "object",
  "required": ["target", "level"],
  "additionalProperties": false,
  "properties": {
    "target": {
      "oneOf": [
        {
          "type": "object",
          "required": ["theme_path"],
          "properties": {
            "theme_path": {
              "type": "string",
              "description": "Path to theme.dart. The tool parses ThemeData.light() / dark() bodies via the analyzer to extract the ColorScheme reference, then resolves it from color_schemes.dart in the same directory."
            }
          }
        },
        {
          "type": "object",
          "required": ["light", "dark"],
          "properties": {
            "light": { "$ref": "#/definitions/colorScheme" },
            "dark":  { "$ref": "#/definitions/colorScheme" }
          }
        }
      ]
    },
    "level": {
      "type": "string",
      "enum": ["AA", "AAA"],
      "default": "AA",
      "description": "Hard floor for fail/pass. Mismatches against the higher level are returned as warnings, not failures."
    },
    "fail_on_warnings": {
      "type": "boolean",
      "default": false,
      "description": "When true, any AAA gap (when level=AA) flips status to failed. Useful for CI gates aimed at AAA."
    },
    "include_high_contrast_variants": {
      "type": "boolean",
      "default": true,
      "description": "Also audit lightHighContrast and darkHighContrast schemes."
    }
  },
  "definitions": {
    "colorScheme": {
      "type": "object",
      "additionalProperties": { "type": "string", "pattern": "^#[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?$" },
      "description": "Map of role name → hex color. All roles documented above must be present."
    }
  }
}
```

## Output schema

```json
{
  "type": "object",
  "required": ["status", "level", "results"],
  "properties": {
    "status": { "type": "string", "enum": ["pass", "warn", "fail"] },
    "level": { "type": "string", "enum": ["AA", "AAA"] },
    "results": {
      "type": "array",
      "items": {
        "type": "object",
        "required": ["brightness", "foreground", "background", "ratio", "expected_body", "expected_large", "passes_body", "passes_large"],
        "properties": {
          "brightness": { "type": "string", "enum": ["light", "dark", "lightHighContrast", "darkHighContrast"] },
          "foreground": { "type": "string" },
          "foreground_hex": { "type": "string" },
          "background": { "type": "string" },
          "background_hex": { "type": "string" },
          "ratio": { "type": "number", "description": "WCAG 2.1 luminance ratio, e.g. 4.62" },
          "expected_body": { "type": "number" },
          "expected_large": { "type": "number" },
          "passes_body": { "type": "boolean" },
          "passes_large": { "type": "boolean" },
          "severity": { "type": "string", "enum": ["pass", "warn", "fail"] }
        }
      }
    },
    "summary": {
      "type": "object",
      "properties": {
        "pass": { "type": "integer" },
        "warn": { "type": "integer" },
        "fail": { "type": "integer" }
      }
    },
    "recommendations": {
      "type": "array",
      "items": { "type": "string" },
      "description": "Specific, actionable suggestions for failing pairs (e.g. 'Bump contrastLevel from 0.0 to 0.5 to clear onSurfaceVariant on surface')."
    }
  }
}
```

## Pseudo-code (Dart)

```dart
import 'package:dart_mcp_server/dart_mcp_server.dart';
import 'package:material_color_utilities/material_color_utilities.dart';

import '../support/contrast_math.dart';
import '../support/contrast_pairs.dart';
import '../support/theme_dart_parser.dart';

class AuditThemeContrastTool extends McpTool {
  @override
  String get name => 'audit_theme_contrast';

  @override
  Future<McpToolResult> call(Map<String, dynamic> input) async {
    // 1. Resolve target → two (or four) ColorScheme maps.
    final schemes = await resolveTarget(input['target']);

    // 2. Iterate documented pairs × brightnesses.
    final level = input['level'] as String? ?? 'AA';
    final failOnWarnings = input['fail_on_warnings'] as bool? ?? false;

    final results = <ContrastResult>[];
    for (final brightness in schemes.keys) {
      final scheme = schemes[brightness]!;
      for (final pair in ContrastPairs.documented) {
        final fg = scheme[pair.foreground]!;
        final bg = scheme[pair.background]!;
        final ratio = ContrastMath.ratio(fg, bg);
        results.add(ContrastResult(
          brightness: brightness,
          foreground: pair.foreground,
          foregroundHex: fg.toHex(),
          background: pair.background,
          backgroundHex: bg.toHex(),
          ratio: ratio,
          expectedBody: pair.expectedBody(level),
          expectedLarge: pair.expectedLarge(level),
        ));
      }
    }

    // 3. Aggregate status.
    final summary = summarize(results, level, failOnWarnings);

    // 4. Generate recommendations for failures.
    final recommendations = recommend(results, schemes);

    return McpToolResult.success({
      'status': summary.status,
      'level': level,
      'results': results.map((r) => r.toJson()).toList(),
      'summary': summary.counts,
      'recommendations': recommendations,
    });
  }
}
```

`ContrastMath.ratio` implements WCAG 2.1's relative luminance and ratio formulas:

```dart
double relativeLuminance(Color c) {
  double channel(int v) {
    final s = v / 255.0;
    return s <= 0.03928 ? s / 12.92 : pow((s + 0.055) / 1.055, 2.4) as double;
  }
  return 0.2126 * channel(c.red) + 0.7152 * channel(c.green) + 0.0722 * channel(c.blue);
}

double ratio(Color a, Color b) {
  final la = relativeLuminance(a);
  final lb = relativeLuminance(b);
  final lighter = max(la, lb);
  final darker = min(la, lb);
  return (lighter + 0.05) / (darker + 0.05);
}
```

## Failure modes

| Cause                                                         | `status`  | What the response contains                                                                                |
| ------------------------------------------------------------- | --------- | --------------------------------------------------------------------------------------------------------- |
| All pairs at level pass                                       | `pass`    | Empty `recommendations`                                                                                   |
| All pairs at requested level pass; one or more AAA gaps       | `warn`    | `recommendations` lists the AAA gaps with delta needed                                                     |
| One or more pairs fail at requested level                     | `fail`    | `recommendations` lists each failure + suggested fix (reseed, bump contrastLevel, override role)           |
| `theme.dart` cannot be parsed (analyzer error)                | `fail`    | `recommendations: ["Could not parse theme.dart: <analyzer message>. Pass `target.light/dark` directly."]` |
| Required role missing from input                              | `fail`    | `errors: ["Required role 'onSurfaceVariant' missing from light scheme"]`                                  |

## Recommendation engine

For each failed pair the tool emits one of:

- **`Reseed`** — when the failure happens across many pairs of the same role family (e.g., every primary-related pair under-contrasts), suggest a darker / lighter brand seed by HCT tone steps.
- **`Bump contrastLevel`** — when the failure margin is small (< 0.3 ratio), suggest raising `contrastLevel` from 0.0 → 0.5 → 1.0.
- **`Override role`** — when the failure is isolated to one pair, suggest a `.copyWith` override on the dark/light scheme.
- **`Use container variant`** — when text-on-color fails but text-on-container would pass (common for low-saturation tertiaries).

Recommendations are concrete: file/line, role name, target ratio, suggested hex.

## Example call

Request:

```json
{
  "name": "audit_theme_contrast",
  "arguments": {
    "target": { "theme_path": "lib/design/theme.dart" },
    "level": "AA",
    "include_high_contrast_variants": true
  }
}
```

Response (truncated):

```json
{
  "status": "warn",
  "level": "AA",
  "summary": { "pass": 58, "warn": 2, "fail": 0 },
  "results": [
    { "brightness": "light", "foreground": "onPrimary", "background": "primary", "foreground_hex": "#FFFFFF", "background_hex": "#5C7A8A", "ratio": 4.81, "expected_body": 4.5, "expected_large": 3.0, "passes_body": true, "passes_large": true, "severity": "pass" },
    { "brightness": "dark",  "foreground": "outline",  "background": "surface", "foreground_hex": "#5F6B73", "background_hex": "#0F1417", "ratio": 3.71, "expected_body": 4.5, "expected_large": 3.0, "passes_body": false, "passes_large": true, "severity": "warn" }
  ],
  "recommendations": [
    "outline on surface (dark) ratio 3.71 fails AA body (4.5). For UI-component contrast (3.0) it passes; outline is rendered as a border, so this is acceptable per WCAG 1.4.11. No action required unless brief.accessibility.level == AAA."
  ]
}
```
