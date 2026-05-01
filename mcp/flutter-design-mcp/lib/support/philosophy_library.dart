import 'dart:io';
import 'dart:math' as math;

import 'package:yaml/yaml.dart';

/// Thrown when a brief references a philosophy that the library doesn't know.
class UnknownPhilosophyException implements Exception {
  UnknownPhilosophyException(this.name, this.knownNames);
  final String name;
  final List<String> knownNames;

  @override
  String toString() => "UnknownPhilosophyException: '$name'. "
      'Known: ${knownNames.join(', ')}.';
}

/// Loaded view over `references/philosophy-library.yaml`. Each entry decodes
/// into a typed [Philosophy] so downstream tools never reach into raw YAML.
///
/// The library is loaded once per server process — the file is small (one
/// dozen entries) and read-only.
class PhilosophyLibrary {
  PhilosophyLibrary._(this._byName);

  final Map<String, Philosophy> _byName;

  List<String> get knownNames => List.unmodifiable(_byName.keys);

  Philosophy resolve(String name) {
    final p = _byName[name];
    if (p == null) {
      throw UnknownPhilosophyException(name, knownNames);
    }
    return p;
  }

  /// `AA` keeps the philosophy's documented contrast level. `AAA` raises it
  /// to a hard floor of 0.5 (M3 mid step) and adds 0.5 to whatever the
  /// philosophy already had — capped at 1.0 by [ColorScheme.fromSeed]'s domain.
  static double contrastLevelForAccessibility(Philosophy p, String level) {
    switch (level) {
      case 'AA':
        return p.color.contrastLevel;
      case 'AAA':
        return math.min(1.0, math.max(0.5, p.color.contrastLevel + 0.5));
      default:
        throw ArgumentError.value(level, 'level', 'expected AA or AAA');
    }
  }

  static Future<PhilosophyLibrary> loadFromPath(String yamlPath) async {
    final src = await File(yamlPath).readAsString();
    return fromYamlString(src);
  }

  static PhilosophyLibrary fromYamlString(String yamlSrc) {
    final root = loadYaml(yamlSrc) as Map;
    final entries = root['philosophies'] as List;
    final byName = <String, Philosophy>{};
    for (final raw in entries) {
      final p = Philosophy._fromYaml(raw as Map);
      byName[p.name] = p;
    }
    return PhilosophyLibrary._(byName);
  }
}

class Philosophy {
  Philosophy._({
    required this.name,
    required this.spacing,
    required this.radius,
    required this.motion,
    required this.elevation,
    required this.typography,
    required this.color,
    required this.density,
    required this.components,
    required this.aesthetic,
    required this.mobileRating,
    required this.notes,
  });

  factory Philosophy._fromYaml(Map<dynamic, dynamic> y) => Philosophy._(
        name: y['name'] as String,
        spacing: SpacingSpec._fromYaml(y['spacing'] as Map),
        radius: RadiusSpec._fromYaml(y['radius'] as Map),
        motion: MotionSpec._fromYaml(y['motion'] as Map),
        elevation: ElevationSpec._fromYaml(y['elevation'] as Map),
        typography: TypographySpec._fromYaml(y['typography'] as Map),
        color: ColorSpec._fromYaml(y['color'] as Map),
        density: DensitySpec._fromYaml(y['density'] as Map),
        components: ComponentsSpec._fromYaml(y['components'] as Map),
        aesthetic: AestheticSpec._fromYaml(y['aesthetic'] as Map),
        mobileRating: y['mobile_rating'] as String,
        notes: y['notes'] as String? ?? '',
      );

  final String name;
  final SpacingSpec spacing;
  final RadiusSpec radius;
  final MotionSpec motion;
  final ElevationSpec elevation;
  final TypographySpec typography;
  final ColorSpec color;
  final DensitySpec density;
  final ComponentsSpec components;
  final AestheticSpec aesthetic;
  final String mobileRating;
  final String notes;
}

class SpacingSpec {
  SpacingSpec._(this.baseDp, this.curve, this.values);
  factory SpacingSpec._fromYaml(Map<dynamic, dynamic> y) => SpacingSpec._(
        (y['base_dp'] as num).toInt(),
        y['curve'] as String,
        _intMap(y['values'] as Map),
      );

  final int baseDp;
  final String curve;
  final Map<String, int> values;
}

class RadiusSpec {
  RadiusSpec._(this.profile, this.values);
  factory RadiusSpec._fromYaml(Map<dynamic, dynamic> y) => RadiusSpec._(
        y['profile'] as String,
        _intMap(y['values'] as Map),
      );

  final String profile;
  final Map<String, int> values;
}

class MotionSpec {
  MotionSpec._(this.durationsMs, this.curves, this.profile);
  factory MotionSpec._fromYaml(Map<dynamic, dynamic> y) => MotionSpec._(
        _intMap(y['durations_ms'] as Map),
        _stringMap(y['curves'] as Map),
        y['profile'] as String,
      );

  final Map<String, int> durationsMs;
  final Map<String, String> curves;
  final String profile;
}

class ElevationSpec {
  ElevationSpec._(this.profile, this.values);
  factory ElevationSpec._fromYaml(Map<dynamic, dynamic> y) => ElevationSpec._(
        y['profile'] as String,
        [for (final v in y['values'] as List) (v as num).toDouble()],
      );

  final String profile;
  final List<double> values;
}

class TypographySpec {
  TypographySpec._({
    required this.display,
    required this.headline,
    required this.body,
    required this.titleWeights,
    required this.labelWeights,
    required this.mono,
  });
  factory TypographySpec._fromYaml(Map<dynamic, dynamic> y) => TypographySpec._(
        display: TypeRamp._fromYaml(y['display'] as Map),
        headline: TypeRamp._fromYaml(y['headline'] as Map),
        body: TypeRamp._fromYaml(y['body'] as Map),
        titleWeights: _stringMap(y['title_weights'] as Map),
        labelWeights: _stringMap(y['label_weights'] as Map),
        mono: y['mono'] as String?,
      );

  final TypeRamp display;
  final TypeRamp headline;
  final TypeRamp body;
  final Map<String, String> titleWeights;
  final Map<String, String> labelWeights;
  final String? mono;
}

class TypeRamp {
  TypeRamp._(this.fontFamily, this.weight, this.trackingPct);
  factory TypeRamp._fromYaml(Map<dynamic, dynamic> y) => TypeRamp._(
        y['font_family'] as String,
        y['weight'] as String,
        (y['tracking_pct'] as num).toDouble(),
      );

  final String fontFamily;
  final String weight;
  final double trackingPct;
}

class ColorSpec {
  ColorSpec._(this.contrastLevel, this.neutralChroma);
  factory ColorSpec._fromYaml(Map<dynamic, dynamic> y) => ColorSpec._(
        (y['contrast_level'] as num).toDouble(),
        (y['neutral_chroma'] as num).toDouble(),
      );

  final double contrastLevel;
  final double neutralChroma;
}

class DensitySpec {
  DensitySpec._(this.visual);
  factory DensitySpec._fromYaml(Map<dynamic, dynamic> y) =>
      DensitySpec._(y['visual'] as String);
  final String visual;
}

class ComponentsSpec {
  ComponentsSpec._({
    required this.appBarCenterTitle,
    required this.buttonRadiusToken,
    required this.buttonMinHeight,
    required this.cardElevationToken,
    required this.cardOutline,
    required this.navBarHeight,
    required this.navLabelBehavior,
    required this.pageTransitionAndroid,
    required this.splashFactory,
  });
  factory ComponentsSpec._fromYaml(Map<dynamic, dynamic> y) => ComponentsSpec._(
        appBarCenterTitle: y['app_bar_center_title'] as bool,
        buttonRadiusToken: y['button_radius_token'] as String,
        buttonMinHeight: (y['button_min_height'] as num).toInt(),
        cardElevationToken: y['card_elevation_token'] as String,
        cardOutline: y['card_outline'] as String,
        navBarHeight: (y['nav_bar_height'] as num).toInt(),
        navLabelBehavior: y['nav_label_behavior'] as String,
        pageTransitionAndroid: y['page_transition_android'] as String,
        splashFactory: y['splash_factory'] as String,
      );

  final bool appBarCenterTitle;
  final String buttonRadiusToken;
  final int buttonMinHeight;
  final String cardElevationToken;
  final String cardOutline;
  final int navBarHeight;
  final String navLabelBehavior;
  final String pageTransitionAndroid;
  final String splashFactory;
}

class AestheticSpec {
  AestheticSpec._(this.shadows, this.glass);
  factory AestheticSpec._fromYaml(Map<dynamic, dynamic> y) => AestheticSpec._(
        y['shadows'] as String,
        y['glass'] as String,
      );

  final String shadows;
  final String glass;
}

Map<String, int> _intMap(Map<dynamic, dynamic> raw) =>
    {for (final e in raw.entries) e.key as String: (e.value as num).toInt()};

Map<String, String> _stringMap(Map<dynamic, dynamic> raw) =>
    {for (final e in raw.entries) e.key as String: e.value as String};
