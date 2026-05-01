import 'dart:io';

/// Thrown when a template references a `{{KEY}}` that is not in the values
/// map and the renderer is in strict mode.
class MissingTemplateValueException implements Exception {
  MissingTemplateValueException(this.key);
  final String key;

  @override
  String toString() => 'MissingTemplateValueException: no value for {{$key}}';
}

/// Substitutes `{{KEY}}` markers in a template string.
///
/// Markers are uppercase ASCII letters, digits, and underscores. Values are
/// inserted verbatim — `{{` inside a substituted value is NOT re-processed,
/// which keeps generated Dart code (`Color(0xFF{{HEX}})`) safe.
///
/// Strict mode (default): a marker without a value raises
/// [MissingTemplateValueException]. Loose mode (`strict: false`) leaves
/// unknown markers literal — useful for partial-render previews.
class TemplateRenderer {
  const TemplateRenderer({this.strict = true});

  final bool strict;

  /// Marker pattern: `{{KEY}}` where KEY is uppercase + digits + underscore.
  /// Lowercase or punctuation in the key falls outside this; such tokens are
  /// left untouched (matches templates that include literal `{{ ... }}` for
  /// other reasons, like Jinja-flavored snippets in prose).
  static final _markerRegExp = RegExp(r'\{\{([A-Z][A-Z0-9_]*)\}\}');

  String render(String template, Map<String, String> values) {
    if (template.isEmpty) return '';
    final out = StringBuffer();
    var i = 0;
    for (final match in _markerRegExp.allMatches(template)) {
      out.write(template.substring(i, match.start));
      final key = match.group(1)!;
      if (values.containsKey(key)) {
        out.write(values[key]);
      } else if (strict) {
        throw MissingTemplateValueException(key);
      } else {
        out.write(match.group(0));
      }
      i = match.end;
    }
    out.write(template.substring(i));
    return out.toString();
  }

  /// Reads [templatePath] from disk and renders it.
  static String renderFile(
    String templatePath,
    Map<String, String> values, {
    bool strict = true,
  }) {
    final src = File(templatePath).readAsStringSync();
    return TemplateRenderer(strict: strict).render(src, values);
  }
}
