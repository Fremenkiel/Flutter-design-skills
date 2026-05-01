// Fixture: an IconButton intentionally constrained below the 48dp minimum.
// Used by widget_scanner_test.dart — the scanner should emit one `fail`
// finding pointing at this IconButton.
//
// This file is not exercised at runtime; it is parsed via package:analyzer.

class S {
  Object build(Object context) => SizedBox(
        width: 32,
        height: 32,
        child: IconButton(icon: Icon(Icons.add), onPressed: () {}),
      );
}

// Stand-ins so the file parses without depending on Flutter SDK.
class SizedBox {
  const SizedBox({this.width, this.height, this.child});
  final double? width;
  final double? height;
  final Object? child;
}

class IconButton {
  const IconButton({required this.icon, required this.onPressed});
  final Object icon;
  final Object onPressed;
}

class Icon {
  const Icon(this.data);
  final Object data;
}

abstract class Icons {
  static const Object add = Object();
}
