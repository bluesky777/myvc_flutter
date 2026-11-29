import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// gtag.js, montado como en app2 (`core/metricas/metricas.ts`).
///
/// No se usa Firebase en la web: para medir basta el ID de medición, y así no
/// hace falta la configuración de Firebase con su clave en el código.
///
/// La función `gtag` la define `web/index.html` —dos líneas que sólo apilan en
/// `dataLayer` y no hablan con nadie—, porque gtag.js lee el objeto
/// `arguments` de JS y desde Dart no se puede imitar. Lo que sí contacta a
/// Google, gtag.js, se carga aquí y sólo si las estadísticas están encendidas.

@JS('gtag')
external void _gtag(JSAny comando, [JSAny? a, JSAny? b]);

/// Carga gtag.js y lo configura. Devuelve false si no hay `gtag` o falla.
///
/// `send_page_view: false` porque las pantallas las manda el observador con el
/// nombre de la ruta y no con la URL; y sin señales de Google ni de anuncios,
/// lo mismo que app2.
bool gtagCargar(String id) {
  try {
    if (!globalContext.has('gtag')) return false;

    final documento = globalContext['document'] as JSObject;
    final script =
        documento.callMethod('createElement'.toJS, 'script'.toJS) as JSObject;
    script['async'] = true.toJS;
    script['src'] = 'https://www.googletagmanager.com/gtag/js?id=$id'.toJS;
    (documento['head'] as JSObject).callMethod('appendChild'.toJS, script);

    _gtag('js'.toJS, (globalContext['Date'] as JSFunction).callAsConstructor());
    _gtag(
      'config'.toJS,
      id.toJS,
      {
        'send_page_view': false,
        'allow_google_signals': false,
        'allow_ad_personalization_signals': false,
      }.jsify(),
    );
    return true;
  } catch (_) {
    return false;
  }
}

/// El interruptor oficial de gtag para dejar de mandar: `ga-disable-<ID>`.
void gtagApagado(String id, bool apagado) {
  try {
    globalContext['ga-disable-$id'] = apagado.toJS;
  } catch (_) {}
}

void gtagSet(Map<String, Object?> valores) {
  try {
    _gtag('set'.toJS, 'user_properties'.toJS, valores.jsify());
  } catch (_) {}
}

/// Lo que acompaña a **todos** los eventos, también a los que gtag manda solo
/// (session_start, user_engagement, los de la medición mejorada).
void gtagSetGeneral(Map<String, Object?> valores) {
  try {
    _gtag('set'.toJS, valores.jsify());
  } catch (_) {}
}

void gtagEvento(String nombre, Map<String, Object?> datos) {
  try {
    _gtag('event'.toJS, nombre.toJS, datos.jsify());
  } catch (_) {}
}
