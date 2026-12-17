import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:myvc_flutter/Http/MensajesDelServidor.dart';
import 'package:myvc_flutter/Http/Server.dart';
import 'package:myvc_flutter/Models/RecogidaModel.dart' show Respuesta;

/// «Mi día» (17 dic 2026): `MiDiaController` del backend, en
/// `routes/api/infancia.php`. Es lo mismo que usa la web
/// (`app2/src/app/datos/infancia.ts` y `comunes/infancia/mi-dia.ts`).
///
/// Qué se pregunta lo dice el grado: `completo` (comida, siesta, baño, ánimo,
/// frase y foto) o `corto` (ánimo, frase y foto). Un grupo con el grado
/// apagado no llega en la lista.

class OpcionDelDia {
  const OpcionDelDia(this.valor, this.corto, this.frase);
  final String valor;
  final String corto;
  final String frase;
}

const comidas = [
  OpcionDelDia('todo', 'Todo', 'Comió todo'),
  OpcionDelDia('poco', 'Poco', 'Comió un poco'),
  OpcionDelDia('nada', 'Nada', 'No quiso comer'),
];
const siestas = [
  OpcionDelDia('no', 'No', 'No durmió siesta'),
  OpcionDelDia('corta', 'Corta', 'Siesta corta'),
  OpcionDelDia('larga', 'Larga', 'Siesta larga'),
];
const animos = [
  OpcionDelDia('feliz', 'Feliz', 'Estuvo feliz'),
  OpcionDelDia('tranquilo', 'Tranquilo', 'Estuvo en calma'),
  OpcionDelDia('sensible', 'Sensible', 'Estuvo sensible, y lo acompañamos'),
];

int _entero(dynamic v) => v is int ? v : int.tryParse('$v') ?? 0;
String? _texto(dynamic v) => v == null || '$v'.isEmpty ? null : '$v';

class DiaDelNino {
  const DiaDelNino({
    required this.id,
    required this.alumnoId,
    this.comida,
    this.siesta,
    this.bano,
    this.animo,
    this.logro,
    this.conFoto = false,
    this.version,
    this.enviadoAt,
    this.abrazo = false,
  });

  final int id;
  final int alumnoId;
  final String? comida;
  final String? siesta;
  final int? bano;
  final String? animo;
  final String? logro;
  final bool conFoto;
  final String? version;
  final String? enviadoAt;
  final bool abrazo;

  bool get enviado => enviadoAt != null;

  /// Lo mismo que exige el servidor para enviar.
  bool get tieneAlgo => comida != null || siesta != null || bano != null || animo != null || (logro ?? '').isNotEmpty || conFoto;

  factory DiaDelNino.fromJson(Map<String, dynamic> j) => DiaDelNino(
        id: _entero(j['id']),
        alumnoId: _entero(j['alumno_id']),
        comida: _texto(j['comida']),
        siesta: _texto(j['siesta']),
        bano: j['bano'] == null ? null : _entero(j['bano']),
        animo: _texto(j['animo']),
        logro: _texto(j['logro']),
        conFoto: j['con_foto'] == true,
        version: _texto(j['version']),
        enviadoAt: _texto(j['enviado_at']),
        abrazo: j['abrazo'] == true,
      );

  /// Para pintar un toque antes de que conteste el servidor.
  DiaDelNino con(Map<String, dynamic> cambios) => DiaDelNino(
        id: id,
        alumnoId: alumnoId,
        comida: cambios.containsKey('comida') ? cambios['comida'] as String? : comida,
        siesta: cambios.containsKey('siesta') ? cambios['siesta'] as String? : siesta,
        bano: cambios.containsKey('bano') ? cambios['bano'] as int? : bano,
        animo: cambios.containsKey('animo') ? cambios['animo'] as String? : animo,
        logro: cambios.containsKey('logro') ? cambios['logro'] as String? : logro,
        conFoto: conFoto,
        version: version,
        enviadoAt: enviadoAt,
        abrazo: abrazo,
      );
}

class AlumnoDeMiDia {
  AlumnoDeMiDia({required this.alumnoId, required this.nombres, required this.apellidos, this.foto, this.alergias, this.dia});
  final int alumnoId;
  final String nombres;
  final String apellidos;
  final String? foto;
  final String? alergias;
  DiaDelNino? dia;

  String get nombreCompleto => '$nombres $apellidos'.trim();

  /// «Andrea», aunque la base lo tenga en mayúsculas: va dentro de una frase.
  String get primerNombre {
    final n = nombres.trim().split(RegExp(r'\s+')).first;
    return n.isEmpty ? n : n[0].toUpperCase() + n.substring(1).toLowerCase();
  }

  factory AlumnoDeMiDia.fromJson(Map<String, dynamic> j) => AlumnoDeMiDia(
        alumnoId: _entero(j['alumno_id']),
        nombres: '${j['nombres'] ?? ''}',
        apellidos: '${j['apellidos'] ?? ''}',
        foto: _texto(j['foto']),
        alergias: _texto(j['alergias']),
        dia: j['dia'] is Map ? DiaDelNino.fromJson(Map<String, dynamic>.from(j['dia'] as Map)) : null,
      );
}

class GrupoDeMiDia {
  const GrupoDeMiDia({required this.id, required this.nombre, this.abrev, required this.forma});
  final int id;
  final String nombre;
  final String? abrev;

  /// `completo` o `corto`.
  final String forma;

  String get etiqueta => abrev == null ? nombre : '($abrev) $nombre';
}

class ElDiaDelGrupo {
  const ElDiaDelGrupo({required this.fecha, required this.grupoId, required this.grupos, required this.alumnos});
  final String fecha;
  final int grupoId;
  final List<GrupoDeMiDia> grupos;
  final List<AlumnoDeMiDia> alumnos;

  GrupoDeMiDia? get grupo => grupos.where((g) => g.id == grupoId).firstOrNull;
  bool get completo => grupo?.forma != 'corto';
}

String _frase(http.Response res, String accion) {
  try {
    final m = jsonDecode(res.body);
    if (m is Map && m['message'] is String && (m['message'] as String).trim().isNotEmpty) return m['message'] as String;
  } catch (_) {}
  return noSePudo(accion, res.statusCode);
}

String fechaParaElServidor(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// `GET mi-dia/grupo?grupo_id=&fecha=`. Sin grupo, el servidor elige el suyo de titular.
Future<ElDiaDelGrupo> traerDiaDelGrupo(Server server, {int? grupoId, required DateTime fecha}) async {
  final q = [if (grupoId != null) 'grupo_id=$grupoId', 'fecha=${fechaParaElServidor(fecha)}'].join('&');
  final http.Response res = await server.get('/mi-dia/grupo?$q');
  if (res.statusCode != 200) throw Exception(_frase(res, 'abrir «Mi día»'));
  final m = jsonDecode(res.body) as Map<String, dynamic>;
  return ElDiaDelGrupo(
    fecha: '${m['fecha']}',
    grupoId: _entero(m['grupo_id']),
    grupos: [
      for (final g in (m['grupos'] as List? ?? const []))
        GrupoDeMiDia(
          id: _entero(g['id']),
          nombre: '${g['nombre'] ?? ''}',
          abrev: _texto(g['abrev']),
          forma: '${g['mi_dia'] ?? 'completo'}',
        ),
    ],
    alumnos: [
      for (final a in (m['alumnos'] as List? ?? const [])) AlumnoDeMiDia.fromJson(Map<String, dynamic>.from(a as Map)),
    ],
  );
}

/// `PUT mi-dia/{alumno_id}`: lo que venga de `comida, siesta, bano, animo, logro`; con `enviar`, llega a la familia.
Future<Respuesta<DiaDelNino>> guardarDia(Server server, int alumnoId, DateTime fecha, Map<String, dynamic> cambios) async {
  try {
    final http.Response res = await server.put('/mi-dia/$alumnoId', {...cambios, 'fecha': fechaParaElServidor(fecha)});
    if (res.statusCode != 200) return Respuesta.mal(_frase(res, 'guardar'));
    return Respuesta.bien(DiaDelNino.fromJson(Map<String, dynamic>.from(jsonDecode(res.body) as Map)));
  } catch (err) {
    return Respuesta.mal('$err'.replaceFirst('Exception: ', ''));
  }
}

/// `POST mi-dia/{alumno_id}/foto` (multipart `file`, `fecha`).
Future<Respuesta<DiaDelNino>> ponerFotoDelDia(Server server, int alumnoId, DateTime fecha, List<int> bytes, String nombreArchivo) async {
  try {
    final res = await server.subirConCampos('/mi-dia/$alumnoId/foto', bytes, nombreArchivo, {'fecha': fechaParaElServidor(fecha)});
    if (res.statusCode != 200) return Respuesta.mal(_frase(res, 'subir la foto'));
    return Respuesta.bien(DiaDelNino.fromJson(Map<String, dynamic>.from(jsonDecode(res.body) as Map)));
  } catch (err) {
    return Respuesta.mal('No se pudo subir la foto: $err');
  }
}

/// `GET mi-dia/foto/{id}`: la foto es privada, va con el token.
Future<Uint8List?> traerFotoDelDia(Server server, int diaId) async {
  try {
    final http.Response res = await server.get('/mi-dia/foto/$diaId');
    return res.statusCode == 200 ? res.bodyBytes : null;
  } catch (_) {
    return null;
  }
}
