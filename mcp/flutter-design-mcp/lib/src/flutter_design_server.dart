import 'dart:io';

import 'package:dart_mcp/server.dart';
import 'package:path/path.dart' as p;

import '../tools/audit_theme_contrast.dart';
import '../tools/audit_touch_targets.dart';
import '../tools/generate_theme_data.dart';

/// MCP server for the flutter-design plugin.
///
/// Registers three tools: `generate_theme_data`, `audit_theme_contrast`,
/// `audit_touch_targets`. The plugin root (the directory containing
/// `templates/` and `references/`) is resolved at construction so the
/// generator can find both regardless of which project the caller is in.
base class FlutterDesignServer extends MCPServer with ToolsSupport {
  FlutterDesignServer(super.channel, {String? pluginRoot})
      : _pluginRoot = pluginRoot ?? _resolvePluginRoot(),
        super.fromStreamChannel(
          implementation: Implementation(
            name: 'flutter-design-mcp',
            version: '0.1.0',
          ),
          instructions: 'Three tools for the flutter-design plugin: '
              'generate_theme_data, audit_theme_contrast, audit_touch_targets.',
        ) {
    final generate = GenerateThemeDataTool(_pluginRoot);
    final audit = AuditThemeContrastTool();
    final touch = AuditTouchTargetsTool();
    registerTool(generate.descriptor, generate.call);
    registerTool(audit.descriptor, audit.call);
    registerTool(touch.descriptor, touch.call);
  }

  final String _pluginRoot;

  /// Walks up from `Platform.script` looking for the directory that contains
  /// `templates/` and `references/` (the flutter-design plugin checkout).
  /// Falls back to the current working directory's parent so the server is
  /// still usable when invoked from inside the plugin's own checkout via
  /// `dart run bin/server.dart`.
  static String _resolvePluginRoot() {
    final candidates = <String>{
      p.dirname(p.dirname(Platform.script.toFilePath())),
      Directory.current.path,
    };
    for (final start in candidates) {
      var dir = Directory(start);
      while (true) {
        final templates = Directory(p.join(dir.path, 'templates'));
        final references = Directory(p.join(dir.path, 'references'));
        if (templates.existsSync() && references.existsSync()) {
          return dir.path;
        }
        final parent = dir.parent;
        if (parent.path == dir.path) break;
        dir = parent;
      }
    }
    return Directory.current.path;
  }
}
