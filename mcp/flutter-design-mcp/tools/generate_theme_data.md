# Tool: `generate_theme_data`

Generates the five-file Material 3 token system for a Flutter project from a design brief. Deterministic, idempotent, philosophy-aware.

Replaces ad-hoc LLM token generation with a pure-function transform: same brief → same files, every time.

## When the orchestrator calls it

Phase 4 of `flutter-design-flow`. The `flutter-design-tokens` skill calls this tool *first*, then runs `audit_theme_contrast` against the output. If contrast passes, the files are written; if not, the orchestrator surfaces the failures and the generator is re-run with adjusted inputs.

## Input schema

```json
{
  "$schema": "http://json-schema.org/draft-07/schema#",
  "type": "object",
  "required": ["brief_path", "output_dir"],
  "additionalProperties": false,
  "properties": {
    "brief_path": {
      "type": "string",
      "description": "Path to DESIGN_BRIEF.md, relative to the workspace root. Typically `.design/<feature-slug>/mobile/DESIGN_BRIEF.md`."
    },
    "output_dir": {
      "type": "string",
      "description": "Directory to write the five generated files. Defaults to `lib/design/`. Created if missing."
    },
    "overwrite_policy": {
      "type": "string",
      "enum": ["fail", "extend", "force"],
      "default": "extend",
      "description": "`fail` aborts if any of the five files exist. `extend` merges with existing files (preserves any hand-edited ThemeExtensions, adds missing brightnesses to ColorSchemes, never narrows scales). `force` overwrites. The orchestrator defaults to `extend`."
    },
    "philosophy_override": {
      "type": "string",
      "description": "Optional. If provided, overrides the brief's `aesthetic.philosophy` field. Use with care — the orchestrator never sets this; it is for humans inspecting the tool directly."
    },
    "dry_run": {
      "type": "boolean",
      "default": false,
      "description": "When true, returns the would-be file contents in the response payload without writing to disk."
    }
  }
}
```

## Output schema

```json
{
  "$schema": "http://json-schema.org/draft-07/schema#",
  "type": "object",
  "required": ["status", "philosophy_applied", "files"],
  "properties": {
    "status": { "type": "string", "enum": ["ok", "skipped", "failed"] },
    "philosophy_applied": { "type": "string" },
    "seed_color": { "type": "string", "description": "Hex string actually used, e.g. `#1A73E8`." },
    "contrast_level": { "type": "number", "description": "M3 contrastLevel passed to ColorScheme.fromSeed (-1.0..1.0)." },
    "files": {
      "type": "array",
      "items": {
        "type": "object",
        "required": ["path", "action", "bytes"],
        "properties": {
          "path": { "type": "string" },
          "action": { "type": "string", "enum": ["created", "extended", "unchanged", "would_create", "would_extend"] },
          "bytes": { "type": "integer" },
          "preview": { "type": "string", "description": "Present only when dry_run=true." }
        }
      }
    },
    "warnings": {
      "type": "array",
      "items": { "type": "string" },
      "description": "Non-fatal issues. AAA contrast misses go here when accessibility level is AA. Missing optional fields go here."
    },
    "errors": {
      "type": "array",
      "items": { "type": "string" },
      "description": "Present only when status=failed."
    }
  }
}
```

## Pseudo-code (Dart)

```dart
import 'dart:io';
import 'package:dart_mcp_server/dart_mcp_server.dart';
import 'package:material_color_utilities/material_color_utilities.dart';

import '../support/brief_parser.dart';
import '../support/philosophy_library.dart';

class GenerateThemeDataTool extends McpTool {
  @override
  String get name => 'generate_theme_data';

  @override
  String get description =>
      'Generate the five-file Material 3 token system for a Flutter project from a DESIGN_BRIEF.md.';

  @override
  Future<McpToolResult> call(Map<String, dynamic> input) async {
    // 1. Parse brief — frontmatter + structured sections.
    final brief = await BriefParser.parse(input['brief_path'] as String);

    // 2. Look up philosophy in the library.
    final philosophy = PhilosophyLibrary.resolve(
      input['philosophy_override'] as String? ?? brief.aestheticPhilosophy,
    );

    // 3. Compute token values from philosophy + brief.
    final tokens = TokenSpec(
      seedHex: brief.seedColor,
      seedSecondaryHex: brief.seedSecondary,
      seedTertiaryHex: brief.seedTertiary,
      contrastLevel: philosophy.contrastLevelForAccessibility(brief.accessibilityLevel),
      spacing: philosophy.spacingScale,
      radius: philosophy.radiusScale,
      motion: philosophy.motionProfile,
      elevation: philosophy.elevationProfile,
      typography: philosophy.typeRamp,
      density: philosophy.density,
      shadows: philosophy.shadowStance,
      glass: philosophy.glassStance,
      visualDensity: philosophy.visualDensity,
      splashFactory: philosophy.splashFactory,
      pageTransitions: philosophy.pageTransitions,
      navBarHeight: philosophy.navBarHeight,
      navLabelBehavior: philosophy.navLabelBehavior,
      buttonRadius: philosophy.buttonRadius,
      buttonMinHeight: philosophy.buttonMinHeight,
      appBarCenterTitle: philosophy.appBarCenterTitle,
      googleFontsImport: philosophy.usesGoogleFonts,
    );

    // 4. Render the five files from templates.
    final outputs = TemplateRenderer(tokens).renderAll();

    // 5. Resolve overwrite policy and write (or build dry-run preview).
    final outputDir = (input['output_dir'] as String?) ?? 'lib/design';
    final policy = input['overwrite_policy'] ?? 'extend';
    final dryRun = (input['dry_run'] as bool?) ?? false;

    final fileResults = <FileResult>[];
    for (final entry in outputs.entries) {
      final path = '$outputDir/${entry.key}';
      final action = await applyPolicy(path, entry.value, policy, dryRun);
      fileResults.add(FileResult(path: path, action: action, bytes: entry.value.length));
    }

    // 6. Format every Dart file in-place via `dart format`.
    if (!dryRun) {
      await Process.run('dart', ['format', outputDir]);
    }

    // 7. Return result.
    return McpToolResult.success({
      'status': 'ok',
      'philosophy_applied': philosophy.name,
      'seed_color': brief.seedColor,
      'contrast_level': tokens.contrastLevel,
      'files': fileResults.map((f) => f.toJson()).toList(),
      'warnings': collectWarnings(brief, philosophy),
    });
  }
}
```

The five files generated are:

1. `design_tokens.dart` — raw values + every `ThemeExtension`.
2. `color_schemes.dart` — `ColorScheme.fromSeed` for light/dark + high-contrast variants.
3. `typography.dart` — `TextTheme` + text-scale clamping.
4. `theme.dart` — composes everything into `ThemeData.light()` / `.dark()`.
5. `context_extensions.dart` — `BuildContext` ergonomic accessors.

Templates live at `plugins/flutter-design/templates/*.template`.

## Failure modes

| Cause                                                         | `status`      | What the response contains                                                                    |
| ------------------------------------------------------------- | ------------- | --------------------------------------------------------------------------------------------- |
| `brief_path` does not exist                                   | `failed`      | `errors: ["Brief not found at <path>"]`                                                       |
| Brief is missing required fields (philosophy, seed_color)     | `failed`      | `errors: ["Missing required field: aesthetic.philosophy"]`                                    |
| Philosophy name unknown                                       | `failed`      | `errors: ["Unknown philosophy 'X'. Known: [list]"]`                                           |
| `overwrite_policy=fail` and any output exists                 | `skipped`     | `errors: ["File <path> exists; pass overwrite_policy=extend or force"]`                       |
| Seed color invalid hex                                        | `failed`      | `errors: ["Invalid seed color '<value>'; expected hex like #1A73E8"]`                         |
| Optional secondary/tertiary seed invalid                      | `ok`          | `warnings: ["Ignoring invalid seed_secondary; M3 will derive secondary from brand seed"]`     |
| Brief requests `google_fonts` but `pubspec.yaml` lacks it     | `ok`          | `warnings: ["Add google_fonts to pubspec.yaml or set use_google_fonts=false in brief"]`       |

The tool **never** writes a partial output set: either all five files are produced (or extended), or none are.

## Determinism

- The same brief, with the same philosophy library version, produces byte-identical output.
- `dart format` is invoked at the end so whitespace cannot drift between runs.
- Random number generators are not used.
- Time-of-day is not embedded in the output.

## Example call

Request:

```json
{
  "name": "generate_theme_data",
  "arguments": {
    "brief_path": ".design/journal/mobile/DESIGN_BRIEF.md",
    "output_dir": "lib/design",
    "overwrite_policy": "extend"
  }
}
```

Response:

```json
{
  "status": "ok",
  "philosophy_applied": "Calm/Spatial",
  "seed_color": "#5C7A8A",
  "contrast_level": 0.0,
  "files": [
    { "path": "lib/design/design_tokens.dart",      "action": "created", "bytes": 8412 },
    { "path": "lib/design/color_schemes.dart",      "action": "created", "bytes": 1820 },
    { "path": "lib/design/typography.dart",         "action": "created", "bytes": 3104 },
    { "path": "lib/design/theme.dart",              "action": "created", "bytes": 6918 },
    { "path": "lib/design/context_extensions.dart", "action": "created", "bytes": 2440 }
  ],
  "warnings": [
    "AAA contrast not met for outline on surface (3.7:1, AAA target 4.5:1). AA passes."
  ]
}
```
