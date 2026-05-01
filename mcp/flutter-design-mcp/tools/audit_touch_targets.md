# Tool: `audit_touch_targets`

Static-analyzes Flutter widget source files to find tappable elements that don't meet the project's minimum touch-target size. Walks the AST via `package:analyzer`; never executes code. Catches the kind of regression that's easy to miss in a 60-screen review.

Replaces "Claude scans the diff and hopefully spots small tap zones" with a deterministic AST-walking pass.

## When the orchestrator calls it

Phase 6 review, as part of the static audit pass. Run after `generate_theme_data` and `audit_theme_contrast`. Reports its findings into the `DESIGN_REVIEW.md` "Must fix" section if anything below the minimum is detected.

May also be invoked at end of Phase 5 (build) by the build subagent for a self-check before declaring the slice done.

## What "tappable" means

The tool identifies tappable elements in the AST as any of:

- `IconButton`, `FilledButton`, `ElevatedButton`, `OutlinedButton`, `TextButton`, `FilledButton.tonal`, `FilledButton.icon`, `SegmentedButton`, `MenuItemButton`.
- `GestureDetector` with any non-null `onTap*` / `onLongPress*` / `onPan*` / `onScale*` callback.
- `InkWell`, `InkResponse` with any non-null tap handler.
- `Listener` with non-null `onPointerDown`.
- `Dismissible`, `Draggable`, `LongPressDraggable`.
- `ChoiceChip`, `FilterChip`, `ActionChip`, `InputChip` (their tap area).
- `Checkbox`, `Switch`, `Radio` widgets (when not wrapped in a `*Tile`).
- Custom widgets whose root is one of the above (resolved via the analyzer's element model where possible; flagged as "unverified" otherwise).

## What "size" means

For each tappable, the tool determines a *declared* size by walking the surrounding widget tree:

1. Direct constraints — `SizedBox`, `ConstrainedBox`, `BoxConstraints` ancestors.
2. Style-bound minimums — `IconButton.styleFrom(minimumSize: ...)`, `FilledButton.styleFrom(...)`, etc. (theme-resolved when no per-call override).
3. `tapTargetSize: MaterialTapTargetSize.padded` adds 48dp padding (treated as compliant).
4. `Tooltip` and `Semantics` wrappers don't change size.
5. When constraints can't be statically resolved (`Expanded`, `Flexible`, `LayoutBuilder`-driven), the tool reports `unverified` rather than a false positive.

The minimum is brief-driven: defaults to **48dp** (Material Design accessibility guide), can be raised to 56dp for Apple-platform-aware briefs or lowered to 44dp for explicit waivers. Per-screen waivers (declared in the brief's accessibility section) skip those screens.

## Input schema

```json
{
  "$schema": "http://json-schema.org/draft-07/schema#",
  "type": "object",
  "required": ["paths"],
  "additionalProperties": false,
  "properties": {
    "paths": {
      "type": "array",
      "items": { "type": "string" },
      "description": "Paths to scan. Files or directories. Globs not supported; the orchestrator passes resolved paths."
    },
    "minimum_dp": {
      "type": "number",
      "default": 48,
      "minimum": 24,
      "maximum": 96,
      "description": "Minimum tap target size in logical pixels. Pulled from brief.accessibility.touch_target_minimum if set."
    },
    "waivers": {
      "type": "array",
      "items": {
        "type": "object",
        "required": ["path"],
        "properties": {
          "path": { "type": "string", "description": "File path glob or exact path to skip." },
          "reason": { "type": "string", "description": "Why the waiver exists. Surfaced in the report." }
        }
      },
      "description": "Per-screen or per-file waivers from the brief."
    },
    "include_unverified": {
      "type": "boolean",
      "default": true,
      "description": "When false, omit findings the tool can't statically confirm. Default is to include them as 'unverified' so the LLM review pass can eyeball each."
    }
  }
}
```

## Output schema

```json
{
  "type": "object",
  "required": ["status", "minimum_dp", "findings"],
  "properties": {
    "status": { "type": "string", "enum": ["pass", "fail"] },
    "minimum_dp": { "type": "number" },
    "findings": {
      "type": "array",
      "items": {
        "type": "object",
        "required": ["file", "line", "column", "widget", "severity"],
        "properties": {
          "file": { "type": "string" },
          "line": { "type": "integer" },
          "column": { "type": "integer" },
          "widget": { "type": "string", "description": "The tappable widget identifier (e.g. 'IconButton', 'GestureDetector')." },
          "declared_width_dp": { "type": ["number", "null"], "description": "null when unverified." },
          "declared_height_dp": { "type": ["number", "null"] },
          "severity": { "type": "string", "enum": ["fail", "unverified", "waived"] },
          "rationale": { "type": "string", "description": "How the size was determined or why it could not be." },
          "fix_suggestion": { "type": "string" }
        }
      }
    },
    "summary": {
      "type": "object",
      "properties": {
        "scanned_files": { "type": "integer" },
        "tappable_widgets_found": { "type": "integer" },
        "fails": { "type": "integer" },
        "unverified": { "type": "integer" },
        "waived": { "type": "integer" }
      }
    }
  }
}
```

## Pseudo-code (Dart)

```dart
import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:dart_mcp_server/dart_mcp_server.dart';

import '../support/widget_scanner.dart';

class AuditTouchTargetsTool extends McpTool {
  @override
  String get name => 'audit_touch_targets';

  @override
  Future<McpToolResult> call(Map<String, dynamic> input) async {
    final paths = (input['paths'] as List).cast<String>();
    final minDp = (input['minimum_dp'] as num?)?.toDouble() ?? 48.0;
    final waivers = parseWaivers(input['waivers'] as List?);
    final includeUnverified = input['include_unverified'] as bool? ?? true;

    final findings = <Finding>[];
    var scannedFiles = 0;
    var widgetsFound = 0;

    for (final path in resolveDartFiles(paths)) {
      if (waivers.matchesFile(path)) {
        continue;
      }
      scannedFiles++;
      final result = parseFile(path: path, featureSet: defaultFeatureSet);
      final visitor = TappableVisitor(
        path: path,
        minDp: minDp,
        themeContext: ThemeContextResolver.from(result),
      );
      result.unit.visitChildren(visitor);
      widgetsFound += visitor.totalTappables;
      for (final f in visitor.findings) {
        if (!includeUnverified && f.severity == Severity.unverified) continue;
        findings.add(f);
      }
    }

    final fails = findings.where((f) => f.severity == Severity.fail).length;
    final status = fails == 0 ? 'pass' : 'fail';

    return McpToolResult.success({
      'status': status,
      'minimum_dp': minDp,
      'findings': findings.map((f) => f.toJson()).toList(),
      'summary': {
        'scanned_files': scannedFiles,
        'tappable_widgets_found': widgetsFound,
        'fails': fails,
        'unverified': findings.where((f) => f.severity == Severity.unverified).length,
        'waived': findings.where((f) => f.severity == Severity.waived).length,
      },
    });
  }
}

class TappableVisitor extends RecursiveAstVisitor<void> {
  // Walks every InstanceCreationExpression and MethodInvocation:
  // - Detects tappable widget constructors / factories.
  // - Resolves explicit `minimumSize`, `tapTargetSize`, `style` arguments.
  // - Walks parent chain for SizedBox/ConstrainedBox.
  // - Resolves IconButtonTheme.of-style theme-defaults via ThemeContextResolver.
  // - Emits Finding with severity = fail / unverified / pass (pass omitted).
  // ...
}
```

## Severity rules

- **`fail`** — declared size is less than `minimum_dp` and the tool can prove it. Always blocks the review.
- **`unverified`** — the tool cannot statically determine the size (e.g. an `Expanded` ancestor, a `LayoutBuilder`-driven height). Surfaced for the LLM review pass to eyeball. Does not change `status`.
- **`waived`** — the tappable lives under a brief-declared waiver path. Logged for transparency, does not change `status`.
- **`pass`** — declared size meets the minimum. Not emitted in `findings` (reduces noise).

## Failure modes

| Cause                                              | Behavior                                                                       |
| -------------------------------------------------- | ------------------------------------------------------------------------------ |
| File parse error (syntax error in the source)     | Emit one `unverified` finding with `widget: 'parse_error'`; continue to the next file. |
| `paths` includes non-existent paths                | Skip silently; record in `summary.scanned_files = 0` for that input.            |
| Custom tappable widget cannot be resolved          | Emit `unverified`. Do not block.                                                |
| `minimum_dp` outside [24, 96]                      | Tool refuses to run. Returns `errors: [...]` and `status: 'fail'`.              |

## Example call

Request:

```json
{
  "name": "audit_touch_targets",
  "arguments": {
    "paths": ["lib/features/journal/", "lib/widgets/"],
    "minimum_dp": 48,
    "waivers": [
      { "path": "lib/features/journal/widgets/timeline_dot.dart", "reason": "Decorative; not tappable. Verified by Phase 5 review 2026-04-30." }
    ]
  }
}
```

Response:

```json
{
  "status": "fail",
  "minimum_dp": 48,
  "findings": [
    {
      "file": "lib/features/journal/widgets/entry_card_actions.dart",
      "line": 42,
      "column": 11,
      "widget": "IconButton",
      "declared_width_dp": 32,
      "declared_height_dp": 32,
      "severity": "fail",
      "rationale": "IconButton wrapped in SizedBox(width: 32, height: 32). MaterialTapTargetSize.shrinkWrap was passed via styleFrom; padded would otherwise have brought it to 48.",
      "fix_suggestion": "Remove the SizedBox or set width/height to context.spacing.xxxl (48). Or set tapTargetSize: MaterialTapTargetSize.padded."
    },
    {
      "file": "lib/features/journal/widgets/scrubber.dart",
      "line": 87,
      "column": 5,
      "widget": "GestureDetector",
      "declared_width_dp": null,
      "declared_height_dp": null,
      "severity": "unverified",
      "rationale": "GestureDetector child is a CustomPaint; size depends on parent constraints (Expanded inside Row).",
      "fix_suggestion": "Wrap in SizedBox with explicit dimensions or document the runtime size in a comment."
    }
  ],
  "summary": {
    "scanned_files": 47,
    "tappable_widgets_found": 138,
    "fails": 1,
    "unverified": 1,
    "waived": 1
  }
}
```
