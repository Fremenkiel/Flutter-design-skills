// Fixture: GestureDetector inside an Expanded — its concrete tap-target size
// depends on parent layout. Scanner should emit one `unverified` finding so
// the LLM review pass can eyeball the runtime size.

class U {
  Object build(Object context) => Row(
        children: [
          Expanded(
              child: GestureDetector(onTap: () {}, child: Icon(Icons.flag))),
        ],
      );
}

class Row {
  const Row({required this.children});
  final List<Object> children;
}

class Expanded {
  const Expanded({required this.child});
  final Object child;
}

class GestureDetector {
  const GestureDetector({required this.onTap, required this.child});
  final Object onTap;
  final Object child;
}

class Icon {
  const Icon(this.data);
  final Object data;
}

abstract class Icons {
  static const Object flag = Object();
}
