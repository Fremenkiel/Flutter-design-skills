/// The fixed list of foreground/background role pairs that
/// `audit_theme_contrast` checks every run. Frozen here so the tool's
/// behavior is reproducible across server versions — adding or removing a
/// pair is a deliberate spec change, not a runtime tweak.
class ContrastPair {
  const ContrastPair({
    required this.foreground,
    required this.background,
    required this.kind,
  });

  final String foreground;
  final String background;

  /// `body` pairs use AA 4.5 / AAA 7. `large` pairs use AA 3 / AAA 4.5.
  /// `uiComponent` pairs use the WCAG 1.4.11 fixed 3.0 floor regardless of
  /// AA/AAA (used for `outline`, `outlineVariant`, etc.).
  final ContrastKind kind;

  double expectedBody(String level) {
    switch (kind) {
      case ContrastKind.body:
        return level == 'AAA' ? 7.0 : 4.5;
      case ContrastKind.uiComponent:
        return 3.0;
    }
  }

  double expectedLarge(String level) {
    switch (kind) {
      case ContrastKind.body:
        return level == 'AAA' ? 4.5 : 3.0;
      case ContrastKind.uiComponent:
        return 3.0;
    }
  }
}

enum ContrastKind { body, uiComponent }

abstract final class ContrastPairs {
  static const List<ContrastPair> documented = [
    ContrastPair(
      foreground: 'onPrimary',
      background: 'primary',
      kind: ContrastKind.body,
    ),
    ContrastPair(
      foreground: 'onPrimaryContainer',
      background: 'primaryContainer',
      kind: ContrastKind.body,
    ),
    ContrastPair(
      foreground: 'onSecondary',
      background: 'secondary',
      kind: ContrastKind.body,
    ),
    ContrastPair(
      foreground: 'onSecondaryContainer',
      background: 'secondaryContainer',
      kind: ContrastKind.body,
    ),
    ContrastPair(
      foreground: 'onTertiary',
      background: 'tertiary',
      kind: ContrastKind.body,
    ),
    ContrastPair(
      foreground: 'onTertiaryContainer',
      background: 'tertiaryContainer',
      kind: ContrastKind.body,
    ),
    ContrastPair(
      foreground: 'onSurface',
      background: 'surface',
      kind: ContrastKind.body,
    ),
    ContrastPair(
      foreground: 'onSurfaceVariant',
      background: 'surface',
      kind: ContrastKind.body,
    ),
    ContrastPair(
      foreground: 'onSurfaceVariant',
      background: 'surfaceVariant',
      kind: ContrastKind.body,
    ),
    ContrastPair(
      foreground: 'onError',
      background: 'error',
      kind: ContrastKind.body,
    ),
    ContrastPair(
      foreground: 'onErrorContainer',
      background: 'errorContainer',
      kind: ContrastKind.body,
    ),
    ContrastPair(
      foreground: 'onInverseSurface',
      background: 'inverseSurface',
      kind: ContrastKind.body,
    ),
    ContrastPair(
      foreground: 'outline',
      background: 'surface',
      kind: ContrastKind.uiComponent,
    ),
    ContrastPair(
      foreground: 'outlineVariant',
      background: 'surface',
      kind: ContrastKind.uiComponent,
    ),
    ContrastPair(
      foreground: 'inversePrimary',
      background: 'inverseSurface',
      kind: ContrastKind.uiComponent,
    ),
  ];
}
