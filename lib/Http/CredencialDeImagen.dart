import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:myvc_flutter/Http/AuthService.dart';
import 'package:myvc_flutter/Http/Server.dart';

/// La credencial con la que se piden las imágenes de `images/perfil`.
///
/// **Desde el 28 nov 2026 esas imágenes exigen sesión** (8myvc 5a44f738): fotos
/// de alumnos y docentes, firmas, imágenes de preguntas y de publicaciones.
/// Sin credencial el servidor responde 403 y la app pintaba iniciales donde
/// iban las fotos. Las páginas web la llevan en la cookie `myvc_img`; aquí no
/// hay cookies y se manda a mano, en la cabecera `X-Credencial-Imagen`.
///
/// La da `GET imagenes/credencial` con el Bearer de siempre, dura 24 h y se
/// renueva cuando le quedan menos de [_margen], o cuando una imagen vuelve con
/// 403 ([renovarTrasRechazo]). Al salir se olvida (`AuthService.limpiar`).
///
/// Es un [ChangeNotifier] para que las imágenes que se pintaron antes de tener
/// credencial —el logo de la barra mientras se restaura la sesión— se vuelvan a
/// pedir en cuanto llega.
class CredencialDeImagen extends ChangeNotifier {
  CredencialDeImagen._();

  static final CredencialDeImagen instancia = CredencialDeImagen._();

  static const String cabecera = 'X-Credencial-Imagen';
  static const Duration _margen = Duration(hours: 6);

  String? _valor;
  DateTime? _caduca;
  Future<void>? _enCamino;

  /// Para no pedir otra credencial por cada foto rota de una planilla: tras un
  /// 403 se renueva una vez, y las demás fotos que fallen en este rato esperan.
  DateTime? _ultimaPorRechazo;

  String? get valor => _valor;

  /// Las cabeceras para pedir [url].
  ///
  /// Vacías en la web: allí la credencial viaja en la cookie que pone el
  /// servidor, y una cabecera propia hacia otro dominio obliga a una consulta
  /// CORS que `ver-imagen.php` no contesta. Vacías también si [url] no es del
  /// colegio: la credencial no se le enseña a nadie más.
  static Map<String, String> cabecerasPara(String url) {
    if (kIsWeb) return const {};
    final yo = instancia;
    final valor = yo._valor;
    if (valor == null || !esDelColegio(url)) return const {};
    if (yo._porCaducar) unawaited(yo.asegurar());
    return {cabecera: valor};
  }

  static bool esDelColegio(String url) =>
      Server.urlServer.isNotEmpty && url.startsWith(Server.urlServer);

  bool get _porCaducar {
    final caduca = _caduca;
    return caduca == null || caduca.difference(DateTime.now()) < _margen;
  }

  /// Pide la credencial si no la hay o le queda poco.
  ///
  /// Nunca lanza: sin credencial la app sigue, sólo que con iniciales.
  Future<void> asegurar() {
    if (_valor != null && !_porCaducar) return Future.value();
    return _pedir();
  }

  /// Una imagen volvió con 403: la credencial venció o la revocaron.
  Future<void> renovarTrasRechazo() {
    final antes = _ultimaPorRechazo;
    if (antes != null &&
        DateTime.now().difference(antes) < const Duration(minutes: 1)) {
      return _enCamino ?? Future.value();
    }
    _ultimaPorRechazo = DateTime.now();
    return _pedir();
  }

  Future<void> _pedir() {
    return _enCamino ??= _traer().whenComplete(() => _enCamino = null);
  }

  Future<void> _traer() async {
    final token = AuthService.user.token;
    if (token == null) return;
    try {
      final res = await Server()
          .get('/imagenes/credencial')
          .timeout(const Duration(seconds: 10));
      // Se salió, o se entró con otra cuenta, mientras llegaba.
      if (AuthService.user.token != token) return;
      if (res.statusCode != 200) {
        debugPrint('imagenes/credencial respondió ${res.statusCode}');
        return;
      }
      final datos = jsonDecode(res.body);
      final valor = datos is Map ? datos['credencial'] : null;
      final caduca = datos is Map ? datos['caduca'] : null;
      if (valor is! String || valor.isEmpty) return;
      _valor = valor;
      _caduca = caduca is num
          ? DateTime.fromMillisecondsSinceEpoch(caduca.toInt() * 1000)
          : DateTime.now().add(const Duration(hours: 24));
      _negadas.forEach(_bytes.remove);
      _negadas.clear();
      _sinDescarga.clear();
      notifyListeners();
    } catch (err) {
      debugPrint('No se pudo pedir la credencial de las imágenes: $err');
    }
  }

  /// Las imágenes ya bajadas en la web, por URL. Null si el servidor dijo que
  /// no existe o que no: no se vuelve a preguntar en esta sesión.
  final Map<String, Future<Uint8List?>> _bytes = {};
  static const int _tope = 300;

  /// Los bytes de [url], pedidos con la cabecera. **Para la web.**
  ///
  /// Allí un `<img>` no puede llevar cabecera y la cookie no cruza de
  /// app.micolevirtual.com al colegio, así que se bajan con `http.get` y se
  /// pintan con `Image.memory`, como los adjuntos de actividades. Lo permite
  /// el CORS de `ver-imagen.php` (8myvc 21629bfd), sólo para los orígenes de
  /// `IMAGENES_ORIGENES`.
  ///
  /// Lanza si la petición ni siquiera se pudo hacer —sin red, o un colegio
  /// cuyo `ver-imagen.php` aún no contesta CORS—: quien llama vuelve entonces
  /// al `<img>` de siempre. Tras un 403 renueva la credencial y reintenta una
  /// vez.
  Future<Uint8List?> bytesDe(String url) {
    final ya = _bytes.remove(url);
    if (ya != null) return _bytes[url] = ya; // Al final: la más reciente.

    final enCurso = _bajar(url);
    _bytes[url] = enCurso;
    if (_bytes.length > _tope) {
      final vieja = _bytes.keys.first;
      _bytes.remove(vieja);
      _listos.remove(vieja);
    }
    // Un fallo no se guarda como imagen, pero su servidor queda apartado
    // hasta la próxima credencial: en la web no se distingue un colegio sin
    // CORS de uno sin red, y sin apartarlo cada repintado lo volvería a pedir.
    enCurso.catchError((_) {
      if (identical(_bytes[url], enCurso)) _bytes.remove(url);
      _sinDescarga.add(Uri.tryParse(url)?.origin ?? url);
      return null;
    });
    return enCurso;
  }

  Future<Uint8List?> _bajar(String url) async {
    await asegurar();
    var res = await _pedirBytes(url);
    if (res.statusCode == 403) {
      await renovarTrasRechazo();
      res = await _pedirBytes(url);
    }
    if (res.statusCode == 200) {
      if (_bytes.containsKey(url)) _listos[url] = res.bodyBytes;
      return res.bodyBytes;
    }
    _negadas.add(url);
    return null;
  }

  /// Las que dieron null: con una credencial nueva se vuelven a pedir, por si
  /// el no era por no tenerla.
  final Set<String> _negadas = {};

  /// Las ya bajadas, para pintarlas en el primer cuadro: un `FutureBuilder`
  /// pasa un cuadro esperando aunque el futuro ya esté resuelto, y en una
  /// lista que se desplaza eso es un parpadeo de iniciales en cada fila.
  final Map<String, Uint8List> _listos = {};

  Uint8List? bytesListos(String url) => _listos[url];

  final Set<String> _sinDescarga = {};

  /// False si una descarga a ese servidor ya falló: se pinta con `<img>`.
  bool puedeBajar(String url) =>
      !_sinDescarga.contains(Uri.tryParse(url)?.origin ?? url);

  Future<http.Response> _pedirBytes(String url) {
    final valor = _valor;
    return http.get(Uri.parse(url),
        headers: valor == null ? const {} : {cabecera: valor});
  }

  /// Al salir: la del que se fue no puede pintar fotos al que entra.
  void olvidar() {
    final habia = _valor != null;
    _valor = null;
    _caduca = null;
    _ultimaPorRechazo = null;
    _bytes.clear();
    _listos.clear();
    _negadas.clear();
    _sinDescarga.clear();
    if (habia) notifyListeners();
  }

  /// Sólo para las pruebas.
  @visibleForTesting
  void fijar(String valor, DateTime caduca) {
    _valor = valor;
    _caduca = caduca;
    notifyListeners();
  }
}
