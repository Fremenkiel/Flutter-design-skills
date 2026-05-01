import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dart_mcp/server.dart';
import 'package:glob/glob.dart';

import '../support/widget_scanner.dart';

/// MCP `audit_touch_targets` tool — see `tools/audit_touch_targets.md`.
///
/// Walks every `.dart` file under [paths], runs [WidgetScanner] over each,
/// applies waivers, and rolls findings into a status + summary.
class AuditTouchTargetsTool {
  AuditTouchTargetsTool();

  Tool get descriptor => Tool(
        name: 'audit_touch_targets',
        description:
            'Static-analyze Flutter widgets for tap targets smaller than the '
            'project minimum (default 48dp).',
        inputSchema: Schema.object(
          properties: {
            'paths': Schema.list(items: Schema.string()),
            'minimum_dp': Schema.num(),
            'waivers': Schema.list(items: Schema.object()),
            'include_unverified': Schema.bool(),
          },
          required: ['paths'],
        ),
      );

  FutureOr<CallToolResult> call(CallToolRequest request) async {
    final args = request.arguments ?? const {};

    final pathsRaw = args['paths'];
    if (pathsRaw is! List) {
      return _fail(['paths must be a list of strings']);
    }
    final paths = pathsRaw.cast<String>();
    final minDp = (args['minimum_dp'] as num?)?.toDouble() ?? 48.0;
    if (minDp < 24 || minDp > 96) {
      return _fail(['minimum_dp must be between 24 and 96']);
    }

    final includeUnverified = args['include_unverified'] as bool? ?? true;
    final waivers = _parseWaivers(args['waivers']);

    final dartFiles = _resolveDartFiles(paths);
    final allFindings = <Finding>[];
    final waivedFindings = <Map<String, Object?>>[];
    var widgetsFound = 0;
    var scannedFiles = 0;

    final scanner = WidgetScanner(minDp: minDp);

    for (final file in dartFiles) {
      final waiver = waivers.firstMatchOrNull(file);
      if (waiver != null) {
        waivedFindings.add({
          'file': file,
          'severity': 'waived',
          'rationale': waiver.reason ?? 'Waived per brief',
        });
        continue;
      }
      scannedFiles++;
      try {
        final findings = await scanner.scanFile(file);
        widgetsFound += findings.length;
        for (final f in findings) {
          if (!includeUnverified && f.severity == Severity.unverified) continue;
          allFindings.add(f);
        }
      } on FileSystemException catch (e) {
        allFindings.add(
          Finding(
            file: file,
            line: 1,
            column: 1,
            widget: 'parse_error',
            severity: Severity.unverified,
            rationale: 'Could not read file: ${e.message}',
          ),
        );
      }
    }

    final fails = allFindings.where((f) => f.severity == Severity.fail).length;
    final unverified =
        allFindings.where((f) => f.severity == Severity.unverified).length;

    return _ok({
      'status': fails == 0 ? 'pass' : 'fail',
      'minimum_dp': minDp,
      'findings': [
        ...allFindings.map((f) => f.toJson()),
        ...waivedFindings,
      ],
      'summary': {
        'scanned_files': scannedFiles,
        'tappable_widgets_found': widgetsFound,
        'fails': fails,
        'unverified': unverified,
        'waived': waivedFindings.length,
      },
    });
  }

  List<String> _resolveDartFiles(List<String> paths) {
    final out = <String>{};
    for (final raw in paths) {
      final entity = FileSystemEntity.typeSync(raw);
      if (entity == FileSystemEntityType.file) {
        if (raw.endsWith('.dart')) out.add(raw);
      } else if (entity == FileSystemEntityType.directory) {
        final dir = Directory(raw);
        for (final f in dir.listSync(recursive: true).whereType<File>()) {
          if (f.path.endsWith('.dart')) out.add(f.path);
        }
      }
    }
    final sorted = out.toList()..sort();
    return sorted;
  }

  _WaiverList _parseWaivers(Object? raw) {
    if (raw is! List) return _WaiverList(const []);
    final entries = <_Waiver>[];
    for (final item in raw) {
      if (item is! Map) continue;
      final path = item['path'];
      if (path is! String) continue;
      entries.add(_Waiver(path: path, reason: item['reason'] as String?));
    }
    return _WaiverList(entries);
  }

  CallToolResult _ok(Map<String, Object?> payload) =>
      CallToolResult(content: [TextContent(text: jsonEncode(payload))]);

  CallToolResult _fail(List<String> errors) => CallToolResult(
        content: [
          TextContent(
            text: jsonEncode({
              'status': 'fail',
              'minimum_dp': 0,
              'findings': const <Object>[],
              'errors': errors,
            }),
          ),
        ],
        isError: true,
      );
}

class _Waiver {
  _Waiver({required this.path, required this.reason});
  final String path;
  final String? reason;
}

class _WaiverList {
  _WaiverList(this._entries);
  final List<_Waiver> _entries;

  _Waiver? firstMatchOrNull(String path) {
    for (final w in _entries) {
      if (w.path == path) return w;
      if (Glob(w.path).matches(path)) return w;
    }
    return null;
  }
}
