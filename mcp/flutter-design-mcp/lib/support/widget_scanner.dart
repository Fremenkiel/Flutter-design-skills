import 'dart:io';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:analyzer/source/line_info.dart';

/// Severity of a touch-target finding. `pass` is intentionally not emitted —
/// only deviations are surfaced.
enum Severity { fail, unverified, waived }

/// One scanner finding. Mirrors the field set documented in
/// `tools/audit_touch_targets.md`'s output schema.
class Finding {
  Finding({
    required this.file,
    required this.line,
    required this.column,
    required this.widget,
    required this.severity,
    required this.rationale,
    this.declaredWidthDp,
    this.declaredHeightDp,
    this.fixSuggestion,
  });

  final String file;
  final int line;
  final int column;
  final String widget;
  final Severity severity;
  final String rationale;
  final double? declaredWidthDp;
  final double? declaredHeightDp;
  final String? fixSuggestion;

  Map<String, Object?> toJson() => {
        'file': file,
        'line': line,
        'column': column,
        'widget': widget,
        'severity': switch (severity) {
          Severity.fail => 'fail',
          Severity.unverified => 'unverified',
          Severity.waived => 'waived',
        },
        'rationale': rationale,
        'declared_width_dp': declaredWidthDp,
        'declared_height_dp': declaredHeightDp,
        if (fixSuggestion != null) 'fix_suggestion': fixSuggestion,
      };
}

/// Material widgets whose theme defaults guarantee a 48dp tap target when no
/// per-call override shrinks them. Absence of explicit constraints is OK.
const _materialButtons = {
  'IconButton',
  'FilledButton',
  'ElevatedButton',
  'OutlinedButton',
  'TextButton',
  'SegmentedButton',
  'MenuItemButton',
};

/// Tappables without a guaranteed theme-default size. Absence of constraints
/// is reported as `unverified` so a human can eyeball the runtime size.
const _gestureWidgets = {
  'GestureDetector',
  'InkWell',
  'InkResponse',
  'Listener',
  'Dismissible',
  'Draggable',
  'LongPressDraggable',
};

/// Constructors that confer or modify the parent's size constraints. Walking
/// up from a tappable, the first one we hit determines whether a numeric size
/// can be resolved.
const _layoutConstructors = {
  'SizedBox',
  'ConstrainedBox',
  'Expanded',
  'Flexible',
  'LayoutBuilder',
};

/// Scans a single Dart source file for tappable widgets that may be smaller
/// than [minDp]. Walks the AST via package:analyzer; never executes code.
///
/// The scanner uses syntactic parsing only — it does not resolve element
/// references, which means constructor calls like `IconButton(...)` show up
/// as [MethodInvocation] nodes. Both [MethodInvocation] and
/// [InstanceCreationExpression] are inspected.
class WidgetScanner {
  WidgetScanner({required this.minDp});

  final double minDp;

  Future<List<Finding>> scanFile(String path) async {
    final source = await File(path).readAsString();
    final result = parseString(content: source, path: path);
    final visitor = _TappableVisitor(
      file: path,
      minDp: minDp,
      lineInfo: result.lineInfo,
    );
    result.unit.visitChildren(visitor);
    return visitor.findings;
  }
}

/// Normalized view over either [MethodInvocation] (unresolved constructor
/// call) or [InstanceCreationExpression] (resolved). Used so the visitor can
/// treat both shapes uniformly.
class _Call {
  _Call({required this.name, required this.arguments, required this.node});
  final String name;
  final ArgumentList arguments;
  final AstNode node;
}

_Call? _asCall(AstNode node) {
  if (node is InstanceCreationExpression) {
    return _Call(
      name: node.constructorName.type.name2.lexeme,
      arguments: node.argumentList,
      node: node,
    );
  }
  if (node is MethodInvocation) {
    final name = node.methodName.name;
    // Heuristic for unresolved constructor calls: the simple name starts with
    // an uppercase letter (Dart class naming convention). Lowercase
    // identifiers are real method calls and are skipped.
    if (name.isNotEmpty &&
        name[0] == name[0].toUpperCase() &&
        name[0] != name[0].toLowerCase()) {
      return _Call(name: name, arguments: node.argumentList, node: node);
    }
  }
  return null;
}

class _TappableVisitor extends RecursiveAstVisitor<void> {
  _TappableVisitor({
    required this.file,
    required this.minDp,
    required this.lineInfo,
  });

  final String file;
  final double minDp;
  final LineInfo lineInfo;
  final List<Finding> findings = [];

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    super.visitInstanceCreationExpression(node);
    _consider(_asCall(node));
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    super.visitMethodInvocation(node);
    _consider(_asCall(node));
  }

  void _consider(_Call? call) {
    if (call == null) return;
    final name = call.name;
    final isMaterial = _materialButtons.contains(name);
    final isGesture = _gestureWidgets.contains(name);
    if (!isMaterial && !isGesture) return;

    if (isGesture && !_hasGestureCallback(call.arguments)) return;

    final ancestor = _firstSizingAncestor(call.node);
    final pos = lineInfo.getLocation(call.node.offset);
    final line = pos.lineNumber;
    final column = pos.columnNumber;

    if (ancestor == null) {
      // No size-constraining ancestor. Material buttons rely on theme defaults
      // (MaterialTapTargetSize.padded == 48dp); other tappables can't be
      // statically resolved.
      if (isGesture) {
        findings.add(
          Finding(
            file: file,
            line: line,
            column: column,
            widget: name,
            severity: Severity.unverified,
            rationale:
                'No size-constraining ancestor and no theme default applies '
                'to $name.',
            fixSuggestion:
                'Wrap in a SizedBox with explicit width/height, or document '
                'the runtime size in a comment.',
          ),
        );
      }
      return;
    }

    final size = _resolveSize(ancestor);
    if (size.dynamicSize) {
      findings.add(
        Finding(
          file: file,
          line: line,
          column: column,
          widget: name,
          severity: Severity.unverified,
          rationale:
              'Size depends on parent layout (${size.reason}); cannot resolve '
              'statically.',
          fixSuggestion:
              'Wrap in a SizedBox with explicit dimensions or document the '
              'runtime size in a comment.',
        ),
      );
      return;
    }

    if (size.width != null &&
        size.height != null &&
        (size.width! < minDp || size.height! < minDp)) {
      findings.add(
        Finding(
          file: file,
          line: line,
          column: column,
          widget: name,
          severity: Severity.fail,
          declaredWidthDp: size.width,
          declaredHeightDp: size.height,
          rationale: '$name declared at ${size.width}x${size.height} dp, below '
              'the ${minDp.toInt()}dp minimum.',
          fixSuggestion: 'Remove the SizedBox or set width/height to '
              '${minDp.toInt()} or larger. For Material buttons, set '
              'tapTargetSize: MaterialTapTargetSize.padded.',
        ),
      );
    }
  }

  /// Returns true when at least one `onTap*` / `onLongPress*` / `onPan*` /
  /// `onPointerDown` argument is present and non-null. A bare GestureDetector
  /// without any callback is purely visual and not a tappable.
  bool _hasGestureCallback(ArgumentList args) {
    for (final arg in args.arguments) {
      if (arg is NamedExpression) {
        final argName = arg.name.label.name;
        if (argName.startsWith('on') && arg.expression is! NullLiteral) {
          return true;
        }
      }
    }
    return false;
  }

  /// Walks up from [node] and returns the first ancestor whose constructor is
  /// in [_layoutConstructors]. Returns `null` when none is found.
  _Call? _firstSizingAncestor(AstNode node) {
    AstNode? current = node.parent;
    while (current != null) {
      final call = _asCall(current);
      if (call != null && _layoutConstructors.contains(call.name)) {
        return call;
      }
      current = current.parent;
    }
    return null;
  }

  _Size _resolveSize(_Call ancestor) {
    final name = ancestor.name;
    if (name == 'Expanded' || name == 'Flexible' || name == 'LayoutBuilder') {
      return _Size.dynamic_(name);
    }
    if (name == 'SizedBox') {
      double? w;
      double? h;
      for (final arg in ancestor.arguments.arguments) {
        if (arg is! NamedExpression) continue;
        final argName = arg.name.label.name;
        final value = _literalDouble(arg.expression);
        if (argName == 'width') w = value;
        if (argName == 'height') h = value;
      }
      if (w == null || h == null) return _Size.dynamic_('SizedBox');
      return _Size(width: w, height: h);
    }
    // ConstrainedBox: BoxConstraints.tightFor / .tight resolution skipped in
    // this cut. Conservatively treated as dynamic.
    return _Size.dynamic_(name);
  }

  double? _literalDouble(Expression expr) {
    if (expr is IntegerLiteral) return expr.value?.toDouble();
    if (expr is DoubleLiteral) return expr.value;
    return null;
  }
}

class _Size {
  _Size({this.width, this.height})
      : dynamicSize = false,
        reason = '';
  _Size.dynamic_(this.reason)
      : dynamicSize = true,
        width = null,
        height = null;

  final double? width;
  final double? height;
  final bool dynamicSize;
  final String reason;
}
