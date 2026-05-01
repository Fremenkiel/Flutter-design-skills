import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dart_mcp/server.dart';
import 'package:path/path.dart' as p;

import '../support/brief_parser.dart';
import '../support/philosophy_library.dart';
import '../support/template_renderer.dart';

/// MCP `generate_theme_data` tool — see `tools/generate_theme_data.md`.
///
/// Pipeline: parse brief → resolve philosophy → build substitution map →
/// render the five `lib/design/*.dart` templates → apply `overwrite_policy`
/// → return a structured result. Pure-function: same brief + same library
/// version + same templates → byte-identical output.
class GenerateThemeDataTool {
  GenerateThemeDataTool(this._pluginRoot);

  /// Filesystem root of the flutter-design plugin checkout (the directory
  /// that contains `templates/` and `references/`). Resolved at startup so
  /// the tool can find both even when the working directory is the calling
  /// project rather than the plugin.
  final String _pluginRoot;

  static const _outputs = <String, String>{
    'design_tokens.dart': 'design_tokens.dart.template',
    'color_schemes.dart': 'color_schemes.dart.template',
    'typography.dart': 'typography.dart.template',
    'theme.dart': 'theme.dart.template',
    'context_extensions.dart': 'context_extensions.dart.template',
  };

  Tool get descriptor => Tool(
        name: 'generate_theme_data',
        description:
            'Generate the five-file Material 3 token system for a Flutter '
            'project from a DESIGN_BRIEF.md.',
        inputSchema: Schema.object(
          properties: {
            'brief_path': Schema.string(
              description:
                  'Path to DESIGN_BRIEF.md, relative to the workspace root.',
            ),
            'output_dir': Schema.string(
              description: 'Directory to write the five generated files. '
                  'Defaults to lib/design/.',
            ),
            'overwrite_policy': Schema.string(
              description:
                  'fail | extend | force. extend currently falls through to '
                  'force; full extend-merge is a follow-up.',
            ),
            'philosophy_override': Schema.string(
              description:
                  'Optional. Overrides the brief aesthetic.philosophy. '
                  'Use only when inspecting the tool directly.',
            ),
            'dry_run': Schema.bool(
              description:
                  'When true, returns previews of every output file without '
                  'touching disk.',
            ),
          },
          required: ['brief_path'],
        ),
      );

  FutureOr<CallToolResult> call(CallToolRequest request) async {
    final args = request.arguments ?? const {};

    final briefPath = args['brief_path'] as String?;
    if (briefPath == null) {
      return _fail(['brief_path is required']);
    }

    final outputDir = args['output_dir'] as String? ?? 'lib/design';
    final policy = args['overwrite_policy'] as String? ?? 'extend';
    final dryRun = args['dry_run'] as bool? ?? false;
    final philosophyOverride = args['philosophy_override'] as String?;

    try {
      final brief = await BriefParser.parse(briefPath);
      final library = await PhilosophyLibrary.loadFromPath(
        p.join(_pluginRoot, 'references', 'philosophy-library.yaml'),
      );
      final philosophy = library.resolve(
        philosophyOverride ?? brief.philosophy,
      );

      final values = _buildValues(brief, philosophy, library);

      final fileResults = <Map<String, Object?>>[];
      final warnings = <String>[];
      final outputDirHandle = Directory(outputDir);

      for (final entry in _outputs.entries) {
        final tplPath = p.join(_pluginRoot, 'templates', entry.value);
        final rendered = TemplateRenderer.renderFile(tplPath, values);
        final outPath = p.join(outputDir, entry.key);
        final outFile = File(outPath);
        final exists = outFile.existsSync();

        if (exists && policy == 'fail') {
          return _skipped(outPath);
        }

        if (dryRun) {
          fileResults.add({
            'path': outPath,
            'action': exists ? 'would_extend' : 'would_create',
            'bytes': rendered.length,
            'preview': rendered,
          });
          continue;
        }

        if (exists && policy == 'extend') {
          // TODO(extend-merge): preserve hand-edited ThemeExtensions and
          // brightness variants. For now, falls through to force + warns.
          warnings.add(
            'overwrite_policy=extend not yet implemented for $outPath; '
            'replaced as if force.',
          );
        }

        outputDirHandle.createSync(recursive: true);
        outFile.writeAsStringSync(rendered);
        fileResults.add({
          'path': outPath,
          'action': exists ? 'extended' : 'created',
          'bytes': rendered.length,
        });
      }

      if (!dryRun) {
        // Best-effort format. If `dart format` isn't on PATH or fails, we
        // don't abort the generation — the templates are already valid Dart.
        await Process.run('dart', ['format', outputDir]);
      }

      final contrastLevel = PhilosophyLibrary.contrastLevelForAccessibility(
        philosophy,
        brief.accessibilityLevel,
      );

      return _ok({
        'status': 'ok',
        'philosophy_applied': philosophy.name,
        'seed_color': brief.seedColor,
        'contrast_level': contrastLevel,
        'files': fileResults,
        if (warnings.isNotEmpty) 'warnings': warnings,
      });
    } on BriefParseException catch (e) {
      return _fail(['Brief parse error (${e.field}): ${e.message}']);
    } on UnknownPhilosophyException catch (e) {
      return _fail([e.toString()]);
    } on FileSystemException catch (e) {
      return _fail(['File system error: ${e.message}']);
    }
  }

  Map<String, String> _buildValues(
    Brief brief,
    Philosophy p,
    PhilosophyLibrary library,
  ) {
    final values = <String, String>{};

    values['PHILOSOPHY_NAME'] = p.name;
    values['BRAND_SEED_HEX'] = _hexNoHash(brief.seedColor);
    values['BRAND_SEED_SECONDARY'] = _colorOrNull(brief.seedSecondary);
    values['BRAND_SEED_TERTIARY'] = _colorOrNull(brief.seedTertiary);
    values['CONTRAST_LEVEL'] = PhilosophyLibrary.contrastLevelForAccessibility(
      p,
      brief.accessibilityLevel,
    ).toStringAsFixed(2);
    values['NEUTRAL_CHROMA'] = p.color.neutralChroma.toStringAsFixed(2);

    values['SPACING_BASE'] = p.spacing.baseDp.toString();
    for (final step in const [
      'xxs',
      'xs',
      'sm',
      'md',
      'lg',
      'xl',
      'xxl',
      'xxxl',
    ]) {
      values['SPACING_${step.toUpperCase()}'] =
          (p.spacing.values[step] ?? 0).toString();
    }

    values['RADIUS_PROFILE'] = p.radius.profile;
    for (final step in const ['xs', 'sm', 'md', 'lg', 'xl']) {
      values['RADIUS_${step.toUpperCase()}'] =
          (p.radius.values[step] ?? 0).toString();
    }

    values['MOTION_PROFILE'] = p.motion.profile;
    for (final cls in const [
      'instant',
      'fast',
      'standard',
      'slow',
      'expressive',
    ]) {
      values['MOTION_${cls.toUpperCase()}_MS'] =
          (p.motion.durationsMs[cls] ?? 0).toString();
    }

    for (var i = 0; i < p.elevation.values.length && i < 6; i++) {
      values['ELEVATION_$i'] = p.elevation.values[i].toStringAsFixed(1);
    }

    // Typography. M3 type-scale sizes are constants; per-philosophy fields are
    // family + weight + tracking.
    values['DISPLAY_FONT_FAMILY'] = p.typography.display.fontFamily;
    values['BODY_FONT_FAMILY'] = p.typography.body.fontFamily;
    values['MONO_FONT_FAMILY'] =
        p.typography.mono == null ? 'null' : "'${p.typography.mono}'";

    _typeScale(values, 'DISPLAY', p.typography.display, _displayScale);
    _typeScale(values, 'HEADLINE', p.typography.headline, _headlineScale);

    p.typography.titleWeights.forEach((step, w) {
      values['TITLE_${step.toUpperCase()}_WEIGHT'] = w;
    });
    p.typography.labelWeights.forEach((step, w) {
      values['LABEL_${step.toUpperCase()}_WEIGHT'] = w;
    });

    values['VISUAL_DENSITY'] = _visualDensityExpr(p.density.visual);
    values['APPBAR_CENTER_TITLE'] = p.components.appBarCenterTitle.toString();
    values['BUTTON_RADIUS'] =
        (p.radius.values[p.components.buttonRadiusToken] ??
                p.radius.values['md'] ??
                12)
            .toString();
    values['BUTTON_MIN_HEIGHT'] = p.components.buttonMinHeight.toString();
    values['NAV_BAR_HEIGHT'] = p.components.navBarHeight.toString();
    values['NAV_LABEL_BEHAVIOR'] =
        'NavigationDestinationLabelBehavior.${p.components.navLabelBehavior}';
    values['ANDROID_PAGE_TRANSITION'] =
        '${p.components.pageTransitionAndroid}()';
    values['SPLASH_FACTORY'] = _splashFactoryExpr(p.components.splashFactory);

    // Glass + shadows: emit defaults; full ThemeExtension code lands in a
    // follow-up. Templates accept `null,` or a real extension expression.
    final glassEnabled = p.aesthetic.glass != 'disabled';
    values['GLASS_BLUR_SIGMA'] = glassEnabled ? '24.0' : '0.0';
    values['GLASS_BORDER_OPACITY'] = glassEnabled ? '0.12' : '0.0';
    values['GLASS_SURFACE_OPACITY'] = glassEnabled ? '0.75' : '1.0';
    values['GLASS_EXTENSION'] = 'AppGlass.standard';
    values['SHADOWS_EXTENSION'] = 'AppShadows.standard';
    values['GOOGLE_FONTS_IMPORT'] = '';
    values['DARK_SCHEME_OVERRIDES'] = '';

    values['FEATURE_SLUG'] = brief.featureSlug;
    values['PROJECT_PACKAGE'] = brief.featureSlug;
    values['ADDITIONAL_FORM_FACTORS'] = brief.formFactors.join(', ');
    values['ROUTES_FROM_IA'] = '// TODO: import routes from IA';

    return values;
  }

  static const _displayScale = _Scale(
    largeSize: 57,
    mediumSize: 45,
    smallSize: 36,
    largeHeight: 1.12,
    mediumHeight: 1.16,
    smallHeight: 1.22,
  );

  static const _headlineScale = _Scale(
    largeSize: 32,
    mediumSize: 28,
    smallSize: 24,
    largeHeight: 1.25,
    mediumHeight: 1.29,
    smallHeight: 1.33,
  );

  void _typeScale(
    Map<String, String> values,
    String prefix,
    TypeRamp ramp,
    _Scale scale,
  ) {
    final tracking = ramp.trackingPct;
    final pairs = <(String, double, double)>[
      ('LARGE', scale.largeSize, scale.largeHeight),
      ('MEDIUM', scale.mediumSize, scale.mediumHeight),
      ('SMALL', scale.smallSize, scale.smallHeight),
    ];
    for (final (step, size, height) in pairs) {
      values['${prefix}_${step}_SIZE'] = size.toStringAsFixed(0);
      values['${prefix}_${step}_WEIGHT'] = ramp.weight;
      values['${prefix}_${step}_TRACKING'] =
          (size * tracking / 100.0).toStringAsFixed(2);
      values['${prefix}_${step}_HEIGHT'] = height.toStringAsFixed(2);
    }
  }

  String _hexNoHash(String hex) {
    final s = hex.startsWith('#') ? hex.substring(1) : hex;
    return s.toUpperCase();
  }

  String _colorOrNull(String? hex) {
    if (hex == null) return 'null';
    return 'Color(0xFF${_hexNoHash(hex)})';
  }

  String _visualDensityExpr(String visual) => switch (visual) {
        'standard' => 'VisualDensity.standard',
        'comfortable' => 'VisualDensity.comfortable',
        'compact' => 'VisualDensity.compact',
        _ => 'VisualDensity.standard',
      };

  String _splashFactoryExpr(String name) => switch (name) {
        'NoSplash' => 'NoSplash.splashFactory',
        'InkSparkle' => 'InkSparkle.splashFactory',
        'InkRipple' => 'InkRipple.splashFactory',
        _ => 'InkSparkle.splashFactory',
      };

  CallToolResult _ok(Map<String, Object?> payload) =>
      CallToolResult(content: [TextContent(text: jsonEncode(payload))]);

  CallToolResult _fail(List<String> errors) => CallToolResult(
        content: [
          TextContent(text: jsonEncode({'status': 'failed', 'errors': errors})),
        ],
        isError: true,
      );

  CallToolResult _skipped(String conflict) => CallToolResult(
        content: [
          TextContent(
            text: jsonEncode({
              'status': 'skipped',
              'errors': [
                'File $conflict exists; pass overwrite_policy=extend or force',
              ],
            }),
          ),
        ],
      );
}

class _Scale {
  const _Scale({
    required this.largeSize,
    required this.mediumSize,
    required this.smallSize,
    required this.largeHeight,
    required this.mediumHeight,
    required this.smallHeight,
  });
  final double largeSize;
  final double mediumSize;
  final double smallSize;
  final double largeHeight;
  final double mediumHeight;
  final double smallHeight;
}
