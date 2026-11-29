import 'dart:convert';

import 'package:myvc_flutter/Http/MensajesDelServidor.dart';
import 'package:myvc_flutter/Http/Server.dart';
import 'package:myvc_flutter/Utils/JsonBackend.dart';

/// «Datos de mi hijo»: los datos personales de un alumno, vistos por su
/// acudiente o por él mismo, y el pedido de corregirlos.
///
/// Contrato: `8myvc/docs/migracion/57-datos-de-mi-hijo.md` (28 nov 2026),
/// desplegado en los diecisiete con `a9bad9aa`. La corrección **no cambia el
/// dato**: deja un pedido que secretaría aprueba o rechaza campo a campo.

/// Uno de los doce datos de la pantalla.
class CampoDelAlumno {
  const CampoDelAlumno(
    this.clave,
    this.etiqueta,
    this.seccion, {
    this.tipo = TipoDeCampo.texto,
  });

  /// La clave en `datos` y en el cuerpo de la corrección.
  final String clave;
  final String etiqueta;
  final String seccion;
  final TipoDeCampo tipo;
}

enum TipoDeCampo { texto, numero, telefono, correo, tipoDoc, estrato }

/// Los doce, en el orden en que se enseñan. Son exactamente los que acepta
/// `PUT …/datos/correccion`: una clave de más es un 422 que no guarda nada,
/// ni siquiera las válidas.
const camposDelAlumno = <CampoDelAlumno>[
  CampoDelAlumno('tipo_doc', 'Tipo de documento', 'Identidad',
      tipo: TipoDeCampo.tipoDoc),
  CampoDelAlumno('documento', 'Número de documento', 'Identidad',
      tipo: TipoDeCampo.numero),
  CampoDelAlumno('tipo_sangre', 'Tipo de sangre', 'Salud'),
  CampoDelAlumno('eps', 'EPS', 'Salud'),
  CampoDelAlumno('celular', 'Celular', 'Contacto', tipo: TipoDeCampo.telefono),
  CampoDelAlumno('telefono', 'Teléfono fijo', 'Contacto',
      tipo: TipoDeCampo.telefono),
  CampoDelAlumno('email', 'Correo', 'Contacto', tipo: TipoDeCampo.correo),
  CampoDelAlumno('facebook', 'Facebook', 'Contacto'),
  CampoDelAlumno('direccion', 'Dirección', 'Vivienda'),
  CampoDelAlumno('barrio', 'Barrio', 'Vivienda'),
  CampoDelAlumno('estrato', 'Estrato', 'Vivienda', tipo: TipoDeCampo.estrato),
  CampoDelAlumno('religion', 'Religión', 'Otros'),
];

CampoDelAlumno? campoPorClave(String clave) {
  for (final c in camposDelAlumno) {
    if (c.clave == clave) return c;
  }
  return null;
}

class TipoDeDocumento {
  const TipoDeDocumento(this.id, this.tipo, this.abrev);

  final int id;
  final String tipo;
  final String? abrev;
}

/// Un pedido abierto sobre el alumno, lo haya hecho quien lo haya hecho: el
/// acudiente ve lo que pidió el alumno, y al revés.
class PedidoDeCorreccion {
  const PedidoDeCorreccion({
    required this.askedId,
    required this.pedidoEn,
    required this.porTipo,
    required this.porNombre,
    required this.campos,
  });

  final int askedId;
  final DateTime? pedidoEn;

  /// `Acudiente` o `Alumno`.
  final String? porTipo;
  final String? porNombre;

  /// Sólo lo que sigue sin responder, con el valor pedido.
  final Map<String, String> campos;
}

/// Un campo respondido en los últimos 30 días. Sin motivo: rechazar no lo pide.
class CorreccionResuelta {
  const CorreccionResuelta({
    required this.campo,
    required this.valorPedido,
    required this.aprobado,
    required this.resueltoEn,
  });

  final String campo;
  final String? valorPedido;
  final bool aprobado;

  /// La última vez que se tocó el pedido, no la hora exacta de este campo.
  final DateTime? resueltoEn;
}

class DatosDeMiHijo {
  const DatosDeMiHijo({
    required this.alumnoId,
    required this.nombres,
    required this.apellidos,
    required this.datos,
    required this.tiposDoc,
    required this.pendientes,
    required this.resueltos,
  });

  final int alumnoId;
  final String nombres;
  final String? apellidos;

  /// Los doce, como texto; null si el colegio no lo tiene.
  final Map<String, String?> datos;
  final List<TipoDeDocumento> tiposDoc;
  final List<PedidoDeCorreccion> pendientes;
  final List<CorreccionResuelta> resueltos;

  String get nombreCompleto =>
      [nombres, apellidos].whereType<String>().join(' ').trim();

  /// Cómo se lee un valor: el tipo de documento por su nombre y no por su id.
  String? legible(String clave, String? valor) {
    if (valor == null || valor.trim().isEmpty) return null;
    if (clave == 'tipo_doc') {
      final id = int.tryParse(valor);
      for (final t in tiposDoc) {
        if (t.id == id) return t.tipo;
      }
    }
    return valor;
  }

  /// El valor pedido más reciente para [clave], si hay alguno abierto.
  PedidoDeCorreccion? pedidoAbiertoDe(String clave) {
    PedidoDeCorreccion? ultimo;
    for (final p in pendientes) {
      if (!p.campos.containsKey(clave)) continue;
      if (ultimo == null ||
          (p.pedidoEn != null &&
              (ultimo.pedidoEn == null ||
                  p.pedidoEn!.isAfter(ultimo.pedidoEn!)))) {
        ultimo = p;
      }
    }
    return ultimo;
  }

  factory DatosDeMiHijo.fromJson(Map json) {
    final alumno = json['alumno'] is Map ? json['alumno'] as Map : const {};
    final crudos = json['datos'] is Map ? json['datos'] as Map : const {};

    return DatosDeMiHijo(
      alumnoId: enteroO(alumno['id']),
      nombres: texto(alumno['nombres']) ?? '',
      apellidos: texto(alumno['apellidos']),
      datos: {
        for (final c in camposDelAlumno) c.clave: texto(crudos[c.clave]),
      },
      tiposDoc: [
        for (final t in (json['tipos_doc'] as List? ?? const []))
          if (t is Map && entero(t['id']) != null)
            TipoDeDocumento(
                entero(t['id'])!, texto(t['tipo']) ?? '', texto(t['abrev'])),
      ],
      pendientes: [
        for (final p in (json['pendientes'] as List? ?? const []))
          if (p is Map)
            PedidoDeCorreccion(
              askedId: enteroO(p['asked_id']),
              pedidoEn: _hora(p['pedido_en']),
              porTipo: p['pedido_por'] is Map
                  ? texto((p['pedido_por'] as Map)['tipo'])
                  : null,
              porNombre: p['pedido_por'] is Map
                  ? texto((p['pedido_por'] as Map)['nombre'])
                  : null,
              campos: {
                if (p['campos'] is Map)
                  for (final e in (p['campos'] as Map).entries)
                    if (texto(e.value) != null) '${e.key}': texto(e.value)!,
              },
            ),
      ],
      resueltos: [
        for (final r in (json['resueltos_recientes'] as List? ?? const []))
          if (r is Map && texto(r['campo']) != null)
            CorreccionResuelta(
              campo: texto(r['campo'])!,
              valorPedido: texto(r['valor_pedido']),
              aprobado: r['estado'] == 'aprobado',
              resueltoEn: _hora(r['resuelto_en']),
            ),
      ],
    );
  }
}

/// «2026-11-28 15:02:11», ya en hora de Bogotá: se lee como hora local.
DateTime? _hora(dynamic valor) {
  final t = texto(valor);
  return t == null ? null : DateTime.tryParse(t.replaceFirst(' ', 'T'));
}

String rutaDeDatos(int alumnoId) => '/mis-hijos/$alumnoId/datos';

/// `GET mis-hijos/{alumno_id}/datos`.
///
/// El 403 no distingue «no existe» de «no es tuyo», a propósito del backend.
Future<DatosDeMiHijo> traerDatosDeMiHijo(Server server, int alumnoId) async {
  final res = await server.get(rutaDeDatos(alumnoId));

  if (res.statusCode == 200) {
    final leido = jsonDecode(res.body);
    if (leido is Map) return DatosDeMiHijo.fromJson(leido);
    throw FalloDelServidor(res.statusCode as int);
  }

  if (res.statusCode == 403) {
    throw FalloDelServidor(403,
        jsonEncode({'message': 'No puedes ver los datos de este alumno.'}));
  }

  throw FalloDelServidor.de(res);
}

enum ResultadoDeCorreccion { enviada, sinCambios, sinCuenta, invalida, fallo }

/// Lo que contestó la corrección. [errores] trae, por clave, los campos que el
/// servidor rechazó en un 422.
typedef RespuestaDeCorreccion = ({
  ResultadoDeCorreccion resultado,
  String? mensaje,
  Set<String> errores,
});

/// `PUT mis-hijos/{alumno_id}/datos/correccion`, con sólo lo que cambió.
///
/// `estrato` y `tipo_doc` van como número: el servidor los valida `integer`.
Future<RespuestaDeCorreccion> pedirCorreccion(
  Server server,
  int alumnoId,
  Map<String, String> cambios,
) async {
  final cuerpo = <String, dynamic>{
    for (final e in cambios.entries)
      e.key: (e.key == 'estrato' || e.key == 'tipo_doc')
          ? (int.tryParse(e.value.trim()) ?? e.value.trim())
          : e.value.trim(),
  };

  final res = await server.put('${rutaDeDatos(alumnoId)}/correccion', cuerpo);
  final int codigo = res.statusCode;

  if (codigo == 200) {
    final leido = _mapa(res.body);
    final hechos = leido?['cambios'];
    final vacio = hechos is! Map || hechos.isEmpty;
    return (
      resultado: vacio
          ? ResultadoDeCorreccion.sinCambios
          : ResultadoDeCorreccion.enviada,
      mensaje: null,
      errores: const <String>{},
    );
  }

  if (codigo == 409) {
    return (
      resultado: ResultadoDeCorreccion.sinCuenta,
      mensaje: loQueDijoElServidor(res.body) ??
          'Este alumno no tiene usuario en la plataforma: pide la corrección '
              'en secretaría.',
      errores: const <String>{},
    );
  }

  if (codigo == 422) {
    final errores = _mapa(res.body)?['errors'];
    return (
      resultado: ResultadoDeCorreccion.invalida,
      // Los textos de `errors` salen de la validación de Laravel, que en el
      // colegio está en inglés: se marca el campo y la frase la pone la app.
      mensaje: 'El colegio no aceptó algunos datos. Revisa los marcados.',
      errores: errores is Map
          ? {for (final k in errores.keys) '$k'}
          : const <String>{},
    );
  }

  return (
    resultado: ResultadoDeCorreccion.fallo,
    mensaje: noSePudo('enviar el pedido', codigo, res.body),
    errores: const <String>{},
  );
}

Map? _mapa(dynamic cuerpo) {
  try {
    final leido = jsonDecode('$cuerpo');
    return leido is Map ? leido : null;
  } catch (_) {
    return null;
  }
}

/// La misma validación del servidor, para no gastar un viaje en un 422.
/// Devuelve la frase del primer problema, o null si el valor sirve.
String? problemaDelValor(CampoDelAlumno campo, String valor) {
  final v = valor.trim();
  if (v.isEmpty) {
    return 'No se puede dejar vacío: es una corrección, no un borrado.';
  }
  if (v.length > 255) return 'Es demasiado largo.';

  switch (campo.tipo) {
    case TipoDeCampo.correo:
      final forma = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
      return forma.hasMatch(v) ? null : 'No parece un correo.';
    case TipoDeCampo.estrato:
      final n = int.tryParse(v);
      return (n != null && n >= 1 && n <= 6) ? null : 'Va de 1 a 6.';
    default:
      return null;
  }
}
