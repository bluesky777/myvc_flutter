import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:myvc_flutter/Http/MensajesDelServidor.dart';
import 'package:myvc_flutter/Http/Server.dart';
import 'package:myvc_flutter/Models/RecogidaModel.dart' show Respuesta;

/// El portafolio del niño (17 dic 2026): `AprendizajeController` del backend,
/// en `routes/api/infancia.php`. El docente sube la foto con su título; la
/// familia la ve en su Inicio si `visible_familia`.

class EvidenciaDelPortafolio {
  EvidenciaDelPortafolio({required this.id, required this.titulo, this.fecha, this.visibleFamilia = false, this.quien});
  final int id;
  final String titulo;
  final String? fecha;
  final bool visibleFamilia;
  final String? quien;

  factory EvidenciaDelPortafolio.fromJson(Map<String, dynamic> j) => EvidenciaDelPortafolio(
        id: j['id'] is int ? j['id'] as int : int.tryParse('${j['id']}') ?? 0,
        titulo: '${j['titulo'] ?? ''}',
        fecha: j['fecha']?.toString(),
        visibleFamilia: j['visible_familia'] == true,
        quien: j['quien']?.toString(),
      );
}

String _frase(http.Response res, String accion) {
  try {
    final m = jsonDecode(res.body);
    if (m is Map && m['message'] is String && (m['message'] as String).trim().isNotEmpty) return m['message'] as String;
  } catch (_) {}
  return noSePudo(accion, res.statusCode);
}

/// `GET aprendizaje/{alumno_id}`: lo que ya tiene en el portafolio.
Future<List<EvidenciaDelPortafolio>> traerPortafolio(Server server, int alumnoId) async {
  final http.Response res = await server.get('/aprendizaje/$alumnoId');
  if (res.statusCode != 200) throw Exception(_frase(res, 'traer el portafolio'));
  final m = jsonDecode(res.body) as Map<String, dynamic>;
  return [
    for (final e in (m['evidencias'] as List? ?? const []))
      EvidenciaDelPortafolio.fromJson(Map<String, dynamic>.from(e as Map)),
  ];
}

/// `POST aprendizaje/{alumno_id}/evidencia` con la foto en `file`.
Future<Respuesta<EvidenciaDelPortafolio>> subirEvidencia(
  Server server, {
  required int alumnoId,
  required List<int> bytes,
  required String nombreArchivo,
  required String titulo,
  String? logro,
  required bool visibleFamilia,
}) async {
  try {
    final res = await server.subirConCampos('/aprendizaje/$alumnoId/evidencia', bytes, nombreArchivo, {
      'titulo': titulo,
      if (logro != null && logro.isNotEmpty) 'logro': logro,
      'visible_familia': visibleFamilia ? '1' : '0',
    });
    if (res.statusCode != 200) return Respuesta.mal(_frase(res, 'subir la foto'));
    final m = jsonDecode(res.body);
    final e = m is Map && m['evidencia'] is Map ? m['evidencia'] : m;
    return Respuesta.bien(EvidenciaDelPortafolio.fromJson(Map<String, dynamic>.from(e as Map)));
  } catch (err) {
    return Respuesta.mal('No se pudo subir la foto: $err');
  }
}
