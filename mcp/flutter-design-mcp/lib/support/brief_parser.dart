import 'dart:io';

import 'package:yaml/yaml.dart';

/// Thrown when a DESIGN_BRIEF.md is missing a required field, malformed, or
/// otherwise can't be parsed into a [Brief].
class BriefParseException implements Exception {
  BriefParseException(this.field, this.message);
  final String field;
  final String message;

  @override
  String toString() => 'BriefParseException ($field): $message';
}

/// Single accessibility waiver pulled from the brief's YAML block.
class AccessibilityWaiver {
  AccessibilityWaiver({
    required this.screen,
    required this.rule,
    required this.reason,
    required this.mitigation,
  });

  final String screen;
  final String rule;
  final String reason;
  final String mitigation;
}

/// Typed view over a DESIGN_BRIEF.md. Only the fields the generator and
/// auditors actually consume are surfaced — narrative sections (Problem,
/// Solution, Audience) stay in the markdown for humans.
class Brief {
  Brief({
    required this.featureSlug,
    required this.philosophy,
    required this.philosophyOverrides,
    required this.seedColor,
    required this.seedSecondary,
    required this.seedTertiary,
    required this.accessibilityLevel,
    required this.touchTargetMinDp,
    required this.accessibilityWaivers,
    required this.formFactors,
    required this.locales,
    required this.dataSource,
    required this.stateMgmt,
    required this.dynamicColor,
  });

  final String featureSlug;
  final String philosophy;
  final Map<String, String> philosophyOverrides;
  final String seedColor;
  final String? seedSecondary;
  final String? seedTertiary;
  final String accessibilityLevel;
  final int touchTargetMinDp;
  final List<AccessibilityWaiver> accessibilityWaivers;
  final List<String> formFactors;
  final List<String> locales;
  final String dataSource;
  final String stateMgmt;
  final bool dynamicColor;
}

class BriefParser {
  static Future<Brief> parse(String briefPath) async {
    final file = File(briefPath);
    if (!file.existsSync()) {
      throw BriefParseException('path', 'Brief not found at $briefPath');
    }
    final src = await file.readAsString();

    String? required(String field, String? value) {
      if (value == null || value.isEmpty) {
        throw BriefParseException(field, 'missing required field');
      }
      return value;
    }

    final featureSlug = required(
      'feature_slug',
      _scalarBacktick(src, 'Feature slug'),
    )!;
    final philosophy = required(
      'philosophy',
      _scalarBacktick(src, 'Philosophy'),
    )!;
    final seedColor = required(
      'brand_seed_color',
      _scalarBacktick(src, 'Brand seed color'),
    )!;

    final overrides = _parseOverrides(
      _scalarTail(src, 'Philosophy overrides') ?? 'none',
    );
    final seedSecondary = _nullable(
      _scalarBacktick(src, 'Optional secondary seed'),
    );
    final seedTertiary = _nullable(
      _scalarBacktick(src, 'Optional tertiary seed'),
    );

    final accessibilityLevel = _scalarBacktick(src, 'Level') ?? 'AA';
    final touchTargetMinDp =
        int.tryParse(_scalarBacktick(src, 'Touch target minimum') ?? '48') ??
            48;

    final formFactors = _commaList(_scalarBacktick(src, 'Form factors'));
    final locales = _commaList(_inlineBacktick(src, 'Locales'));
    final dataSource = _scalarBacktick(src, 'Data source') ?? 'fixtures';
    final stateMgmt = _scalarBacktick(src, 'State management') ?? 'riverpod';

    final dynamicColorRaw = _scalarTail(src, 'Dynamic color') ?? 'false';
    final dynamicColor = dynamicColorRaw.toLowerCase().startsWith('true');

    final waivers = _parseWaivers(src);

    return Brief(
      featureSlug: featureSlug,
      philosophy: philosophy,
      philosophyOverrides: overrides,
      seedColor: seedColor,
      seedSecondary: seedSecondary,
      seedTertiary: seedTertiary,
      accessibilityLevel: accessibilityLevel,
      touchTargetMinDp: touchTargetMinDp,
      accessibilityWaivers: waivers,
      formFactors: formFactors,
      locales: locales,
      dataSource: dataSource,
      stateMgmt: stateMgmt,
      dynamicColor: dynamicColor,
    );
  }
}

/// Matches `**LABEL:** ``VALUE``` (with bold label and backticked value, also
/// accepting an optional bullet `- ` prefix) and returns the value. Returns
/// `null` when the label is not present.
String? _scalarBacktick(String src, String label) {
  // Escape regex metacharacters in label so labels like "Form factors" work.
  final esc = RegExp.escape(label);
  final re = RegExp('\\*\\*$esc:\\*\\*\\s*`([^`]*)`', multiLine: true);
  return re.firstMatch(src)?.group(1);
}

/// Matches an inline `LABEL: ``VALUE``` (no surrounding bold markers) and
/// returns the backticked value. Used for fields the brief template inlines
/// inside another bullet, e.g. `**Localization:** on (always). Locales: ``en```.
String? _inlineBacktick(String src, String label) {
  final esc = RegExp.escape(label);
  final re = RegExp('$esc:\\s*`([^`]*)`');
  return re.firstMatch(src)?.group(1);
}

/// Matches `**LABEL:** REST_OF_LINE` and returns the trailing text. Used when
/// the brief writes free prose for a field instead of a backtick-quoted scalar.
String? _scalarTail(String src, String label) {
  final esc = RegExp.escape(label);
  final re = RegExp('\\*\\*$esc[^*]*\\*\\*\\s*(.*)', multiLine: false);
  for (final line in const LineSplitter().convert(src)) {
    final m = re.firstMatch(line);
    if (m != null) return m.group(1)!.trim();
  }
  return null;
}

String? _nullable(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  if (trimmed.isEmpty || trimmed.toLowerCase() == 'null') return null;
  return trimmed;
}

List<String> _commaList(String? raw) {
  if (raw == null || raw.trim().isEmpty) return const [];
  return raw
      .split(',')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
}

/// Parses `density.visual: compact (justification)` style entries into a
/// dimension-keyed map. Returns empty for `none` / blank.
Map<String, String> _parseOverrides(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty || trimmed.toLowerCase().startsWith('none')) {
    return const {};
  }
  final out = <String, String>{};
  // Split on commas not inside parens — naive but adequate for brief prose.
  final entries = _splitTopLevelCommas(trimmed);
  for (final entry in entries) {
    final colon = entry.indexOf(':');
    if (colon <= 0) continue;
    final key = entry.substring(0, colon).trim();
    final value = entry.substring(colon + 1).trim();
    if (key.isEmpty) continue;
    out[key] = value;
  }
  return out;
}

List<String> _splitTopLevelCommas(String input) {
  final out = <String>[];
  var depth = 0;
  final buf = StringBuffer();
  for (final rune in input.runes) {
    final c = String.fromCharCode(rune);
    if (c == '(') depth++;
    if (c == ')') depth--;
    if (c == ',' && depth == 0) {
      out.add(buf.toString().trim());
      buf.clear();
    } else {
      buf.write(c);
    }
  }
  if (buf.isNotEmpty) out.add(buf.toString().trim());
  return out.where((s) => s.isNotEmpty).toList();
}

class LineSplitter {
  const LineSplitter();
  List<String> convert(String s) => s.split('\n');
}

List<AccessibilityWaiver> _parseWaivers(String src) {
  // Look for a fenced ```yaml block that follows the **Per-screen waivers:**
  // bullet. There may be multiple yaml blocks in the doc; the first one after
  // the waivers heading is the right one.
  final lines = src.split('\n');
  var waiverStart = -1;
  for (var i = 0; i < lines.length; i++) {
    if (lines[i].contains('**Per-screen waivers:**')) {
      waiverStart = i;
      break;
    }
  }
  if (waiverStart == -1) return const [];
  final fenceStart = lines.indexWhere(
    (l) => l.trim() == '```yaml',
    waiverStart,
  );
  if (fenceStart == -1) return const [];
  final fenceEnd = lines.indexWhere((l) => l.trim() == '```', fenceStart + 1);
  if (fenceEnd == -1) return const [];
  final yamlSrc = lines.sublist(fenceStart + 1, fenceEnd).join('\n');
  if (yamlSrc.trim().isEmpty) return const [];
  final parsed = loadYaml(yamlSrc);
  if (parsed is! YamlList) return const [];
  return [
    for (final entry in parsed)
      if (entry is YamlMap)
        AccessibilityWaiver(
          screen: entry['screen'] as String? ?? '',
          rule: entry['rule'] as String? ?? '',
          reason: entry['reason'] as String? ?? '',
          mitigation: entry['mitigation'] as String? ?? '',
        ),
  ];
}
