import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:myvc_flutter/Http/RecogidaApi.dart';
import 'package:myvc_flutter/Http/Server.dart';
import 'package:myvc_flutter/Models/RecogidaModel.dart';
import 'package:myvc_flutter/Utils/FechaServidor.dart';
import 'package:myvc_flutter/Widgets/AvatarPersona.dart';
import 'package:myvc_flutter/Widgets/PalabraBilingue.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

/// «QUIÉN LO RECOGE», para la familia, dentro de «Datos de mi hijo» (17 dic
/// 2026). Lo mismo que la web (`app2/src/app/comunes/recogida/`):
///
/// - «Mi código»: el QR que muestra en la puerta, y «Cambiar código» si se
///   perdió o se reenvió (el anterior deja de servir).
/// - La lista: sus acudientes y quien sólo recoge. La familia manda sobre
///   estos últimos; dar otra vez el permiso pregunta hasta cuándo.
/// - «Enviar código»: el QR propio de quien sólo recoge, como imagen, por el
///   menú de compartir del teléfono. Sirve mientras tenga permiso.
/// - «Autorizar a otra persona».
///
/// Con un backend sin la recogida (404) la sección no sale.
class QuienLoRecoge extends StatefulWidget {
  const QuienLoRecoge({super.key, required this.server, required this.alumnoId, required this.alumno});

  final Server server;
  final int alumnoId;

  /// El nombre del niño, para las frases.
  final String alumno;

  @override
  State<QuienLoRecoge> createState() => _QuienLoRecogeState();
}

class _QuienLoRecogeState extends State<QuienLoRecoge> {
  QuienRecoge? _datos;
  String? _error;
  bool _noExiste = false;
  bool _verCodigo = false;
  bool _cambiandoCodigo = false;
  int? _cambiando;

  String get _alumno => widget.alumno.isEmpty ? 'tu hijo' : widget.alumno;

  @override
  void initState() {
    super.initState();
    _traer();
  }

  @override
  void didUpdateWidget(QuienLoRecoge viejo) {
    super.didUpdateWidget(viejo);
    if (viejo.alumnoId != widget.alumnoId) {
      _datos = null;
      _verCodigo = false;
      _traer();
    }
  }

  Future<void> _traer() async {
    setState(() => _error = null);
    try {
      final d = await traerQuienRecoge(widget.server, widget.alumnoId);
      if (mounted) {
        setState(() {
          _datos = d;
          _noExiste = d == null;
        });
      }
    } catch (err) {
      if (mounted) setState(() => _error = '$err'.replaceFirst('Exception: ', ''));
    }
  }

  void _aviso(String texto) => ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(texto)));

  Future<void> _alTocarInterruptor(PersonaQueRecoge p) async {
    if (_cambiando != null) return;
    // Dar el permiso siempre pregunta hasta cuándo; quitarlo no.
    if (p.permiso != PermisoDeRecogida.si) {
      final n = await showModalBottomSheet<PersonaQueRecoge>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => _HojaHastaCuando(server: widget.server, persona: p, alumno: _alumno),
      );
      if (n != null && mounted) setState(() => _datos = _datos?.conPersona(n));
      return;
    }
    setState(() => _cambiando = p.parentescoId);
    final r = await cambiarPermiso(widget.server, parentescoId: p.parentescoId, puedeRecoger: false);
    if (!mounted) return;
    setState(() {
      _cambiando = null;
      if (r.ok) _datos = _datos?.conPersona(r.dato!);
    });
    if (!r.ok) _aviso(r.error!);
  }

  Future<void> _otroCodigo() async {
    final si = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Cambiar tu código?'),
        content: const Text('El código de ahora deja de abrir la puerta, también si alguien tiene una foto de él. Sirve para todos tus hijos.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const TextoBilingue('Dejarlo')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const TextoBilingue('Cambiarlo')),
        ],
      ),
    );
    if (si != true) return;
    setState(() => _cambiandoCodigo = true);
    final r = await cambiarMiCodigo(widget.server);
    if (!mounted) return;
    setState(() {
      _cambiandoCodigo = false;
      if (r.ok) _datos = _datos?.conCodigo(r.dato!);
    });
    _aviso(r.ok ? 'Listo: tu código es otro. El anterior ya no sirve.' : r.error!);
  }

  Future<void> _enviar(PersonaQueRecoge p) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => _HojaEnviarCodigo(persona: p, alumno: _alumno),
      );

  Future<void> _agregar() async {
    final p = await showModalBottomSheet<PersonaQueRecoge>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _HojaAgregarPersona(server: widget.server, alumnoId: widget.alumnoId, alumno: _alumno),
    );
    if (p == null || !mounted) return;
    _aviso('${p.nombre} ya está en la lista de portería.');
    _traer();
  }

  @override
  Widget build(BuildContext context) {
    if (_noExiste) return const SizedBox.shrink();
    final tema = Theme.of(context);
    final d = _datos;

    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextoBilingue('Quién lo recoge',
                      estilo: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600), conAltavoz: true),
                ),
                if (d?.miCodigo != null)
                  TextButton.icon(
                    onPressed: () => setState(() => _verCodigo = !_verCodigo),
                    icon: const Icon(Icons.qr_code_2),
                    label: TextoBilingue(_verCodigo ? 'Ocultar mi código' : 'Mi código'),
                  ),
              ],
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Expanded(child: Text(_error!, style: TextStyle(color: tema.colorScheme.error))),
                    TextButton(onPressed: _traer, child: const TextoBilingue('Reintentar')),
                  ],
                ),
              )
            else if (d == null)
              const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))
            else ...[
              if (_verCodigo && d.miCodigo != null) _miCodigo(d.miCodigo!),
              for (final p in d.personas) _persona(p),
              const SizedBox(height: 4),
              Text('El permiso de otro acudiente lo cambia el colegio.', style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700)),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: _agregar,
                  icon: const Icon(Icons.person_add_alt),
                  label: const TextoBilingue('Autorizar a otra persona'),
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                ),
              ),
              if (d.salidas.isNotEmpty) ...[
                const SizedBox(height: 14),
                TextoBilingue('Últimas salidas', estilo: tema.textTheme.titleSmall, conAltavoz: true),
                for (final s in d.salidas.take(5))
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '${diaEnPalabras(s.fechaHora == null ? null : fechaParaElServidor(s.fechaHora!))}'
                      '${s.fechaHora == null ? '' : ', ${formatoHora12(s.fechaHora!)}'} · ${s.nombre}',
                      style: TextStyle(color: Colors.grey.shade800),
                    ),
                  ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _miCodigo(String codigo) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            QrImageView(data: codigo, size: 190, backgroundColor: Colors.white, errorCorrectionLevel: QrErrorCorrectLevel.M),
            const SizedBox(height: 6),
            Text(codigo, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: 0.6)),
            const SizedBox(height: 4),
            Text('Muéstralo en la puerta al llegar. Es personal: no lo reenvíes.',
                textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade700)),
            TextButton.icon(
              onPressed: _cambiandoCodigo ? null : _otroCodigo,
              icon: _cambiandoCodigo
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.refresh),
              label: const TextoBilingue('Cambiar código'),
            ),
          ],
        ),
      );

  Widget _persona(PersonaQueRecoge p) {
    final color = switch (p.permiso) {
      PermisoDeRecogida.si => Colors.green.shade800,
      PermisoDeRecogida.sinConfirmar => Colors.orange.shade900,
      _ => Colors.red.shade800,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AvatarPersona(fotoNombre: p.foto, nombre: p.nombre, radio: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.soyYo ? '${p.nombre} (tú)' : p.nombre, style: const TextStyle(fontWeight: FontWeight.w600)),
                Text('${p.parentesco ?? 'Acudiente'}${p.soloRecoge ? ' · sólo recoge' : ''}',
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade700)),
                Text(p.permisoEnPalabras, style: TextStyle(fontSize: 13, color: color)),
                if (p.codigo != null)
                  TextButton.icon(
                    onPressed: () => _enviar(p),
                    icon: const Icon(Icons.qr_code_2, size: 18),
                    label: const TextoBilingue('Enviar código'),
                    style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 36), alignment: Alignment.centerLeft),
                  ),
              ],
            ),
          ),
          if (p.puedoCambiar)
            _cambiando == p.parentescoId
                ? const Padding(padding: EdgeInsets.all(12), child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)))
                : Switch(
                    value: p.permiso == PermisoDeRecogida.si,
                    onChanged: (_) => _alTocarInterruptor(p),
                  ),
        ],
      ),
    );
  }
}

// ── Hasta cuándo ─────────────────────────────────────────────────────────────

enum _Plazo { hoy, manana, dia, siempre }

const _textoDelPlazo = {
  _Plazo.hoy: 'Sólo hoy',
  _Plazo.manana: 'Hasta mañana',
  _Plazo.dia: 'Hasta un día',
  _Plazo.siempre: 'Siempre',
};

/// `null` es «Siempre».
String? _diaDelPlazo(_Plazo p, DateTime? elegido) => switch (p) {
      _Plazo.siempre => null,
      _Plazo.hoy => fechaParaElServidor(DateTime.now()),
      _Plazo.manana => fechaParaElServidor(DateTime.now().add(const Duration(days: 1))),
      _Plazo.dia => elegido == null ? null : fechaParaElServidor(elegido),
    };

/// Los cuatro plazos y, con «Hasta un día», el día elegido.
class _ElegirPlazo extends StatelessWidget {
  const _ElegirPlazo({required this.plazo, required this.dia, required this.alCambiar});

  final _Plazo? plazo;
  final DateTime? dia;
  final void Function(_Plazo plazo, DateTime? dia) alCambiar;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in _Plazo.values)
              ChoiceChip(
                label: TextoBilingue(_textoDelPlazo[p]!),
                selected: plazo == p,
                onSelected: (_) async {
                  if (p != _Plazo.dia) return alCambiar(p, null);
                  final hoy = DateTime.now();
                  final d = await showDatePicker(
                    context: context,
                    firstDate: DateTime(hoy.year, hoy.month, hoy.day),
                    lastDate: hoy.add(const Duration(days: 366)),
                    initialDate: dia ?? hoy.add(const Duration(days: 2)),
                    helpText: 'Hasta qué día',
                  );
                  if (d != null) alCambiar(p, d);
                },
              ),
          ],
        ),
        if (plazo == _Plazo.dia && dia != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Hasta el ${diaEnPalabras(fechaParaElServidor(dia!))}, incluido.', style: TextStyle(color: Colors.grey.shade700)),
          ),
      ],
    );
  }
}

class _HojaHastaCuando extends StatefulWidget {
  const _HojaHastaCuando({required this.server, required this.persona, required this.alumno});

  final Server server;
  final PersonaQueRecoge persona;
  final String alumno;

  @override
  State<_HojaHastaCuando> createState() => _HojaHastaCuandoState();
}

class _HojaHastaCuandoState extends State<_HojaHastaCuando> {
  _Plazo? _plazo;
  DateTime? _dia;
  bool _guardando = false;
  String? _fallo;

  bool get _completo => _plazo != null && (_plazo != _Plazo.dia || _dia != null) && !_guardando;

  Future<void> _guardar() async {
    setState(() {
      _guardando = true;
      _fallo = null;
    });
    final r = await cambiarPermiso(widget.server,
        parentescoId: widget.persona.parentescoId, puedeRecoger: true, recogeHasta: _diaDelPlazo(_plazo!, _dia));
    if (!mounted) return;
    if (r.ok) return Navigator.pop(context, r.dato);
    setState(() {
      _guardando = false;
      _fallo = r.error;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('¿Hasta cuándo puede recoger ${widget.persona.nombre} a ${widget.alumno}?',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            if (_fallo != null)
              Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_fallo!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
            _ElegirPlazo(plazo: _plazo, dia: _dia, alCambiar: (p, d) => setState(() {
                  _plazo = p;
                  _dia = d;
                })),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _completo ? _guardar : null,
              style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
              child: _guardando
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const TextoBilingue('Dar permiso'),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Enviar código ────────────────────────────────────────────────────────────

/// El código de quien sólo recoge: la tarjeta (QR, código, nombre, hasta
/// cuándo) se envía como imagen por el menú de compartir del teléfono.
class _HojaEnviarCodigo extends StatefulWidget {
  const _HojaEnviarCodigo({required this.persona, required this.alumno});

  final PersonaQueRecoge persona;
  final String alumno;

  @override
  State<_HojaEnviarCodigo> createState() => _HojaEnviarCodigoState();
}

class _HojaEnviarCodigoState extends State<_HojaEnviarCodigo> {
  final _tarjeta = GlobalKey();
  bool _enviando = false;
  bool _copiado = false;

  PersonaQueRecoge get p => widget.persona;
  String get _codigo => p.codigo ?? '';
  String get _vigencia => p.recogeHasta != null ? 'Sirve hasta el ${diaEnPalabras(p.recogeHasta)}' : 'Sirve mientras tenga permiso';

  String get _mensaje => '${p.primerNombre}: con este código recoges a ${widget.alumno} en el colegio. '
      'Muéstralo en la puerta con tu documento. Código: $_codigo. $_vigencia.';

  Future<void> _compartir() async {
    setState(() => _enviando = true);
    // El iPad abre el menú junto a esto: hay que medirlo antes de esperar nada.
    final caja = context.findRenderObject() as RenderBox?;
    try {
      final borde = _tarjeta.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      final imagen = await borde?.toImage(pixelRatio: 3);
      final png = await imagen?.toByteData(format: ui.ImageByteFormat.png);
      await SharePlus.instance.share(ShareParams(
        text: _mensaje,
        files: png == null ? null : [XFile.fromData(png.buffer.asUint8List(), mimeType: 'image/png', name: '$_codigo.png')],
        sharePositionOrigin: caja == null ? null : caja.localToGlobal(Offset.zero) & caja.size,
      ));
    } catch (_) {
      // Sin menú para compartir, queda «Copiar mensaje».
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Future<void> _copiar() async {
    await Clipboard.setData(ClipboardData(text: _mensaje));
    if (!mounted) return;
    setState(() => _copiado = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiado = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Código de ${p.nombre}', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            // Lo que se ve al abrirlo en el chat.
            RepaintBoundary(
              key: _tarjeta,
              child: Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  children: [
                    Text('Para recoger a ${widget.alumno}',
                        textAlign: TextAlign.center, style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    QrImageView(data: _codigo, size: 210, backgroundColor: Colors.white, errorCorrectionLevel: QrErrorCorrectLevel.M),
                    Text(_codigo, style: const TextStyle(color: Colors.black, fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: 0.8)),
                    const SizedBox(height: 4),
                    Text(p.nombre, style: const TextStyle(color: Colors.black87)),
                    Text('$_vigencia · con documento', style: const TextStyle(color: Colors.black54, fontSize: 13)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text('Envíaselo a ${p.primerNombre}. Lo muestra en la puerta con su documento y sólo sirve para recoger a ${widget.alumno}.',
                style: TextStyle(color: Colors.grey.shade700)),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _enviando ? null : _compartir,
              icon: _enviando
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.share),
              label: const TextoBilingue('Enviar código'),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _copiar,
              icon: Icon(_copiado ? Icons.check : Icons.copy),
              label: TextoBilingue(_copiado ? 'Mensaje copiado' : 'Copiar mensaje'),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Autorizar a otra persona ─────────────────────────────────────────────────

const _parentescos = ['Abuela', 'Abuelo', 'Tía', 'Tío', 'Hermana', 'Hermano', 'Niñera', 'Transporte', 'Otro'];

class _HojaAgregarPersona extends StatefulWidget {
  const _HojaAgregarPersona({required this.server, required this.alumnoId, required this.alumno});

  final Server server;
  final int alumnoId;
  final String alumno;

  @override
  State<_HojaAgregarPersona> createState() => _HojaAgregarPersonaState();
}

class _HojaAgregarPersonaState extends State<_HojaAgregarPersona> {
  final _nombre = TextEditingController();
  final _documento = TextEditingController();
  final _celular = TextEditingController();
  final _otro = TextEditingController();
  String? _parentesco;
  _Plazo _plazo = _Plazo.siempre;
  DateTime? _dia;
  bool _guardando = false;
  String? _fallo;

  @override
  void initState() {
    super.initState();
    for (final c in [_nombre, _documento, _celular, _otro]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in [_nombre, _documento, _celular, _otro]) {
      c.dispose();
    }
    super.dispose();
  }

  String get _queEs => _parentesco == 'Otro' ? _otro.text.trim() : (_parentesco ?? '');

  bool get _completo =>
      _nombre.text.trim().isNotEmpty && _documento.text.trim().isNotEmpty && _queEs.isNotEmpty && (_plazo != _Plazo.dia || _dia != null) && !_guardando;

  Future<void> _guardar() async {
    setState(() {
      _guardando = true;
      _fallo = null;
    });
    // «Rosa Elena Gil Ruiz» → nombres y apellidos; con tres palabras, la primera es el nombre.
    final partes = _nombre.text.trim().split(RegExp(r'\s+'));
    final corte = partes.length >= 4 ? 2 : 1;
    final r = await agregarPersona(
      widget.server,
      alumnoId: widget.alumnoId,
      nombres: partes.take(corte).join(' '),
      apellidos: partes.skip(corte).join(' '),
      documento: _documento.text.trim(),
      celular: _celular.text.trim(),
      parentesco: _queEs,
      recogeHasta: _diaDelPlazo(_plazo, _dia),
    );
    if (!mounted) return;
    if (r.ok) return Navigator.pop(context, r.dato);
    setState(() {
      _guardando = false;
      _fallo = r.error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('¿Quién más puede recoger a ${widget.alumno}?', style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text('Sólo queda en la lista de portería: no tendrá cuenta ni verá notas o informes.', style: TextStyle(color: Colors.grey.shade700)),
              if (_fallo != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_fallo!, style: TextStyle(color: tema.colorScheme.error))),
              const SizedBox(height: 12),
              TextField(
                controller: _nombre,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Nombre completo', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _documento,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Documento', helperText: 'Portería lo compara al entregar.', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _celular,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Celular (opcional)', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 14),
              TextoBilingue('Qué es del estudiante', estilo: tema.textTheme.titleSmall, conAltavoz: true),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final q in _parentescos)
                    ChoiceChip(label: TextoBilingue(q), selected: _parentesco == q, onSelected: (_) => setState(() => _parentesco = q)),
                ],
              ),
              if (_parentesco == 'Otro')
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: TextField(controller: _otro, decoration: const InputDecoration(labelText: 'Escribe qué es', border: OutlineInputBorder())),
                ),
              const SizedBox(height: 14),
              TextoBilingue('Hasta cuándo', estilo: tema.textTheme.titleSmall, conAltavoz: true),
              const SizedBox(height: 6),
              _ElegirPlazo(plazo: _plazo, dia: _dia, alCambiar: (p, d) => setState(() {
                    _plazo = p;
                    _dia = d;
                  })),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _completo ? _guardar : null,
                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                child: _guardando
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const TextoBilingue('Agregar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
