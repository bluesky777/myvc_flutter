part of 'PorteriaScreen.dart';

/// LA SALIDA (17 dic 2026), el tercer modo de la portería: lo mismo que la
/// web (`app2/src/app/paginas/control-entrada/salida.*`).
///
/// - La cámara lee el código de quien viene a recoger (`RECO-…`): salen sus
///   niños, y sólo esa persona. O lee el carné del niño, o se le busca: salen
///   todos los que pueden llevárselo, con foto, documento y permiso.
/// - «Entregar» registra la salida (y le avisa a la familia). A quien está
///   «Sin confirmar» se le pregunta antes si revisó el documento; al vencido o
///   al que le quitaron el permiso no se le ofrece.
/// - «Confirmar con la familia»: el celular del papá y la mamá, para llamar o
///   copiarlo, cuando el portero duda.
/// - Abajo, las salidas de hoy, con deshacer.
///
/// La excepción —entregar a alguien que no está en la lista— la registra
/// coordinación desde la web, con el motivo escrito.
extension _Salida on _PorteriaScreenState {
  Future<void> _traerSalidas() async {
    try {
      final hoy = await traerSalidasDeHoy(_server);
      _repintar(() {
        _salidas = hoy;
        _salidasCargadas = true;
      });
    } catch (err) {
      _repintar(() => _salidasCargadas = true);
      _mostrar(_Letrero.error('$err'.replaceFirst('Exception: ', '')));
    }
  }

  Future<void> _salidaRegistrar({String? codigo, AlumnoDePorteria? alumno}) async {
    if (alumno != null) return _salidaElegir(alumno);
    final c = (codigo ?? '').trim();
    if (c.isEmpty) return;

    _repintar(() => _ocupado = true);
    try {
      if (c.toUpperCase().startsWith('RECO-')) {
        final r = await leerCodigoDeRecogida(_server, c);
        if (!r.ok) {
          HapticFeedback.heavyImpact();
          _mostrar(_Letrero.error(r.error!));
          return;
        }
        if (r.dato!.isEmpty) {
          HapticFeedback.heavyImpact();
          _mostrar(_Letrero.error('Esa persona no tiene niños matriculados este año.'));
          return;
        }
        HapticFeedback.mediumImpact();
        _repintar(() {
          _letrero = null;
          _ninos = r.dato!;
        });
        return;
      }

      // No es un código de recogida: será el carné del niño. Leerlo no le pone
      // nada, sólo dice de quién es.
      final r = await leerCarne(_server, codigo: c);
      if (r.alumno != null) {
        await _salidaElegir(r.alumno!, ocupado: true);
        return;
      }
      HapticFeedback.heavyImpact();
      _mostrar(_Letrero.error(r.error ??
          (r.anulado ? 'Ese carné está anulado.' : 'Ese código no es de ningún acudiente ni de ningún carné.')));
    } finally {
      _repintar(() => _ocupado = false);
    }
  }

  Future<void> _salidaElegir(AlumnoDePorteria a, {bool ocupado = false}) async {
    _buscador.clear();
    _foco.unfocus();
    if (!ocupado) _repintar(() => _ocupado = true);
    try {
      final n = await traerNinoQueSale(_server, alumnoId: a.id, nombre: a.nombreCompleto, grupo: a.grupo, foto: a.foto);
      HapticFeedback.mediumImpact();
      _repintar(() {
        _letrero = null;
        _ninos = [n];
      });
    } catch (err) {
      HapticFeedback.heavyImpact();
      _mostrar(_Letrero.error('$err'.replaceFirst('Exception: ', '')));
    } finally {
      if (!ocupado) _repintar(() => _ocupado = false);
    }
  }

  Future<void> _entregar(NinoQueSale n, PersonaQueRecoge p) async {
    if (_entregando != null) return;
    if (p.permiso == PermisoDeRecogida.sinConfirmar) {
      final si = await _confirmar(
        titulo: 'Permiso sin confirmar',
        pregunta: 'El colegio no ha confirmado que ${p.nombre} pueda recoger a ${n.nombre}. ¿Revisaste su documento?',
        textoSi: 'Sí, entregar',
      );
      if (!si) return;
    }

    _repintar(() => _entregando = '${n.alumnoId}:${p.parentescoId}');
    final r = await entregar(_server, alumnoId: n.alumnoId, parentescoId: p.parentescoId);
    _repintar(() => _entregando = null);

    if (!r.ok) {
      HapticFeedback.heavyImpact();
      _mostrar(_Letrero.error(r.error!));
      return;
    }
    HapticFeedback.mediumImpact();
    _repintar(() {
      _ninos = [for (final x in _ninos) x.alumnoId == n.alumnoId ? x.conSalida(r.dato) : x];
      _salidas = [r.dato!, ..._salidas.where((s) => s.id != r.dato!.id)];
    });
  }

  Future<void> _deshacerSalida(SalidaDeAlumno s) async {
    final si = await _confirmar(
      titulo: 'Deshacer la salida',
      pregunta: '¿Deshacer la salida de ${s.alumno} con ${s.nombre}?',
      textoSi: 'Deshacer',
    );
    if (!si) return;
    final error = await deshacerSalida(_server, s.id);
    if (error != null) {
      _mostrar(_Letrero.error(error));
      return;
    }
    _repintar(() {
      _salidas = _salidas.where((x) => x.id != s.id).toList();
      _ninos = [for (final x in _ninos) x.salida?.id == s.id ? x.conSalida(null) : x];
    });
  }

  // ------------------------------------------------------------ las vistas

  Widget _tarjetaDeSalida(NinoQueSale n) {
    final tema = Theme.of(context);
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                AvatarPersona(fotoNombre: n.foto, nombre: n.nombre, radio: 26),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(n.nombre, style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
                      if (n.grupo != null) Text(n.grupo!, style: TextStyle(color: Colors.grey.shade700)),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Quitar de la pantalla',
                  icon: const Icon(Icons.close),
                  onPressed: () => _repintar(() => _ninos = _ninos.where((x) => x.alumnoId != n.alumnoId).toList()),
                ),
              ],
            ),
            const Divider(height: 18),
            if (n.salida != null)
              Row(
                children: [
                  Icon(Icons.check_circle, color: Colors.green.shade700),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Salió a las ${n.salida!.fechaHora == null ? '' : formatoHora12(n.salida!.fechaHora!)} con ${n.salida!.nombre}.',
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              )
            else ...[
              if (n.personas.isEmpty) Text('No tiene acudientes registrados.', style: TextStyle(color: Colors.grey.shade700)),
              for (final p in n.personas) _personaQueRecoge(n, p),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                onPressed: () => _confirmarConLaFamilia(n),
                icon: const Icon(Icons.phone),
                label: const TextoBilingue('Confirmar con la familia'),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
              ),
              if (!n.porCodigo)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Si viene otra persona, la entrega sólo la aprueba coordinación.',
                    style: TextStyle(fontSize: 12.5, color: Colors.grey.shade700),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _personaQueRecoge(NinoQueSale n, PersonaQueRecoge p) {
    final color = switch (p.permiso) {
      PermisoDeRecogida.si => Colors.green.shade800,
      PermisoDeRecogida.sinConfirmar => Colors.orange.shade900,
      _ => Colors.red.shade800,
    };
    final icono = switch (p.permiso) {
      PermisoDeRecogida.si => Icons.check_circle_outline,
      PermisoDeRecogida.sinConfirmar => Icons.error_outline,
      _ => Icons.block,
    };
    final cargando = _entregando == '${n.alumnoId}:${p.parentescoId}';
    return Opacity(
      opacity: p.sePuedeEntregar ? 1 : 0.6,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            AvatarPersona(fotoNombre: p.foto, nombre: p.nombre, radio: 24),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.nombre, style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(
                    '${p.parentesco ?? 'Acudiente'}${p.documento != null ? ' · Doc. ${p.documento}' : ''}',
                    style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                  ),
                  Row(
                    children: [
                      Icon(icono, size: 15, color: color),
                      const SizedBox(width: 4),
                      Flexible(child: Text(p.permisoEnPalabras, style: TextStyle(fontSize: 13, color: color))),
                    ],
                  ),
                ],
              ),
            ),
            if (p.sePuedeEntregar) ...[
              const SizedBox(width: 8),
              p.permiso == PermisoDeRecogida.si
                  ? FilledButton(
                      onPressed: _entregando == null ? () => _entregar(n, p) : null,
                      style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                      child: cargando ? const _Girando() : const TextoBilingue('Entregar'),
                    )
                  : OutlinedButton(
                      onPressed: _entregando == null ? () => _entregar(n, p) : null,
                      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                      child: cargando ? const _Girando() : const TextoBilingue('Entregar'),
                    ),
            ],
          ],
        ),
      ),
    );
  }

  /// El celular del papá y la mamá. Si el niño vino por código sólo se tiene a
  /// quien lo trajo: la familia se pide aparte.
  Future<void> _confirmarConLaFamilia(NinoQueSale n) async {
    HapticFeedback.selectionClick();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _HojaDeLaFamilia(
        nino: n,
        traer: () async {
          final personas = n.porCodigo
              ? (await traerNinoQueSale(_server, alumnoId: n.alumnoId, nombre: n.nombre)).personas
              : n.personas;
          return personas.where((p) => !p.soloRecoge && p.celularParaMarcar.length >= 7).toList();
        },
      ),
    );
  }

  Widget _resultadosDeSalida(List<AlumnoDePorteria> hallados) => _filas(hallados.length, (i) {
        final a = hallados[i];
        final salio = _salidas.where((s) => s.alumnoId == a.id).firstOrNull;
        return ListTile(
          leading: AvatarPersona(fotoNombre: a.foto, nombre: a.nombreCompleto),
          title: Text(a.nombreCompleto),
          subtitle: Text(salio == null ? a.grupo : '${a.grupo} · Ya salió'),
          trailing: FilledButton.tonal(
            onPressed: _ocupado ? null : () => _salidaElegir(a),
            child: const TextoBilingue('Ver', conEspanol: false),
          ),
          onTap: _ocupado ? null : () => _salidaElegir(a),
        );
      });

  List<Widget> _salidasDeHoy() {
    if (!_salidasCargadas) {
      return const [
        SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()))),
      ];
    }
    if (_salidas.isEmpty) {
      return [
        _aviso('Lee el código que trae quien viene a recoger, o el carné del niño, o búscalo por nombre.\n'
            'Todavía no ha salido nadie hoy.'),
      ];
    }
    return [
      _encabezado('Salidas de hoy'),
      _filas(_salidas.length, (i) {
        final s = _salidas[i];
        final etiqueta = switch (s.permiso) {
          'excepcion' => ' · Excepción',
          'sin_confirmar' => ' · Sin confirmar',
          _ => '',
        };
        return ListTile(
          leading: AvatarPersona(fotoNombre: s.foto, nombre: s.alumno),
          title: Text(s.alumno),
          subtitle: Text(
            '${s.fechaHora == null ? '' : '${formatoHora12(s.fechaHora!)} · '}con ${s.nombre}'
            '${s.parentesco != null ? ' (${s.parentesco})' : ''}$etiqueta',
          ),
          trailing: IconButton(
            tooltip: 'Deshacer esta salida',
            icon: const Icon(Icons.undo),
            onPressed: () => _deshacerSalida(s),
          ),
        );
      }),
    ];
  }
}

class _Girando extends StatelessWidget {
  const _Girando();

  @override
  Widget build(BuildContext context) =>
      const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2));
}

/// «Confirma con la familia antes de entregar»: cada uno con su número grande,
/// «Llamar» (marca desde el teléfono) y «Copiar» (para marcarlo en otro).
class _HojaDeLaFamilia extends StatefulWidget {
  const _HojaDeLaFamilia({required this.nino, required this.traer});

  final NinoQueSale nino;
  final Future<List<PersonaQueRecoge>> Function() traer;

  @override
  State<_HojaDeLaFamilia> createState() => _HojaDeLaFamiliaState();
}

class _HojaDeLaFamiliaState extends State<_HojaDeLaFamilia> {
  late final Future<List<PersonaQueRecoge>> _familia = widget.traer();

  /// El aviso de «copiado» va en el botón: un SnackBar quedaría detrás de la hoja.
  int? _copiado;
  String? _sinLlamar;

  Future<void> _llamar(PersonaQueRecoge p) async {
    final ok = await launchUrl(Uri(scheme: 'tel', path: p.celularParaMarcar));
    if (!ok && mounted) setState(() => _sinLlamar = 'Este teléfono no puede llamar. Copia el número.');
  }

  Future<void> _copiar(PersonaQueRecoge p) async {
    await Clipboard.setData(ClipboardData(text: p.celularParaMarcar));
    HapticFeedback.selectionClick();
    if (!mounted) return;
    setState(() => _copiado = p.parentescoId);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted && _copiado == p.parentescoId) setState(() => _copiado = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextoBilingue('Confirma con la familia antes de entregar',
                estilo: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600), conAltavoz: true),
            Text(widget.nino.nombre, style: TextStyle(color: Colors.grey.shade700)),
            if (_sinLlamar != null)
              Padding(padding: const EdgeInsets.only(top: 8), child: Text(_sinLlamar!, style: TextStyle(color: tema.colorScheme.error))),
            const SizedBox(height: 12),
            FutureBuilder<List<PersonaQueRecoge>>(
              future: _familia,
              builder: (context, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
                }
                if (snap.hasError) {
                  return Text('${snap.error}'.replaceFirst('Exception: ', ''), style: TextStyle(color: tema.colorScheme.error));
                }
                final familia = snap.data ?? const [];
                if (familia.isEmpty) {
                  return Text('La familia no tiene celular registrado. Pide a secretaría que lo agregue en sus acudientes.',
                      style: TextStyle(color: Colors.grey.shade700));
                }
                return Column(
                  children: [
                    for (final p in familia)
                      Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: tema.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                AvatarPersona(fotoNombre: p.foto, nombre: p.nombre),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(p.nombre, style: const TextStyle(fontWeight: FontWeight.w600)),
                                      Text(p.parentesco ?? 'Acudiente', style: TextStyle(fontSize: 13, color: Colors.grey.shade700)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              p.celularEnGrupos,
                              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: 0.5,
                                  fontFeatures: [FontFeature.tabularFigures()]),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: FilledButton.icon(
                                    onPressed: () => _llamar(p),
                                    icon: const Icon(Icons.phone),
                                    label: const TextoBilingue('Llamar'),
                                    style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => _copiar(p),
                                    icon: Icon(_copiado == p.parentescoId ? Icons.check : Icons.copy),
                                    label: TextoBilingue(_copiado == p.parentescoId ? 'Copiado' : 'Copiar'),
                                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                                  ),
                                ),
                              ],
                            ),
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
    );
  }
}
