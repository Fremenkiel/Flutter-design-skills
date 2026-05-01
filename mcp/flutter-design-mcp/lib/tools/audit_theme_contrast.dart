import 'dart:async';
import 'dart:convert';

import 'package:dart_mcp/server.dart';

import '../support/contrast_math.dart';
import '../support/contrast_pairs.dart';

/// MCP `audit_theme_contrast` tool — see `tools/audit_theme_contrast.md`.
///
/// First cut accepts the inline `target.light` / `target.dark` JSON form. The
/// `target.theme_path` form (parses theme.dart via the analyzer) is a TODO;
/// callers should derive the ColorScheme client-side until then.
class AuditThemeContrastTool {
  AuditThemeContrastTool();

  Tool get descriptor => Tool(
        name: 'audit_theme_contrast',
        description:
            'Compute WCAG 2.1 contrast ratios for every documented role pair '
            'across both brightnesses and report failures.',
        inputSchema: Schema.object(
          properties: {
            'target': Schema.object(
              properties: {
                'light': Schema.object(),
                'dark': Schema.object(),
                'lightHighContrast': Schema.object(),
                'darkHighContrast': Schema.object(),
                'theme_path': Schema.string(),
              },
            ),
            'level': Schema.string(),
            'fail_on_warnings': Schema.bool(),
            'include_high_contrast_variants': Schema.bool(),
          },
          required: ['target'],
        ),
      );

  FutureOr<CallToolResult> call(CallToolRequest request) async {
    final args = request.arguments ?? const {};
    final target = args['target'];
    if (target is! Map) {
      return _fail(['target must be an object']);
    }
    final level = args['level'] as String? ?? 'AA';
    if (level != 'AA' && level != 'AAA') {
      return _fail(['level must be AA or AAA']);
    }
    final failOnWarnings = args['fail_on_warnings'] as bool? ?? false;
    final includeHighContrast =
        args['include_high_contrast_variants'] as bool? ?? true;

    if (target.containsKey('theme_path')) {
      return _fail([
        'theme_path resolution not yet implemented in this server cut. '
            'Pass target.light and target.dark as hex maps instead.',
      ]);
    }

    final schemes = <String, Map<String, int>>{};
    final missing = <String>[];

    void addScheme(String name, Object? raw) {
      if (raw == null) return;
      if (raw is! Map) {
        missing.add('$name must be an object of role:hex pairs');
        return;
      }
      final parsed = <String, int>{};
      raw.forEach((k, v) {
        if (k is! String || v is! String) {
          missing.add('$name.$k must be a hex string');
          return;
        }
        try {
          parsed[k] = _hex(v);
        } on ArgumentError {
          missing.add('$name.$k is not a valid hex color: $v');
        }
      });
      schemes[name] = parsed;
    }

    addScheme('light', target['light']);
    addScheme('dark', target['dark']);
    if (includeHighContrast) {
      addScheme('lightHighContrast', target['lightHighContrast']);
      addScheme('darkHighContrast', target['darkHighContrast']);
    }

    if (!schemes.containsKey('light') || !schemes.containsKey('dark')) {
      return _fail(['target.light and target.dark are required']);
    }
    if (missing.isNotEmpty) {
      return _fail(missing);
    }

    // Validate every documented role is present in each scheme so missing
    // colors don't masquerade as quiet zero-contrast failures.
    for (final entry in schemes.entries) {
      final scheme = entry.value;
      for (final pair in ContrastPairs.documented) {
        if (!scheme.containsKey(pair.foreground)) {
          return _fail([
            "Required role '${pair.foreground}' missing from ${entry.key} scheme",
          ]);
        }
        if (!scheme.containsKey(pair.background)) {
          return _fail([
            "Required role '${pair.background}' missing from ${entry.key} scheme",
          ]);
        }
      }
    }

    final results = <Map<String, Object?>>[];
    var passCount = 0;
    var warnCount = 0;
    var failCount = 0;

    for (final brightness in schemes.keys) {
      final scheme = schemes[brightness]!;
      for (final pair in ContrastPairs.documented) {
        final fg = scheme[pair.foreground]!;
        final bg = scheme[pair.background]!;
        final r = ratio(fg, bg);
        final expectedBody = pair.expectedBody(level);
        final expectedLarge = pair.expectedLarge(level);
        final passesBody = r >= expectedBody;
        final passesLarge = r >= expectedLarge;

        // Severity rules: a body-pair passes outright when r >= AA-body. If
        // level=AA but r < AAA-body, it's a warn (AAA gap). If r < AA-body
        // it's a fail. UI-component pairs collapse to pass/fail at 3.0.
        final aaaBodyTarget = pair.expectedBody('AAA');
        final severity = switch (pair.kind) {
          ContrastKind.uiComponent => passesLarge ? 'pass' : 'fail',
          ContrastKind.body => switch (level) {
              'AA' =>
                !passesBody ? 'fail' : (r < aaaBodyTarget ? 'warn' : 'pass'),
              'AAA' => passesBody ? 'pass' : 'fail',
              _ => 'pass',
            },
        };

        if (severity == 'pass') passCount++;
        if (severity == 'warn') warnCount++;
        if (severity == 'fail') failCount++;

        results.add({
          'brightness': brightness,
          'foreground': pair.foreground,
          'foreground_hex': _toHexString(fg),
          'background': pair.background,
          'background_hex': _toHexString(bg),
          'ratio': double.parse(r.toStringAsFixed(2)),
          'expected_body': expectedBody,
          'expected_large': expectedLarge,
          'passes_body': passesBody,
          'passes_large': passesLarge,
          'severity': severity,
        });
      }
    }

    final status = failCount > 0
        ? 'fail'
        : (warnCount > 0 ? (failOnWarnings ? 'fail' : 'warn') : 'pass');

    final recommendations = _recommend(results);

    return _ok({
      'status': status,
      'level': level,
      'results': results,
      'summary': {
        'pass': passCount,
        'warn': warnCount,
        'fail': failCount,
      },
      'recommendations': recommendations,
    });
  }

  /// Surface-level recommendations: count failures by foreground role family
  /// and suggest the right intervention. Intentionally heuristic; the
  /// detailed recipes from the spec live in the docs and grow over time.
  List<String> _recommend(List<Map<String, Object?>> results) {
    final out = <String>[];
    final fails = results.where((r) => r['severity'] == 'fail').toList();
    final warns = results.where((r) => r['severity'] == 'warn').toList();

    if (fails.isEmpty && warns.isEmpty) return out;

    // Group fails by foreground family (stripping `on` and any container
    // suffix) — when ≥ 3 of the same family fail, the seed is the cause.
    final byFamily = <String, int>{};
    for (final f in fails) {
      final fg = f['foreground'] as String;
      final family =
          fg.replaceFirst(RegExp(r'^on'), '').replaceFirst('Container', '');
      byFamily[family] = (byFamily[family] ?? 0) + 1;
    }
    byFamily.forEach((family, count) {
      if (count >= 3) {
        out.add(
          'Reseed: $count $family pairs fail. The brand seed for this role '
          'family is too close in luminance to its on-color — pick a darker '
          '(or lighter, in dark mode) seed.',
        );
      }
    });

    // Per-pair small-margin failures get a contrast-level bump suggestion.
    for (final f in fails) {
      final ratio = f['ratio'] as double;
      final expected = f['expected_body'] as double;
      if (expected - ratio < 0.3) {
        out.add(
          '${f['foreground']} on ${f['background']} (${f['brightness']}) '
          'misses ${expected.toStringAsFixed(1)} by ${(expected - ratio).toStringAsFixed(2)}. '
          'Try bumping ColorScheme.fromSeed(contrastLevel:) by +0.5.',
        );
      } else {
        out.add(
          '${f['foreground']} on ${f['background']} (${f['brightness']}) '
          'ratio ${ratio.toStringAsFixed(2)} is well below '
          '${expected.toStringAsFixed(1)}. Consider overriding the role '
          'on the failing brightness via .copyWith().',
        );
      }
    }

    // AAA-gap warnings: collapse into a single advisory line per brightness.
    if (warns.isNotEmpty) {
      final byBrightness = <String, int>{};
      for (final w in warns) {
        final b = w['brightness'] as String;
        byBrightness[b] = (byBrightness[b] ?? 0) + 1;
      }
      byBrightness.forEach((b, count) {
        out.add(
          '$count pair(s) in $b pass AA but fall short of AAA. Acceptable '
          'unless brief.accessibility.level == AAA.',
        );
      });
    }

    return out;
  }

  int _hex(String hex) {
    var s = hex.startsWith('#') ? hex.substring(1) : hex;
    if (s.length == 8) s = s.substring(2);
    if (s.length != 6) {
      throw ArgumentError.value(hex, 'hex', 'expected #RRGGBB');
    }
    final v = int.tryParse(s, radix: 16);
    if (v == null) {
      throw ArgumentError.value(hex, 'hex', 'invalid hex digits');
    }
    return v;
  }

  String _toHexString(int rgb) =>
      '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';

  CallToolResult _ok(Map<String, Object?> payload) =>
      CallToolResult(content: [TextContent(text: jsonEncode(payload))]);

  CallToolResult _fail(List<String> errors) => CallToolResult(
        content: [
          TextContent(text: jsonEncode({'status': 'fail', 'errors': errors})),
        ],
        isError: true,
      );
}
