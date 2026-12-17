import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:myvc_flutter/Http/MensajesDelServidor.dart';
import 'package:myvc_flutter/Http/Server.dart';
import 'package:myvc_flutter/Models/RecogidaModel.dart';

/// Quién recoge al niño (17 dic 2026): `routes/api/infancia.php` del backend,
/// `RecogidaController`. La familia usa `recogida/*`; la puerta, `porteria/*`.
/// Las dos rutas están en [Server.rutasQueContestanJson]: el error trae la
/// frase del servidor y se enseña tal cual.

Map<String, dynamic> _mapa(http.Response res) => Map<String, dynamic>.from(jsonDecode(res.body) as Map);

dynamic _campo(http.Response res, String campo) {
  try {
    final cuerpo = jsonDecode(res.body);
    return cuerpo is Map ? cuerpo[campo] : null;
  } catch (_) {
    return null;
  }
}

String _frase(http.Response res, String accion) {
  final mensaje = _campo(res, 'message');
  if (mensaje is String && mensaje.trim().isNotEmpty) return mensaje;
  return noSePudo(accion, res.statusCode);
}

Future<Respuesta<T>> _escribir<T>(Future<dynamic> llamada, String accion, T Function(Map<String, dynamic>) leer) async {
  try {
    final http.Response res = await llamada;
    if (res.statusCode != 200) return Respuesta.mal(_frase(res, accion));
    return Respuesta.bien(leer(_mapa(res)));
  } catch (err) {
    return Respuesta.mal('No se pudo $accion: $err');
  }
}

// ── La familia ───────────────────────────────────────────────────────────────

/// `GET recogida/alumno/{id}`: quién puede recogerlo, mi código y las salidas.
/// `null` si el colegio aún no tiene la recogida (404: backend sin desplegar).
Future<QuienRecoge?> traerQuienRecoge(Server server, int alumnoId) async {
  final http.Response res = await server.get('/recogida/alumno/$alumnoId');
  if (res.statusCode == 404) return null;
  if (res.statusCode != 200) throw Exception(_frase(res, 'traer quién lo recoge'));
  return QuienRecoge.fromJson(_mapa(res));
}

/// `PUT recogida/permiso`. Dar el permiso sin [recogeHasta] es darlo sin fecha.
Future<Respuesta<PersonaQueRecoge>> cambiarPermiso(Server server,
        {required int parentescoId, required bool puedeRecoger, String? recogeHasta}) =>
    _escribir(
      server.put('/recogida/permiso', {
        'parentesco_id': parentescoId,
        'puede_recoger': puedeRecoger,
        if (puedeRecoger) 'recoge_hasta': recogeHasta,
      }),
      'cambiar el permiso',
      PersonaQueRecoge.fromJson,
    );

/// `POST recogida/mi-codigo`: otro código para la puerta; el anterior deja de
/// servir.
Future<Respuesta<String>> cambiarMiCodigo(Server server) => _escribir(
      server.post('/recogida/mi-codigo', <String, dynamic>{}),
      'cambiar el código',
      (m) => '${m['mi_codigo']}',
    );

/// `POST recogida/persona`: alguien que sólo recoge. 409 si ya está.
Future<Respuesta<PersonaQueRecoge>> agregarPersona(
  Server server, {
  required int alumnoId,
  required String nombres,
  required String apellidos,
  required String documento,
  String? celular,
  required String parentesco,
  String? recogeHasta,
}) =>
    _escribir(
      server.post('/recogida/persona', {
        'alumno_id': alumnoId,
        'nombres': nombres,
        'apellidos': apellidos,
        'documento': documento,
        if (celular != null && celular.isNotEmpty) 'celular': celular,
        'parentesco': parentesco,
        'sexo': RegExp(r'a$', caseSensitive: false).hasMatch(parentesco) ? 'F' : 'M',
        'recoge_hasta': recogeHasta,
      }),
      'agregar a la persona',
      PersonaQueRecoge.fromJson,
    );

// ── La puerta ────────────────────────────────────────────────────────────────

/// `GET porteria/recoge/{id}`: el niño elegido en el buscador.
Future<NinoQueSale> traerNinoQueSale(Server server, {required int alumnoId, required String nombre, String? grupo, String? foto}) async {
  final http.Response res = await server.get('/porteria/recoge/$alumnoId');
  if (res.statusCode != 200) throw Exception(_frase(res, 'traer quién lo recoge'));
  final m = _mapa(res);
  return NinoQueSale(
    alumnoId: alumnoId,
    nombre: nombre,
    grupo: grupo,
    foto: foto,
    personas: [
      for (final p in (m['personas'] as List? ?? const [])) PersonaQueRecoge.fromJson(Map<String, dynamic>.from(p as Map)),
    ],
    salida: m['salida'] is Map ? SalidaDeAlumno.fromJson(Map<String, dynamic>.from(m['salida'] as Map)) : null,
    puedeExcepcion: m['puede_excepcion'] == true,
  );
}

/// `POST porteria/recoge-leer`: el código que trae quien recoge → sus niños.
Future<Respuesta<List<NinoQueSale>>> leerCodigoDeRecogida(Server server, String codigo) => _escribir(
      server.post('/porteria/recoge-leer', {'codigo': codigo.trim().toUpperCase()}),
      'leer el código',
      (m) => [for (final a in (m['alumnos'] as List? ?? const [])) NinoQueSale.delCodigo(Map<String, dynamic>.from(a as Map))],
    );

/// `GET porteria/salidas`: las de hoy.
Future<List<SalidaDeAlumno>> traerSalidasDeHoy(Server server) async {
  final http.Response res = await server.get('/porteria/salidas');
  if (res.statusCode != 200) throw Exception(_frase(res, 'traer las salidas'));
  return [
    for (final s in (_mapa(res)['salidas'] as List? ?? const [])) SalidaDeAlumno.fromJson(Map<String, dynamic>.from(s as Map)),
  ];
}

/// `POST porteria/salida`: se lo entrega a esa persona. 422 si no tiene permiso.
Future<Respuesta<SalidaDeAlumno>> entregar(Server server, {required int alumnoId, required int parentescoId}) => _escribir(
      server.post('/porteria/salida', {'alumno_id': alumnoId, 'parentesco_id': parentescoId}),
      'registrar la salida',
      (m) => SalidaDeAlumno.fromJson(Map<String, dynamic>.from(m['salida'] as Map)),
    );

/// `DELETE porteria/salida/{id}`: deshacer la de hoy.
Future<String?> deshacerSalida(Server server, int id) async {
  try {
    final http.Response res = await server.delete('/porteria/salida/$id');
    return res.statusCode == 200 ? null : _frase(res, 'deshacer la salida');
  } catch (err) {
    return 'No se pudo deshacer la salida: $err';
  }
}
