import 'package:flutter/material.dart';
import 'package:flutter_zoom_drawer/flutter_zoom_drawer.dart';
import 'package:myvc_flutter/Http/PortafolioApi.dart';
import 'package:myvc_flutter/Http/Server.dart';
import 'package:myvc_flutter/Http/UsuariosApi.dart';
import 'package:myvc_flutter/Menu/PantallaConMenu.dart';
import 'package:myvc_flutter/Models/CuentaDeUsuarioModel.dart';
import 'package:myvc_flutter/Models/GrupoModel.dart';
import 'package:myvc_flutter/Models/RecogidaModel.dart' show diaEnPalabras;
import 'package:myvc_flutter/Utils/ElegirParaActividad.dart';
import 'package:myvc_flutter/Utils/GruposDelUsuario.dart';
import 'package:myvc_flutter/Utils/PreferenciaGrupo.dart';
import 'package:myvc_flutter/Widgets/AvatarPersona.dart';
import 'package:myvc_flutter/Widgets/PalabraBilingue.dart';
import 'package:myvc_flutter/Widgets/SelectorGrupo.dart';
import 'package:myvc_flutter/Widgets/TituloPantalla.dart';

/// EL PORTAFOLIO DESDE EL CELULAR (17 dic 2026). El docente toma la foto en el
/// salón y la sube aquí mismo: grupo → niño → foto, título y si la ve la
/// familia. Es la misma evidencia que se agrega en la web (pestaña
/// «Aprendizaje» de la ficha del alumno), y la familia la ve en «Su
/// portafolio» de su Inicio.
///
/// La foto sale ya reducida del teléfono (1280 px, como las tareas): el
/// servidor no acepta más de 2560 px ni más de 5 MB.
class PortafolioScreen extends StatefulWidget {
  const PortafolioScreen({super.key, this.server});

  /// Para las pruebas.
  final Server? server;

  @override
  State<PortafolioScreen> createState() => _PortafolioScreenState();
}

class _PortafolioScreenState extends State<PortafolioScreen> {
  late final Server _server = widget.server ?? Server();
  final _drawerController = ZoomDrawerController();
  final _buscar = TextEditingController();

  List<GrupoModel> _grupos = const [];
  GrupoModel? _grupo;
  List<CuentaDeUsuario> _alumnos = const [];
  bool _cargando = true;
  String? _error;

  /// Cuántas subió en esta visita, por alumno: el «✓ 1 foto hoy» de la fila.
  final Map<int, int> _subidas = {};

  @override
  void initState() {
    super.initState();
    _buscar.addListener(() => setState(() {}));
    _arrancar();
  }

  @override
  void dispose() {
    _buscar.dispose();
    super.dispose();
  }

  @override
  void setState(VoidCallback fn) {
    if (mounted) super.setState(fn);
  }

  Future<void> _arrancar() async {
    try {
      final todos = await traerGruposDelColegio(_server);
      final mios = await gruposDelUsuario(_server, todos);
      final antes = await PreferenciaGrupo.leer();
      final grupo = mios.where((g) => g.id == antes?.id).firstOrNull ?? mios.firstOrNull;
      setState(() {
        _grupos = mios;
        _grupo = grupo;
      });
      if (grupo == null) {
        setState(() {
          _cargando = false;
          _error = 'No tienes grupos este año.';
        });
        return;
      }
      await _traerAlumnos(grupo);
    } catch (err) {
      setState(() {
        _cargando = false;
        _error = '$err'.replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _traerAlumnos(GrupoModel g) async {
    setState(() {
      _grupo = g;
      _cargando = true;
      _error = null;
      _buscar.clear();
    });
    try {
      final alumnos = await traerAlumnosDeGrupo(_server, g.id);
      alumnos.sort((a, b) => a.nombreCompleto.compareTo(b.nombreCompleto));
      setState(() {
        _alumnos = alumnos;
        _cargando = false;
      });
      PreferenciaGrupo.guardar(g);
    } catch (err) {
      setState(() {
        _cargando = false;
        _error = '$err'.replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _abrir(CuentaDeUsuario a) async {
    final id = a.personaId;
    if (id == null) return;
    final subida = await showModalBottomSheet<EvidenciaDelPortafolio>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _HojaNuevaEvidencia(server: _server, alumnoId: id, alumno: a),
    );
    if (subida == null || !mounted) return;
    setState(() => _subidas[id] = (_subidas[id] ?? 0) + 1);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(subida.visibleFamilia
          ? '«${subida.titulo}» quedó en el portafolio y ya la ve la familia.'
          : '«${subida.titulo}» quedó en el portafolio, sólo para docentes.'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final texto = _buscar.text.trim().toLowerCase();
    final lista = texto.isEmpty ? _alumnos : _alumnos.where((a) => a.nombreCompleto.toLowerCase().contains(texto)).toList();

    return PantallaConMenu(
      controller: _drawerController,
      pantalla: Scaffold(
        appBar: AppBar(
          title: const TituloPantalla(titulo: 'Portafolio', subtitulo: 'Fotos de lo que hace cada niño'),
          leading: GestureDetector(child: const Icon(Icons.menu), onTap: () => _drawerController.toggle!()),
        ),
        body: SafeArea(
          child: Column(
            children: [
              if (_grupos.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                  child: CampoGrupo(grupos: _grupos, elegido: _grupo, alElegir: _traerAlumnos),
                ),
              if (_alumnos.length > 10)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
                  child: TextField(
                    controller: _buscar,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Buscar en el grupo',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
              Expanded(
                child: _cargando
                    ? const Center(child: CircularProgressIndicator())
                    : _error != null
                        ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center)))
                        : _alumnos.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text('${_grupo?.nombre ?? 'Este grupo'} no tiene alumnos matriculados.',
                                  textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade700)),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.only(bottom: 24),
                            itemCount: lista.length + 1,
                            separatorBuilder: (_, i) => i == 0 ? const SizedBox.shrink() : const Divider(height: 1, indent: 72),
                            itemBuilder: (context, i) {
                              if (i == 0) {
                                return Padding(
                                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                                  child: TextoBilingue('Toca al niño para tomarle la foto.', estilo: TextStyle(color: Colors.grey.shade700)),
                                );
                              }
                              final a = lista[i - 1];
                              final n = _subidas[a.personaId] ?? 0;
                              return ListTile(
                                leading: AvatarPersona(fotoNombre: a.fotoNombre, nombre: a.nombreCompleto),
                                title: Text(a.nombreCompleto),
                                subtitle: n == 0 ? null : Text(n == 1 ? '✓ 1 foto ahora' : '✓ $n fotos ahora', style: TextStyle(color: Colors.green.shade800)),
                                trailing: const Icon(Icons.add_a_photo_outlined),
                                onTap: () => _abrir(a),
                              );
                            },
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// La foto, su título, qué logró y si la ve la familia. Debajo, lo que ya
/// tiene en el portafolio, para no repetir.
class _HojaNuevaEvidencia extends StatefulWidget {
  const _HojaNuevaEvidencia({required this.server, required this.alumnoId, required this.alumno});

  final Server server;
  final int alumnoId;
  final CuentaDeUsuario alumno;

  @override
  State<_HojaNuevaEvidencia> createState() => _HojaNuevaEvidenciaState();
}

class _HojaNuevaEvidenciaState extends State<_HojaNuevaEvidencia> {
  final _titulo = TextEditingController();
  final _logro = TextEditingController();
  ElegidoParaSubir? _foto;
  bool _laVeLaFamilia = true;
  bool _guardando = false;
  String? _fallo;
  late final Future<List<EvidenciaDelPortafolio>> _yaTiene = traerPortafolio(widget.server, widget.alumnoId);

  @override
  void initState() {
    super.initState();
    _titulo.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _titulo.dispose();
    _logro.dispose();
    super.dispose();
  }

  bool get _completo => _foto != null && _titulo.text.trim().isNotEmpty && !_guardando;

  Future<void> _elegirFoto() async {
    final f = await elegirFotoReducida(context, CalidadDeFoto.normal);
    if (f != null && mounted) setState(() => _foto = f);
  }

  Future<void> _guardar() async {
    setState(() {
      _guardando = true;
      _fallo = null;
    });
    final r = await subirEvidencia(
      widget.server,
      alumnoId: widget.alumnoId,
      bytes: _foto!.bytes,
      nombreArchivo: _foto!.nombre,
      titulo: _titulo.text.trim(),
      logro: _logro.text.trim(),
      visibleFamilia: _laVeLaFamilia,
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
              Row(
                children: [
                  AvatarPersona(fotoNombre: widget.alumno.fotoNombre, nombre: widget.alumno.nombreCompleto),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('Al portafolio de ${widget.alumno.nombreCompleto}',
                        style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_fallo != null)
                Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_fallo!, style: TextStyle(color: tema.colorScheme.error))),
              // La foto: grande, y tocándola se cambia.
              InkWell(
                onTap: _guardando ? null : _elegirFoto,
                borderRadius: BorderRadius.circular(14),
                child: Ink(
                  height: 220,
                  decoration: BoxDecoration(
                    color: tema.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: _foto == null
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_a_photo_outlined, size: 44, color: tema.colorScheme.primary),
                            const SizedBox(height: 8),
                            TextoBilingue('Tomar la foto',
                                alineacion: TextAlign.center,
                                estilo: TextStyle(fontSize: 16, color: tema.colorScheme.primary, fontWeight: FontWeight.w600)),
                          ],
                        )
                      : Stack(
                          fit: StackFit.expand,
                          children: [
                            ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.memory(_foto!.bytes, fit: BoxFit.cover)),
                            Positioned(
                              right: 8,
                              bottom: 8,
                              child: FilledButton.tonalIcon(
                                onPressed: _guardando ? null : _elegirFoto,
                                icon: const Icon(Icons.refresh),
                                label: const TextoBilingue('Otra'),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _titulo,
                maxLength: 160,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Título', hintText: 'Un cuento con títeres', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 4),
              TextField(
                controller: _logro,
                maxLength: 1000,
                minLines: 1,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Qué logró (opcional)', border: OutlineInputBorder()),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _laVeLaFamilia,
                onChanged: (v) => setState(() => _laVeLaFamilia = v),
                title: const TextoBilingue('La ve la familia'),
                subtitle: Text(_laVeLaFamilia ? 'Le llega a su Inicio, en «Su portafolio».' : 'Sólo la ven los docentes.'),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _completo ? _guardar : null,
                icon: _guardando
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.cloud_upload_outlined),
                label: const TextoBilingue('Guardar en el portafolio'),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
              ),
              const SizedBox(height: 16),
              FutureBuilder<List<EvidenciaDelPortafolio>>(
                future: _yaTiene,
                builder: (context, snap) {
                  final ya = snap.data ?? const [];
                  if (ya.isEmpty) return const SizedBox.shrink();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextoBilingue('Ya tiene en el portafolio', estilo: tema.textTheme.titleSmall, conAltavoz: true),
                      for (final e in ya.take(6))
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Row(
                            children: [
                              Icon(e.visibleFamilia ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                  size: 16, color: Colors.grey.shade600),
                              const SizedBox(width: 6),
                              Expanded(child: Text(e.titulo)),
                              Text(diaEnPalabras(e.fecha), style: TextStyle(color: Colors.grey.shade700)),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
