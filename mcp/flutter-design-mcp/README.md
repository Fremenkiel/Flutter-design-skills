# flutter-design-mcp

A Dart MCP server that exposes three tools the `flutter-design` plugin uses for deterministic, mechanical work that would otherwise burn LLM tokens (or be done badly by eyeballing): theme generation from a brief, contrast auditing, and touch-target auditing.

Built on top of `dart_mcp_server` (already vendored at `mcp/dart-ai/pkgs/dart_mcp_server/`). Implements the standard MCP tool protocol — listed alongside the existing dart MCP tools in any harness that supports MCP.

## Why these three

| Tool                    | What it replaces                                                   | Why mechanical wins                                                                      |
| ----------------------- | ------------------------------------------------------------------ | ---------------------------------------------------------------------------------------- |
| `generate_theme_data`   | Hand-written `theme.dart` after every brief change.                | Same brief should always produce the same tokens. Determinism beats judgment for tokens. |
| `audit_theme_contrast`  | LLM eyeballing whether `onSurfaceVariant` on `surfaceVariant` is AA. | WCAG contrast is math. AI guesses are unreliable; the math is cheap and exact.           |
| `audit_touch_targets`   | LLM scanning widget code for missing 48dp minimums.                | Easy to miss in a 60-screen review. Static analysis catches every site.                  |

Three more candidates were considered and rejected: `screenshot_route` (already covered by `flutter_driver` + `integration_test`), `derive_dark_palette` (subsumed by `ColorScheme.fromSeed(brightness: dark)`), `extract_tokens_from_figma` (out of scope; Figma-token sync is a separate plugin if ever needed).

## Server layout

```
flutter-design-mcp/
├── README.md                               ← this file
├── pubspec.yaml                            ← depends on dart_mcp_server, package:material_color_utilities, package:analyzer
├── bin/
│   └── server.dart                         ← MCP server entrypoint, registers the three tools
├── lib/
│   ├── tools/
│   │   ├── generate_theme_data.dart        ← tool implementation
│   │   ├── audit_theme_contrast.dart       ← tool implementation
│   │   └── audit_touch_targets.dart        ← tool implementation
│   └── support/
│       ├── brief_parser.dart               ← reads .design/<slug>/mobile/DESIGN_BRIEF.md
│       ├── philosophy_library.dart         ← maps named philosophies to token deltas
│       ├── contrast_math.dart              ← WCAG 2.1 luminance + ratio
│       └── widget_scanner.dart             ← analyzer-backed AST walker for touch-target detection
└── tools/
    ├── generate_theme_data.md              ← this tool's spec
    ├── audit_theme_contrast.md             ← this tool's spec
    └── audit_touch_targets.md              ← this tool's spec
```

## Running

```bash
dart pub get
dart run plugins/flutter-design/mcp/flutter-design-mcp/bin/server.dart
```

The server speaks MCP over stdio. Add it to your harness's MCP config; tools become available alongside any other MCP server's tools.

Example Claude Code MCP config entry (`~/.claude/settings.json`):

```json
{
  "mcpServers": {
    "flutter-design": {
      "command": "dart",
      "args": ["run", "plugins/flutter-design/mcp/flutter-design-mcp/bin/server.dart"]
    }
  }
}
```

## Tool specs

See the per-tool spec files:

- [`tools/generate_theme_data.md`](tools/generate_theme_data.md)
- [`tools/audit_theme_contrast.md`](tools/audit_theme_contrast.md)
- [`tools/audit_touch_targets.md`](tools/audit_touch_targets.md)

## Dependencies (intended)

```yaml
dependencies:
  dart_mcp_server: { path: ../../../../mcp/dart-ai/pkgs/dart_mcp_server }
  material_color_utilities: ^0.11.0   # M3 tonal palette derivation, contrast math
  analyzer: ^7.0.0                    # AST for audit_touch_targets
  yaml: ^3.0.0                        # parsing brief frontmatter
  path: ^1.9.0
```

## Determinism guarantees

- `generate_theme_data` is a pure function of `(brief, philosophy_library)`. Re-running on an unchanged brief produces byte-identical output. Tokens are formatted via `dart format` before return so whitespace cannot drift.
- `audit_theme_contrast` is a pure function of `(theme.dart, accessibility_level)`. Independent of LLM mood.
- `audit_touch_targets` is a pure function of `(widget_source_files, minimum_dp)`. Walks the AST; never executes code.

These three tools form the backbone of Phase 4 (generate) and Phase 6 (audit) of the flutter-design-flow.
