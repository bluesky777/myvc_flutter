import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_zoom_drawer/flutter_zoom_drawer.dart';
import 'package:myvc_flutter/Http/MiDiaApi.dart';
import 'package:myvc_flutter/Http/Server.dart';
import 'package:myvc_flutter/Menu/PantallaConMenu.dart';
import 'package:myvc_flutter/Utils/ElegirParaActividad.dart';
import 'package:myvc_flutter/Widgets/AvatarPersona.dart';
import 'package:myvc_flutter/Widgets/PalabraBilingue.dart';
import 'package:myvc_flutter/Widgets/TituloPantalla.dart';

/// «MI DÍA» DESDE EL CELULAR (17 dic 2026). La misma pantalla de la web
/// (Aula › Mi día): la profesora cuenta cómo le fue a cada niño —comida,
/// siesta, baño, ánimo, una frase y una foto— y la familia lo ve en su Inicio
/// cuando lo envía.
///
/// TODO SE GUARDA AL TOCARLO, y nada sale del colegio hasta «Enviar». Lo ya
/// enviado se puede seguir corrigiendo: la familia ve lo último y no recibe un
/// segundo aviso.
///
/// QUÉ SE PREGUNTA LO DICE EL GRADO: completo, o corto (ánimo, frase y foto).
///
/// En el teléfono la lista es corta —nombre y cómo va— y cada niño se llena
/// en una hoja que sube desde abajo, para que los botones sean grandes.
class MiDiaScreen extends StatefulWidget {
  const MiDiaScreen({super.key, this.server});

  /// Para las pruebas.
  final Server? server;

  @override
  State<MiDiaScreen> createState() => _MiDiaScreenState();
}

class _MiDiaScreenState extends State<MiDiaScreen> {
  late final Server _server = widget.server ?? Server();
  final _drawerController = ZoomDrawerController();

  ElDiaDelGrupo? _datos;
  DateTime _fecha = DateTime.now();
  bool _cargando = true;
  bool _enviandoTodos = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _traer(null);
  }

  @override
  void setState(VoidCallback fn) {
    if (mounted) super.setState(fn);
  }

  bool get _esHoy => fechaParaElServidor(_fecha) == fechaParaElServidor(DateTime.now());

  Future<void> _traer(int? grupoId) async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final d = await traerDiaDelGrupo(_server, grupoId: grupoId, fecha: _fecha);
      setState(() {
        _datos = d;
        _cargando = false;
      });
    } catch (err) {
      setState(() {
        _cargando = false;
        _error = '$err'.replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _elegirFecha() async {
    final hoy = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _fecha,
      firstDate: DateTime(hoy.year - 1),
      lastDate: hoy,
      helpText: '¿De qué día?',
    );
    if (d == null) return;
    _fecha = d;
    _traer(_datos?.grupoId);
  }

  void _avisar(String texto) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  /// Lo de casi todos, de un toque: sólo a quien todavía no tiene nada en ese campo.
  Future<void> _paraTodos(String campo, OpcionDelDia o) async {
    final faltan = (_datos?.alumnos ?? const <AlumnoDeMiDia>[]).where((a) => _valor(a.dia, campo) == null).toList();
    if (faltan.isEmpty) {
      _avisar('Todos tienen ya algo en ${campo == 'animo' ? 'ánimo' : campo}.');
      return;
    }
    var mal = 0;
    await Future.wait(faltan.map((a) async {
      final r = await guardarDia(_server, a.alumnoId, _fecha, {campo: o.valor});
      if (r.ok) {
        setState(() => a.dia = r.dato);
      } else {
        mal++;
      }
    }));
    _avisar(mal == 0
        ? '«${o.corto}» quedó en ${faltan.length} ${faltan.length == 1 ? 'niño' : 'niños'}.'
        : 'No se guardó en $mal de ${faltan.length}. Revisa la señal.');
  }

  Future<void> _enviarTodos() async {
    final listos = _listos;
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(listos.length == 1 ? '¿Enviar el día a 1 familia?' : '¿Enviar el día a ${listos.length} familias?'),
        content: const Text('Les llega un aviso y lo ven en su Inicio. Lo puedes seguir corrigiendo después.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const TextoBilingue('Todavía no')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const TextoBilingue('Enviar')),
        ],
      ),
    );
    if (si != true) return;
    setState(() => _enviandoTodos = true);
    var bien = 0;
    for (final a in listos) {
      final r = await guardarDia(_server, a.alumnoId, _fecha, {'enviar': true});
      if (r.ok) {
        bien++;
        setState(() => a.dia = r.dato);
      }
    }
    setState(() => _enviandoTodos = false);
    _avisar(bien == listos.length
        ? (bien == 1 ? 'Ya lo ve su familia.' : 'Ya lo ven las $bien familias.')
        : 'Se enviaron $bien de ${listos.length}. Los demás siguen pendientes.');
  }

  List<AlumnoDeMiDia> get _listos =>
      (_datos?.alumnos ?? const <AlumnoDeMiDia>[]).where((a) => !(a.dia?.enviado ?? false) && (a.dia?.tieneAlgo ?? false)).toList();

  Future<void> _abrir(AlumnoDeMiDia a) async {
    final d = _datos;
    if (d == null) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _HojaDelNino(
        server: _server,
        alumno: a,
        fecha: _fecha,
        completo: d.completo,
        alCambiar: () => setState(() {}),
      ),
    );
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final d = _datos;
    final alumnos = d?.alumnos ?? const <AlumnoDeMiDia>[];
    final enviados = alumnos.where((a) => a.dia?.enviado ?? false).length;
    final listos = _listos;

    return PantallaConMenu(
      controller: _drawerController,
      pantalla: Scaffold(
        appBar: AppBar(
          title: const TituloPantalla(titulo: 'Mi día', subtitulo: 'Cómo le fue a cada niño'),
          leading: GestureDetector(child: const Icon(Icons.menu), onTap: () => _drawerController.toggle!()),
          actions: [
            TextButton.icon(
              onPressed: _elegirFecha,
              icon: const Icon(Icons.event_outlined),
              label: _esHoy ? const TextoBilingue('Hoy') : Text('${_fecha.day}/${_fecha.month}'),
            ),
          ],
        ),
        bottomNavigationBar: d == null || alumnos.isEmpty
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text('$enviados de ${alumnos.length} enviados',
                            style: TextStyle(color: Colors.grey.shade800, fontWeight: FontWeight.w600)),
                      ),
                      FilledButton.icon(
                        onPressed: listos.isEmpty || _enviandoTodos ? null : _enviarTodos,
                        icon: _enviandoTodos
                            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.send),
                        label: Text(listos.isEmpty
                            ? 'Enviar'
                            : listos.length == 1
                                ? 'Enviar 1 listo'
                                : 'Enviar ${listos.length} listos'),
                        style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
                      ),
                    ],
                  ),
                ),
              ),
        body: SafeArea(
          child: Column(
            children: [
              if (d != null && d.grupos.length > 1)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                  child: DropdownButtonFormField<int>(
                    initialValue: d.grupoId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Grupo', border: OutlineInputBorder(), isDense: true),
                    items: [for (final g in d.grupos) DropdownMenuItem(value: g.id, child: Text(g.etiqueta))],
                    onChanged: (id) {
                      if (id != null && id != d.grupoId) _traer(id);
                    },
                  ),
                ),
              if (d != null && alumnos.isNotEmpty) _BarraParaTodos(completo: d.completo, alElegir: _paraTodos),
              Expanded(
                child: _cargando && d == null
                    ? const Center(child: CircularProgressIndicator())
                    : _error != null
                        ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center)))
                        : alumnos.isEmpty
                            ? Center(
                                child: Padding(
                                  padding: const EdgeInsets.all(24),
                                  child: Text('Este grupo no tiene estudiantes matriculados.',
                                      textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade700)),
                                ),
                              )
                            : Opacity(
                                opacity: _cargando ? 0.5 : 1,
                                child: ListView.separated(
                                  padding: const EdgeInsets.only(bottom: 16),
                                  itemCount: alumnos.length,
                                  separatorBuilder: (_, __) => const Divider(height: 1, indent: 72),
                                  itemBuilder: (context, i) {
                                    final a = alumnos[i];
                                    return ListTile(
                                      leading: AvatarPersona(fotoNombre: a.foto, nombre: a.nombreCompleto),
                                      title: Text(a.nombreCompleto),
                                      subtitle: _Resumen(alumno: a, completo: d!.completo),
                                      trailing: _Estado(dia: a.dia),
                                      onTap: () => _abrir(a),
                                    );
                                  },
                                ),
                              ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String? _valor(DiaDelNino? d, String campo) => switch (campo) {
      'comida' => d?.comida,
      'siesta' => d?.siesta,
      'animo' => d?.animo,
      _ => null,
    };

/// «A los que faltan»: la misma opción para todos los que todavía no tienen.
class _BarraParaTodos extends StatelessWidget {
  const _BarraParaTodos({required this.completo, required this.alElegir});
  final bool completo;
  final void Function(String campo, OpcionDelDia o) alElegir;

  @override
  Widget build(BuildContext context) {
    final preguntas = completo ? [('comida', 'Comida', comidas), ('siesta', 'Siesta', siestas)] : [('animo', 'Ánimo', animos)];
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Row(
        children: [
          Text('A los que faltan:', style: TextStyle(color: Colors.grey.shade700)),
          const SizedBox(width: 6),
          for (final (campo, nombre, opciones) in preguntas)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: PopupMenuButton<OpcionDelDia>(
                tooltip: '$nombre para los que faltan',
                onSelected: (o) => alElegir(campo, o),
                itemBuilder: (_) => [for (final o in opciones) PopupMenuItem(value: o, child: Text('$nombre: ${o.corto}'))],
                child: Chip(
                  label: TextoBilingue(nombre, conEspanol: false),
                  avatar: const Icon(Icons.arrow_drop_down, size: 18),
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Debajo del nombre: la alergia, si tiene, y lo que ya se anotó.
class _Resumen extends StatelessWidget {
  const _Resumen({required this.alumno, required this.completo});
  final AlumnoDeMiDia alumno;
  final bool completo;

  @override
  Widget build(BuildContext context) {
    final d = alumno.dia;
    String? corto(List<OpcionDelDia> l, String? v) => l.where((o) => o.valor == v).firstOrNull?.corto;
    final partes = [
      if (completo && d?.comida != null) 'Comida ${corto(comidas, d!.comida)!.toLowerCase()}',
      if (completo && d?.siesta != null) 'Siesta ${corto(siestas, d!.siesta)!.toLowerCase()}',
      if (d?.animo != null) corto(animos, d!.animo)!,
      if (completo && d?.bano != null) 'Baño ${d!.bano}',
      if ((d?.logro ?? '').isNotEmpty) 'Frase',
      if (d?.conFoto ?? false) 'Foto',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (alumno.alergias != null)
          Text('Alergia: ${alumno.alergias}', style: TextStyle(color: Colors.orange.shade900, fontWeight: FontWeight.w600)),
        if (partes.isEmpty)
          TextoBilingue('Sin anotar', estilo: TextStyle(color: Colors.grey.shade700))
        else
          Text(partes.join(' · '),
              maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.grey.shade700)),
      ],
    );
  }
}

class _Estado extends StatelessWidget {
  const _Estado({required this.dia});
  final DiaDelNino? dia;

  @override
  Widget build(BuildContext context) {
    final d = dia;
    if (d != null && d.enviado) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.check_circle, color: Colors.green.shade700),
          if (d.abrazo) Icon(Icons.favorite, size: 14, color: Colors.pink.shade400),
        ],
      );
    }
    return Icon(d?.tieneAlgo ?? false ? Icons.edit_note : Icons.chevron_right, color: Colors.grey.shade600);
  }
}

/// El día de un niño: cada toque se guarda solo; «Enviar» lo manda a la familia.
class _HojaDelNino extends StatefulWidget {
  const _HojaDelNino({
    required this.server,
    required this.alumno,
    required this.fecha,
    required this.completo,
    required this.alCambiar,
  });

  final Server server;
  final AlumnoDeMiDia alumno;
  final DateTime fecha;
  final bool completo;
  final VoidCallback alCambiar;

  @override
  State<_HojaDelNino> createState() => _HojaDelNinoState();
}

class _HojaDelNinoState extends State<_HojaDelNino> {
  late final _logro = TextEditingController(text: widget.alumno.dia?.logro ?? '');
  final _focoLogro = FocusNode();
  bool _ocupado = false;
  String? _fallo;
  Uint8List? _foto;
  String? _versionDeLaFoto;

  /// Para no pintar encima lo que devuelve un toque viejo si hubo otro después.
  int _turno = 0;

  AlumnoDeMiDia get _a => widget.alumno;

  @override
  void initState() {
    super.initState();
    _focoLogro.addListener(() {
      if (!_focoLogro.hasFocus) _guardarLogro();
    });
    _traerFoto();
  }

  @override
  void dispose() {
    _guardarLogro();
    _logro.dispose();
    _focoLogro.dispose();
    super.dispose();
  }

  @override
  void setState(VoidCallback fn) {
    if (mounted) super.setState(fn);
  }

  Future<void> _traerFoto() async {
    final d = _a.dia;
    if (d == null || !d.conFoto || d.version == _versionDeLaFoto) return;
    _versionDeLaFoto = d.version;
    final bytes = await traerFotoDelDia(widget.server, d.id);
    setState(() => _foto = bytes);
  }

  /// SE PINTA ANTES DE QUE CONTESTE: si falla, vuelve a como estaba y se dice.
  Future<bool> _guardar(Map<String, dynamic> cambios) async {
    final antes = _a.dia;
    final turno = ++_turno;
    final enviar = cambios['enviar'] == true;
    if (!enviar) {
      _a.dia = (antes ?? DiaDelNino(id: 0, alumnoId: _a.alumnoId)).con(cambios);
      widget.alCambiar();
    }
    setState(() {
      _ocupado = true;
      _fallo = null;
    });
    final r = await guardarDia(widget.server, _a.alumnoId, widget.fecha, cambios);
    if (turno != _turno && r.ok) return true;
    if (r.ok) {
      _a.dia = r.dato;
    } else {
      _a.dia = antes;
    }
    widget.alCambiar();
    setState(() {
      _ocupado = false;
      _fallo = r.ok ? null : 'No se guardó: ${r.error}';
    });
    return r.ok;
  }

  void _elegir(String campo, String valor) {
    _guardar({campo: _valor(_a.dia, campo) == valor ? null : valor});
  }

  void _bano(int paso) {
    final antes = _a.dia?.bano;
    if (antes == null && paso < 0) {
      _guardar({'bano': 0});
      return;
    }
    final n = (antes ?? 0) + paso;
    _guardar({'bano': n < 0 ? null : (n > 20 ? 20 : n)});
  }

  void _guardarLogro() {
    final t = _logro.text.trim();
    if (t == (_a.dia?.logro ?? '')) return;
    _guardar({'logro': t.isEmpty ? null : t});
  }

  Future<void> _ponerFoto() async {
    final f = await elegirFotoReducida(context, CalidadDeFoto.normal);
    if (f == null || !mounted) return;
    setState(() {
      _ocupado = true;
      _fallo = null;
    });
    final r = await ponerFotoDelDia(widget.server, _a.alumnoId, widget.fecha, f.bytes, f.nombre);
    if (r.ok) {
      _a.dia = r.dato;
      _versionDeLaFoto = r.dato!.version;
      widget.alCambiar();
    }
    setState(() {
      _ocupado = false;
      if (r.ok) _foto = f.bytes;
      _fallo = r.ok ? null : r.error;
    });
  }

  Future<void> _enviar() async {
    _focoLogro.unfocus();
    _guardarLogro();
    final ok = await _guardar({'enviar': true});
    if (!ok || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('El día de ${_a.primerNombre} ya lo ve su familia.')));
    Navigator.pop(context);
  }

  Widget _pregunta(String titulo, String campo, List<OpcionDelDia> opciones) {
    final actual = _valor(_a.dia, campo);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextoBilingue(titulo, estilo: const TextStyle(fontWeight: FontWeight.w600), conAltavoz: true),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<String>(
              segments: [for (final o in opciones) ButtonSegment(value: o.valor, label: TextoBilingue(o.corto, alineacion: TextAlign.center))],
              selected: {if (actual != null) actual},
              emptySelectionAllowed: true,
              showSelectedIcon: false,
              onSelectionChanged: (s) => _elegir(campo, s.isEmpty ? actual! : s.first),
              style: const ButtonStyle(visualDensity: VisualDensity.standard),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final d = _a.dia;
    final enviado = d?.enviado ?? false;
    final tieneAlgo = (d?.tieneAlgo ?? false) || _logro.text.trim().isNotEmpty;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  AvatarPersona(fotoNombre: _a.foto, nombre: _a.nombreCompleto),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_a.nombreCompleto, style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                        if (_a.alergias != null)
                          Text('Alergia: ${_a.alergias}', style: TextStyle(color: Colors.orange.shade900, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                  if (_ocupado) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                ],
              ),
              const SizedBox(height: 14),
              if (_fallo != null)
                Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_fallo!, style: TextStyle(color: tema.colorScheme.error))),
              if (widget.completo) ...[
                _pregunta('Comida', 'comida', comidas),
                _pregunta('Siesta', 'siesta', siestas),
              ],
              _pregunta('Ánimo', 'animo', animos),
              if (widget.completo)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextoBilingue('Baño', estilo: TextStyle(fontWeight: FontWeight.w600), conAltavoz: true),
                        ),
                      ),
                      IconButton.outlined(onPressed: () => _bano(-1), icon: const Icon(Icons.remove), tooltip: 'Una vez menos'),
                      SizedBox(
                        width: 44,
                        child: Text(d?.bano?.toString() ?? '—', textAlign: TextAlign.center, style: tema.textTheme.titleLarge),
                      ),
                      IconButton.outlined(onPressed: () => _bano(1), icon: const Icon(Icons.add), tooltip: 'Una vez más'),
                    ],
                  ),
                ),
              TextField(
                controller: _logro,
                focusNode: _focoLogro,
                maxLength: 1000,
                minLines: 2,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Hoy logró…',
                  hintText: 'Una frase basta.',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 4),
              InkWell(
                onTap: _ocupado ? null : _ponerFoto,
                borderRadius: BorderRadius.circular(14),
                child: Ink(
                  height: _foto == null ? 96 : 200,
                  decoration: BoxDecoration(
                    color: tema.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: _foto == null
                      ? Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_a_photo_outlined, color: tema.colorScheme.primary),
                            const SizedBox(width: 8),
                            if (d?.conFoto ?? false)
                              Text('Cargando la foto…',
                                  style: TextStyle(color: tema.colorScheme.primary, fontWeight: FontWeight.w600))
                            else
                              TextoBilingue('Poner una foto',
                                  estilo: TextStyle(color: tema.colorScheme.primary, fontWeight: FontWeight.w600)),
                          ],
                        )
                      : Stack(
                          fit: StackFit.expand,
                          children: [
                            ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.memory(_foto!, fit: BoxFit.cover)),
                            Positioned(
                              right: 8,
                              bottom: 8,
                              child: FilledButton.tonalIcon(
                                onPressed: _ocupado ? null : _ponerFoto,
                                icon: const Icon(Icons.refresh),
                                label: const TextoBilingue('Otra'),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 14),
              if (enviado)
                Row(
                  children: [
                    Icon(Icons.check_circle, color: Colors.green.shade700),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        d!.abrazo ? 'Enviado. La familia te mandó un abrazo.' : 'Enviado. Lo que cambies, la familia lo ve al momento.',
                        style: TextStyle(color: Colors.green.shade800),
                      ),
                    ),
                  ],
                )
              else
                FilledButton.icon(
                  onPressed: tieneAlgo && !_ocupado ? _enviar : null,
                  icon: const Icon(Icons.send),
                  label: Text('Enviar a la familia de ${_a.primerNombre}'),
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
