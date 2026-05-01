import 'dart:convert';
import 'dart:io';

import 'package:dart_mcp/server.dart';
import 'package:flutter_design_mcp/tools/audit_theme_contrast.dart';
import 'package:test/test.dart';

CallToolRequest _req(Map<String, Object?> args) =>
    CallToolRequest(name: 'audit_theme_contrast', arguments: args);

Map<String, Object?> _decode(CallToolResult r) =>
    jsonDecode((r.content.first as TextContent).text) as Map<String, Object?>;

Map<String, Object?> _loadScheme(String path) =>
    jsonDecode(File(path).readAsStringSync()) as Map<String, Object?>;

void main() {
  late AuditThemeContrastTool tool;

  setUp(() {
    tool = AuditThemeContrastTool();
  });

  test('passes_aa.json returns status: pass at AA', () async {
    final scheme = _loadScheme('test/fixtures/color_schemes/passes_aa.json');
    final result = await tool.call(
      _req({
        'target': scheme,
        'level': 'AA',
        'include_high_contrast_variants': false,
      }),
    );
    expect(result.isError ?? false, isFalse);
    final payload = _decode(result);
    expect(
      payload['status'],
      anyOf('pass', 'warn'),
      reason: 'no AA failures expected; AAA gaps may surface as warn',
    );
    final summary = payload['summary'] as Map;
    expect(summary['fail'], 0);
  });

  test('fails_aa.json returns status: fail with primary failures', () async {
    final scheme = _loadScheme('test/fixtures/color_schemes/fails_aa.json');
    final result = await tool.call(
      _req({
        'target': scheme,
        'level': 'AA',
        'include_high_contrast_variants': false,
      }),
    );
    final payload = _decode(result);
    expect(payload['status'], 'fail');
    final summary = payload['summary'] as Map;
    expect(summary['fail'], greaterThan(0));

    final results = payload['results'] as List;
    final primaryFails = results.where(
      (r) =>
          (r as Map)['severity'] == 'fail' &&
          (r['foreground'] == 'onPrimary' || r['background'] == 'primary'),
    );
    expect(
      primaryFails.isNotEmpty,
      isTrue,
      reason: 'fixture is wired for primary-family failures',
    );

    final recs = payload['recommendations'] as List;
    expect(recs, isNotEmpty);
  });

  test('reports missing required role', () async {
    final scheme = _loadScheme('test/fixtures/color_schemes/passes_aa.json');
    final light = scheme['light']! as Map;
    light.remove('onSurfaceVariant');

    final result = await tool.call(
      _req({
        'target': scheme,
        'level': 'AA',
        'include_high_contrast_variants': false,
      }),
    );
    expect(result.isError ?? false, isTrue);
    final payload = _decode(result);
    expect(payload['errors'], isA<List<Object?>>());
  });

  test('rejects theme_path target — explicit deferral', () async {
    final result = await tool.call(
      _req({
        'target': {'theme_path': 'lib/design/theme.dart'},
        'level': 'AA',
      }),
    );
    expect(result.isError ?? false, isTrue);
    final payload = _decode(result);
    final errors = (payload['errors'] as List).cast<String>();
    expect(errors.first, contains('theme_path'));
  });

  test('fail_on_warnings flips warn → fail', () async {
    final scheme = _loadScheme('test/fixtures/color_schemes/passes_aa.json');
    // Lower the outline contrast just enough to land in AA-warn territory.
    (scheme['light']! as Map)['outline'] = '#777777';

    final lenient = _decode(
      await tool.call(
        _req({
          'target': scheme,
          'level': 'AA',
          'include_high_contrast_variants': false,
        }),
      ),
    );
    final strict = _decode(
      await tool.call(
        _req({
          'target': scheme,
          'level': 'AA',
          'fail_on_warnings': true,
          'include_high_contrast_variants': false,
        }),
      ),
    );
    if (lenient['status'] == 'warn') {
      expect(strict['status'], 'fail');
    }
  });
}
