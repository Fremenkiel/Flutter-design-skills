import 'dart:io';

import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

/// Asserts the human-readable philosophy-library.md and the machine-readable
/// philosophy-library.yaml stay in lock-step. Adding a philosophy in one
/// without the other is a CI-blocking error.
void main() {
  // Walk up from this file (test/support/...) to the package root, then up to
  // the repo root where references/ lives.
  final packageRoot = Directory.current.path;
  final mdPath = '$packageRoot/../../references/philosophy-library.md';
  final yamlPath = '$packageRoot/../../references/philosophy-library.yaml';

  test('philosophy-library.md and .yaml have identical name lists', () {
    final mdLines = File(mdPath).readAsLinesSync();
    // Headings of the form `### <Name>` are philosophy entries; everything
    // else (## section headings, #### sub-blocks if any) is ignored.
    final headingPattern = RegExp(r'^###\s+(.+?)\s*$');
    final mdNames = <String>[
      for (final line in mdLines)
        if (headingPattern.firstMatch(line) case final m?) m.group(1)!,
    ];

    final yaml = loadYaml(File(yamlPath).readAsStringSync()) as Map;
    final yamlNames = <String>[
      for (final p in yaml['philosophies'] as List)
        (p as Map)['name'] as String,
    ];

    expect(
      yamlNames,
      equals(mdNames),
      reason:
          'philosophy-library.md headings must match philosophy-library.yaml '
          'name list exactly. Update both when adding/removing/renaming.',
    );
  });
}
