import 'package:flutter/material.dart';
import 'package:myvc_flutter/Http/AuthService.dart';
import 'package:myvc_flutter/Http/PendientesApi.dart';
import 'package:myvc_flutter/Http/Server.dart';
import 'package:myvc_flutter/Utils/Interruptores.dart';

/// «Lo que te falta» en el muro del alumno y del acudiente (Joseth, 1 nov
/// 2026), como en el inicio de la web: lecciones asignadas sin terminar y
/// actividades abiertas sin entregar. Al acudiente, un grupo por hijo. Si no
/// hay nada, o falla, no se pinta: un recordatorio vacío es ruido.
///
/// Las actividades llevan a «Actividades»; las lecciones sólo se recuerdan,
/// porque la app todavía no las abre.
class TarjetaDePendientes extends StatefulWidget {
  const TarjetaDePendientes({super.key, this.servidor});

  final Server? servidor;

  /// Sólo alumno y acudiente.
  static Widget? siToca() {
    final u = AuthService.user;
    return u.esAlumno || u.esAcudiente ? const TarjetaDePendientes() : null;
  }

  @override
  State<TarjetaDePendientes> createState() => _TarjetaDePendientesState();
}

class _TarjetaDePendientesState extends State<TarjetaDePendientes> {
  late final Server server = widget.servidor ?? Server();
  List<PendientesDelAlumno> alumnos = const [];

  @override
  void initState() {
    super.initState();
    traerPendientes(server).then((r) {
      if (mounted) setState(() => alumnos = r);
    }).catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    if (alumnos.isEmpty) return const SizedBox.shrink();
    final acudiente = AuthService.user.esAcudiente;
    final tema = Theme.of(context);
    const tinta = Color(0xFF5A3D00);

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      color: const Color(0xFFFFF8E6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFF5D98B)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(acudiente ? '📌 Lo que les falta' : '📌 Lo que te falta',
                  style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: tinta)),
            ),
            for (final a in alumnos) ...[
              if (acudiente)
                Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 2),
                  child: Text(a.nombre ?? 'Tu acudido',
                      style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700, color: tinta)),
                ),
              for (final x in a.actividades) _fila(context, '📝', x.titulo, _detalleActividad(x), urgente: _urgente(x),
                  alTocar: !acudiente && Interruptores.actividades ? () => Navigator.of(context).pushNamed('/actividades') : null),
              for (final l in a.lecciones) _fila(context, '📖', l.titulo ?? 'Lección de ${l.materia ?? 'la Biblioteca'}', _detalleLeccion(l)),
            ],
          ],
        ),
      ),
    );
  }

  bool _urgente(ActividadPendiente x) => x.cierra != null && x.cierra!.difference(DateTime.now()).inHours <= 48;

  String _detalleActividad(ActividadPendiente x) {
    final partes = <String>[if (x.donde.isNotEmpty) x.donde, if (x.cierra != null) 'cierra ${_cuando(x.cierra!)}', if (x.empezada) 'la empezaste'];
    return partes.join(' · ');
  }

  String _detalleLeccion(LeccionPendiente l) {
    final estado = l.estudiada ? 'falta practicarla' : (l.avance > 0 ? 'vas en ${l.avance} %' : 'sin empezar');
    return '${l.materia ?? 'Lección'} · $estado · se abre en la web';
  }

  String _cuando(DateTime d) {
    final hoy = DateTime.now();
    final dias = DateTime(d.year, d.month, d.day).difference(DateTime(hoy.year, hoy.month, hoy.day)).inDays;
    final hora = '${d.hour % 12 == 0 ? 12 : d.hour % 12}:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'a. m.' : 'p. m.'}';
    if (dias == 0) return 'hoy $hora';
    if (dias == 1) return 'mañana $hora';
    const meses = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];
    return 'el ${d.day} ${meses[d.month - 1]}';
  }

  Widget _fila(BuildContext context, String icono, String titulo, String detalle, {bool urgente = false, VoidCallback? alTocar}) {
    final tema = Theme.of(context);
    final contenido = Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: urgente ? const Border(left: BorderSide(color: Color(0xFFD4380D), width: 3)) : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(child: Text(icono, style: const TextStyle(fontSize: 18))),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: tema.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700, color: const Color(0xFF15304D))),
                if (detalle.isNotEmpty)
                  Text(detalle, style: tema.textTheme.bodySmall?.copyWith(color: const Color(0xFF6B5A33))),
              ],
            ),
          ),
          if (alTocar != null) const Icon(Icons.chevron_right, color: Color(0xFF6B5A33)),
        ],
      ),
    );
    return alTocar == null ? contenido : InkWell(borderRadius: BorderRadius.circular(10), onTap: alTocar, child: contenido);
  }
}
