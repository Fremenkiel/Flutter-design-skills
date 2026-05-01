import 'dart:convert';
import 'dart:io';

import 'package:dart_mcp/server.dart';
import 'package:flutter_design_mcp/tools/generate_theme_data.dart';
import 'package:test/test.dart';

const _pluginRoot = '../..';

CallToolRequest _req(Map<String, Object?> args) =>
    CallToolRequest(name: 'generate_theme_data', arguments: args);

Map<String, Object?> _decode(CallToolResult r) {
  final text = (r.content.first as TextContent).text;
  return jsonDecode(text) as Map<String, Object?>;
}

void main() {
  late GenerateThemeDataTool tool;

  setUp(() {
    tool = GenerateThemeDataTool(_pluginRoot);
  });

  test('dry_run returns previews of all five files without touching disk',
      () async {
    final result = await tool.call(
      _req({
        'brief_path': 'test/fixtures/briefs/calm-spatial.md',
        'output_dir': 'test/fixtures/_dryrun_out',
        'dry_run': true,
      }),
    );

    expect(result.isError ?? false, isFalse);
    final payload = _decode(result);
    expect(payload['status'], 'ok');
    expect(payload['philosophy_applied'], 'Calm / Spatial');

    final files = payload['files'] as List;
    expect(files, hasLength(5));
    for (final entry in files) {
      final m = entry as Map<String, Object?>;
      expect(m['action'], 'would_create');
      expect((m['preview'] as String).isNotEmpty, isTrue);
    }

    expect(
      Directory('test/fixtures/_dryrun_out').existsSync(),
      isFalse,
      reason: 'dry_run must not create the output directory',
    );
  });

  test('preview substitutes the key philosophy fields', () async {
    final result = await tool.call(
      _req({
        'brief_path': 'test/fixtures/briefs/calm-spatial.md',
        'dry_run': true,
      }),
    );
    final payload = _decode(result);
    final files = payload['files'] as List;
    final tokens = files.firstWhere(
      (f) => (f as Map)['path'].toString().endsWith('design_tokens.dart'),
    ) as Map;
    final preview = tokens['preview'] as String;
    expect(preview, contains('Calm / Spatial'));
    expect(preview, contains('5C7A8A')); // brand seed hex
    expect(preview.contains('{{'), isFalse, reason: 'no unsubstituted markers');
  });

  test('overwrite_policy=fail returns skipped when output exists', () async {
    final outDir = Directory('test/fixtures/_existing_out');
    outDir.createSync(recursive: true);
    addTearDown(() => outDir.deleteSync(recursive: true));
    File('${outDir.path}/design_tokens.dart').writeAsStringSync('// existing');

    final result = await tool.call(
      _req({
        'brief_path': 'test/fixtures/briefs/calm-spatial.md',
        'output_dir': outDir.path,
        'overwrite_policy': 'fail',
      }),
    );
    final payload = _decode(result);
    expect(payload['status'], 'skipped');
    expect(payload['errors'], isA<List<dynamic>>());
  });

  test('invalid brief returns failed status', () async {
    final result = await tool.call(
      _req({
        'brief_path': 'test/fixtures/briefs/invalid-missing-philosophy.md',
      }),
    );
    expect(result.isError ?? false, isTrue);
    final payload = _decode(result);
    expect(payload['status'], 'failed');
  });

  test('full generation writes 5 files and is byte-stable across runs',
      () async {
    final outDir = Directory('test/fixtures/_full_out');
    addTearDown(() {
      if (outDir.existsSync()) outDir.deleteSync(recursive: true);
    });

    Future<List<int>> run() async {
      if (outDir.existsSync()) outDir.deleteSync(recursive: true);
      final r = await tool.call(
        _req({
          'brief_path': 'test/fixtures/briefs/calm-spatial.md',
          'output_dir': outDir.path,
          'overwrite_policy': 'force',
        }),
      );
      expect(r.isError ?? false, isFalse);
      // Concat every file's bytes for a deterministic digest.
      final bytes = <int>[];
      for (final f in outDir.listSync().whereType<File>().toList()
        ..sort((a, b) => a.path.compareTo(b.path))) {
        bytes.addAll(f.readAsBytesSync());
      }
      return bytes;
    }

    final first = await run();
    final second = await run();
    expect(second, equals(first));
    expect(outDir.listSync().whereType<File>(), hasLength(5));
  });
}
