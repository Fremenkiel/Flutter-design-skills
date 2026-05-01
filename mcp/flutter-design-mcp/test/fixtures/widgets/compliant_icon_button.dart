// Fixture: an IconButton with no surrounding size constraints — trusts the
// theme default (MaterialTapTargetSize.padded → 48dp). Scanner should emit
// no findings.

class C {
  Object build(Object context) =>
      IconButton(icon: Icon(Icons.add), onPressed: () {});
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
