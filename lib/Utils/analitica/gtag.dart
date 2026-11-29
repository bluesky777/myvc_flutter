/// gtag.js en la versión web, y nada fuera de ella.
///
/// Se elige por importación condicional: en Android e iOS entra
/// [gtag_stub.dart], que no hace nada, y así `dart:js_interop` no llega a los
/// binarios móviles.
library;

export 'gtag_stub.dart' if (dart.library.js_interop) 'gtag_web.dart';
