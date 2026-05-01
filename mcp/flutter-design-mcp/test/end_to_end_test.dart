import 'dart:convert';
import 'dart:io';

import 'package:dart_mcp/server.dart';
import 'package:flutter_design_mcp/tools/audit_touch_targets.dart';
import 'package:flutter_design_mcp/tools/generate_theme_data.dart';
import 'package:test/test.dart';

const _pluginRoot = '../..';

CallToolRequest _req(String name, Map<String, Object?> args) =>
    CallToolRequest(name: name, arguments: args);

Map<String, Object?> _decode(CallToolResult r) =>
    jsonDecode((r.content.first as TextContent).text) as Map<String, Object?>;

void main() {
  final fixtureRoot = Directory(
    'test/fixtures/_e2e_${DateTime.now().millisecondsSinceEpoch}',
  );

  setUpAll(() {
    fixtureRoot.createSync(recursive: true);
    // Stand up a minimal "project": the brief, an empty lib/, and a known-bad
    // widget for the touch-target audit step to flag.
    Directory(
      '${fixtureRoot.path}/.design/sample/mobile',
    ).createSync(recursive: true);
    File('${fixtureRoot.path}/.design/sample/mobile/DESIGN_BRIEF.md')
        .writeAsStringSync(
      File(
        'test/fixtures/briefs/calm-spatial.md',
      ).readAsStringSync(),
    );

    Directory('${fixtureRoot.path}/lib').createSync(recursive: true);
    File('${fixtureRoot.path}/lib/bad_button.dart').writeAsStringSync(
      File(
        'test/fixtures/widgets/shrunken_icon_button.dart',
      ).readAsStringSync(),
    );
  });

  tearDownAll(() {
    if (fixtureRoot.existsSync()) {
      fixtureRoot.deleteSync(recursive: true);
    }
  });

  test('generate_theme_data → audit_touch_targets pipeline', () async {
    final generate = GenerateThemeDataTool(_pluginRoot);
    final genResult = await generate.call(
      _req('generate_theme_data', {
        'brief_path':
            '${fixtureRoot.path}/.design/sample/mobile/DESIGN_BRIEF.md',
        'output_dir': '${fixtureRoot.path}/lib/design',
        'overwrite_policy': 'force',
      }),
    );
    expect(genResult.isError ?? false, isFalse);
    final genPayload = _decode(genResult);
    expect(genPayload['status'], 'ok');
    expect((genPayload['files'] as List), hasLength(5));

    // The five expected files are on disk.
    for (final name in const [
      'design_tokens.dart',
      'color_schemes.dart',
      'typography.dart',
      'theme.dart',
      'context_extensions.dart',
    ]) {
      expect(
        File('${fixtureRoot.path}/lib/design/$name').existsSync(),
        isTrue,
        reason: 'expected lib/design/$name to be generated',
      );
    }

    // Touch-target audit catches the deliberately-shrunken IconButton.
    final touch = AuditTouchTargetsTool();
    final touchResult = await touch.call(
      _req('audit_touch_targets', {
        'paths': ['${fixtureRoot.path}/lib'],
        'minimum_dp': 48,
      }),
    );
    final touchPayload = _decode(touchResult);
    expect(touchPayload['status'], 'fail');
    expect(
      (touchPayload['summary'] as Map)['fails'],
      greaterThan(0),
    );
  });
}
