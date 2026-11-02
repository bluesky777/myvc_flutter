/// Lo que le falta al alumno, o a cada hijo del acudiente: `GET bib/pendientes`
/// (8myvc, 1 nov 2026). Lecciones de la Biblioteca asignadas en el periodo
/// actual, ya publicadas, sin estudiar o practicar, y actividades abiertas sin
/// entregar. El backend decide qué está «en la fecha».
///
/// La app no abre lecciones (no hay lector ni WebView todavía; ver
/// myvc_biblioteca/encargos/actividades-y-lecciones.md): sólo las recuerda.
/// El título de la lección no lo sabe el backend —guarda el id— y sale del
/// índice del curso en la Biblioteca, que sólo atiende con el Referer de un
/// colegio (encargos/seguridad-biblioteca.md); sin él, la lección sale con su
/// materia.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:myvc_flutter/Http/Server.dart';
import 'package:myvc_flutter/Utils/JsonBackend.dart';

class LeccionPendiente {
  final int asignacionId;

  /// Con la versión: `mat-6-u1-l02@5`.
  final String leccion;
  final String? materia;
  final int avance;
  final bool estudiada;
  String? titulo;

  LeccionPendiente({
    required this.asignacionId,
    required this.leccion,
    required this.materia,
    required this.avance,
    required this.estudiada,
  });

  String get id => leccion.split('@').first;
  String get curso => id.replaceFirst(RegExp(r'-u\d+-l\d+$'), '');
}

class ActividadPendiente {
  final int id;
  final String titulo;
  final String donde;
  final DateTime? cierra;
  final bool empezada;

  const ActividadPendiente({
    required this.id,
    required this.titulo,
    required this.donde,
    required this.cierra,
    required this.empezada,
  });
}

class PendientesDelAlumno {
  final int alumnoId;
  final String? nombre;
  final List<LeccionPendiente> lecciones;
  final List<ActividadPendiente> actividades;

  const PendientesDelAlumno({
    required this.alumnoId,
    required this.nombre,
    required this.lecciones,
    required this.actividades,
  });

  bool get vacio => lecciones.isEmpty && actividades.isEmpty;
}

const _biblioteca = 'https://biblioteca.micolevirtual.com';

/// Los pendientes, con los títulos de las lecciones si la Biblioteca contesta.
/// Lanza si el backend falla: quien llama decide no pintar nada.
Future<List<PendientesDelAlumno>> traerPendientes(Server server) async {
  final res = await server.get('/bib/pendientes');
  if (res.statusCode >= 300) throw Exception('bib/pendientes ${res.statusCode}');
  final leido = jsonDecode(res.body);
  final alumnos = (leido is Map ? leido['alumnos'] : null);
  if (alumnos is! List) return const [];

  final lista = alumnos.whereType<Map>().map((a) {
    return PendientesDelAlumno(
      alumnoId: enteroO(a['alumno_id']),
      nombre: texto(a['nombre']),
      lecciones: (a['lecciones'] is List ? a['lecciones'] as List : const [])
          .whereType<Map>()
          .map((l) => LeccionPendiente(
                asignacionId: enteroO(l['asignacion_id']),
                leccion: texto(l['leccion']) ?? '',
                materia: texto(l['materia']),
                avance: enteroO(l['avance']),
                estudiada: l['estudiada'] == true,
              ))
          .where((l) => l.leccion.isNotEmpty)
          .toList(),
      actividades: (a['actividades'] is List ? a['actividades'] as List : const [])
          .whereType<Map>()
          .map((x) => ActividadPendiente(
                id: enteroO(x['id']),
                titulo: texto(x['titulo']) ?? 'Actividad',
                donde: texto(x['donde']) ?? '',
                cierra: DateTime.tryParse((texto(x['cierra_at']) ?? '').replaceFirst(' ', 'T')),
                empezada: x['mi_estado'] == 'borrador',
              ))
          .toList(),
    );
  }).where((a) => !a.vacio).toList();

  await _ponerTitulos(lista.expand((a) => a.lecciones).toList());
  return lista;
}

/// Un índice por curso. Si la Biblioteca no contesta, se queda la materia.
Future<void> _ponerTitulos(List<LeccionPendiente> lecciones) async {
  if (lecciones.isEmpty) return;
  final origen = Uri.tryParse(Server.urlServer);
  final referer = origen == null || origen.host.isEmpty ? null : '${origen.scheme}://${origen.host}/';
  for (final curso in lecciones.map((l) => l.curso).toSet()) {
    try {
      final r = await http
          .get(Uri.parse('$_biblioteca/$curso/index.json'), headers: {if (referer != null) 'Referer': referer})
          .timeout(const Duration(seconds: 8));
      if (r.statusCode != 200) continue;
      final ix = jsonDecode(utf8.decode(r.bodyBytes));
      final titulos = <String, String>{};
      for (final u in (ix is Map && ix['unidades'] is List ? ix['unidades'] as List : const [])) {
        for (final l in (u is Map && u['lecciones'] is List ? u['lecciones'] as List : const [])) {
          if (l is Map && l['id'] is String && l['titulo'] is String) titulos[l['id'] as String] = l['titulo'] as String;
        }
      }
      for (final l in lecciones.where((l) => l.curso == curso)) {
        l.titulo = titulos[l.id];
      }
    } catch (_) {
      // Sin red o sin Biblioteca: la lección sale con su materia.
    }
  }
}
