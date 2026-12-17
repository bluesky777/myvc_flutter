import 'package:flutter/material.dart';
import 'package:flutter_zoom_drawer/flutter_zoom_drawer.dart';
import 'package:myvc_flutter/Http/AuthService.dart';
import 'package:myvc_flutter/Http/DatosDeMiHijoApi.dart';
import 'package:myvc_flutter/Http/MuroApi.dart';
import 'package:myvc_flutter/Http/Server.dart';
import 'package:myvc_flutter/Menu/PantallaConMenu.dart';
import 'package:myvc_flutter/Utils/EstiloActividades.dart';
import 'package:myvc_flutter/Utils/Interruptores.dart';
import 'package:myvc_flutter/Widgets/AvatarPersona.dart';
import 'package:myvc_flutter/Widgets/QuienLoRecoge.dart';
import 'package:myvc_flutter/Widgets/SelectorAcudido.dart';
import 'package:myvc_flutter/Widgets/TituloPantalla.dart';

typedef _E = EstiloActividades;

/// «Datos de mi hijo» (acudiente) o «Mis datos» (alumno): los doce datos
/// personales que tiene el colegio, y el pedido de corregirlos.
///
/// Los datos salieron del panel (`to-me`) el 28 nov 2026 y se piden aquí, al
/// abrir, uno por alumno. Corregir **no cambia el dato**: queda un pedido que
/// secretaría aprueba campo a campo, y mientras tanto se ve aquí como pedido.
class DatosDeMiHijoScreen extends StatefulWidget {
  const DatosDeMiHijoScreen({super.key, this.server});

  /// Para las pruebas; en la app, uno nuevo.
  final Server? server;

  static String tituloPara(UserAutenticado u) =>
      u.esAcudiente ? 'Datos de mi hijo' : 'Mis datos';

  @override
  State<DatosDeMiHijoScreen> createState() => _DatosDeMiHijoScreenState();
}

class _DatosDeMiHijoScreenState extends State<DatosDeMiHijoScreen> {
  final _drawerController = ZoomDrawerController();

  /// Un mensajero propio: debajo hay dos Scaffold —el del menú y éste— y con
  /// el de la app el aviso salía en los dos, con el mismo Hero.
  final _avisos = GlobalKey<ScaffoldMessengerState>();
  late final Server server = widget.server ?? Server();

  bool cargando = true;
  String? error;
  DatosDeMiHijo? datos;

  List<AcudidoModel> acudidos = const [];
  AcudidoModel? acudido;
  int? alumnoMostrado;

  @override
  void initState() {
    super.initState();
    _arrancar();
  }

  Future<void> _arrancar() async {
    final usuario = AuthService.user;

    if (usuario.esAcudiente) {
      await _porAcudido();
      return;
    }

    // La ruta lleva el id aunque sea el propio: el backend comprueba que es el
    // suyo y a cualquier otro le contesta 403.
    final propio = usuario.personaId;
    if (propio == null) {
      setState(() {
        cargando = false;
        error = 'Tu cuenta no tiene una ficha de alumno asociada.';
      });
      return;
    }
    await _cargar(propio);
  }

  Future<void> _porAcudido() async {
    try {
      final muro = await traerMuro(server);
      if (!mounted) return;

      if (muro.acudidos.isEmpty) {
        setState(() {
          cargando = false;
          error = 'No hay ningún alumno a tu cargo este año.';
        });
        return;
      }

      setState(() => acudidos = muro.acudidos);

      final elegido = await pedirAcudido(
        context,
        muro.acudidos,
        titulo: '¿De quién quieres ver los datos?',
      );
      if (!mounted) return;

      if (elegido == null) {
        Navigator.pushNamedAndRemoveUntil(context, '/muro', (_) => false);
        return;
      }

      acudido = elegido;
      await _cargar(elegido.alumnoId);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        cargando = false;
        error = '$err';
      });
    }
  }

  Future<void> _cargar(int alumnoId, {bool callado = false}) async {
    setState(() {
      if (!callado) cargando = true;
      error = null;
      alumnoMostrado = alumnoId;
    });

    try {
      final traidos = await traerDatosDeMiHijo(server, alumnoId);
      if (!mounted) return;
      setState(() {
        datos = traidos;
        cargando = false;
      });
    } catch (err) {
      if (!mounted) return;
      setState(() {
        cargando = false;
        error = '$err';
      });
    }
  }

  Future<void> _cambiarAcudido() async {
    if (acudidos.length < 2) return;

    final elegido = await pedirAcudido(
      context,
      acudidos,
      titulo: '¿De quién quieres ver los datos?',
    );
    if (!mounted || elegido == null || elegido.alumnoId == alumnoMostrado) {
      return;
    }

    acudido = elegido;
    datos = null;
    await _cargar(elegido.alumnoId);
  }

  Future<void> _corregir() async {
    final actuales = datos;
    if (actuales == null) return;

    final enviado = await Navigator.of(context).push<bool>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => CorreccionDeDatosScreen(datos: actuales, server: server),
    ));

    if (!mounted || enviado != true) return;

    _avisos.currentState?.showSnackBar(const SnackBar(
      content: Text('Pedido enviado. Secretaría lo revisará.'),
    ));
    await _cargar(actuales.alumnoId, callado: true);
  }

  @override
  Widget build(BuildContext context) {
    return PantallaConMenu(
      controller: _drawerController,
      pantalla: _pantalla(),
    );
  }

  Widget _pantalla() {
    final usuario = AuthService.user;
    final traidos = datos;

    return ScaffoldMessenger(
      key: _avisos,
      child: Scaffold(
        backgroundColor: _E.fondo,
        appBar: AppBar(
          backgroundColor: _E.fondo,
          foregroundColor: _E.tinta,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.menu),
            tooltip: 'Menú',
            onPressed: () => _drawerController.toggle?.call(),
          ),
          title: TituloPantalla(
            titulo: DatosDeMiHijoScreen.tituloPara(usuario),
            subtitulo: usuario.esAcudiente ? traidos?.nombreCompleto : null,
          ),
          actions: [
            if (acudidos.length > 1)
              IconButton(
                icon: const Icon(Icons.switch_account_outlined),
                tooltip: 'Cambiar de acudido',
                onPressed: _cambiarAcudido,
              ),
          ],
        ),
        body: _cuerpo(),
        bottomNavigationBar: (traidos != null && !cargando && error == null)
            ? SafeArea(
                minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton.icon(
                  style: _E.botonPrincipal(),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Pedir una corrección'),
                  onPressed: _corregir,
                ),
              )
            : null,
      ),
    );
  }

  Widget _cuerpo() {
    if (cargando) return const Center(child: CircularProgressIndicator());

    if (error != null) {
      return Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            if (alumnoMostrado != null)
              TextButton(
                onPressed: () => _cargar(alumnoMostrado!),
                child: const Text('Reintentar'),
              ),
          ],
        ),
      );
    }

    final d = datos;
    if (d == null) return const SizedBox.shrink();

    return RefreshIndicator(
      onRefresh: () => _cargar(d.alumnoId, callado: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          _cabecera(d),
          if (AuthService.user.esAcudiente && Interruptores.infancia)
            QuienLoRecoge(
              key: ValueKey(d.alumnoId),
              server: server,
              alumnoId: d.alumnoId,
              alumno: acudido?.nombreCompleto ?? '',
            ),
          if (d.pendientes.isNotEmpty) ...[
            const SizedBox(height: 12),
            _TarjetaDePendientes(datos: d),
          ],
          for (final seccion in _secciones()) ...[
            _tituloDeSeccion(seccion),
            _bloqueDeSeccion(d, seccion),
          ],
          if (d.resueltos.isNotEmpty) ...[
            _tituloDeSeccion('Respondido estos días'),
            _Resueltos(datos: d),
          ],
        ],
      ),
    );
  }

  Widget _cabecera(DatosDeMiHijo d) {
    final esAcudiente = AuthService.user.esAcudiente;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _E.bloque(),
      child: Row(
        children: [
          AvatarPersona(
            nombre: d.nombreCompleto,
            fotoNombre: esAcudiente
                ? acudido?.fotoNombre
                : AuthService.user.imagenNombre,
            radio: 26,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(d.nombreCompleto,
                    style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: _E.tinta)),
                const SizedBox(height: 2),
                Text(
                  esAcudiente
                      ? 'Lo que tiene el colegio. Si algo está mal, pide '
                          'la corrección y secretaría la revisa.'
                      : 'Lo que tiene el colegio de ti. Si algo está mal, '
                          'pide la corrección y secretaría la revisa.',
                  style: const TextStyle(fontSize: 13, color: _E.tintaSuave),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<String> _secciones() {
    final vistas = <String>[];
    for (final c in camposDelAlumno) {
      if (!vistas.contains(c.seccion)) vistas.add(c.seccion);
    }
    return vistas;
  }

  Widget _tituloDeSeccion(String texto) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
        child: Text(texto.toUpperCase(),
            style: const TextStyle(
                fontSize: 11.5,
                letterSpacing: .6,
                fontWeight: FontWeight.w700,
                color: _E.tintaApagada)),
      );

  Widget _bloqueDeSeccion(DatosDeMiHijo d, String seccion) {
    final campos = camposDelAlumno.where((c) => c.seccion == seccion).toList();
    return Container(
      decoration: _E.bloque(),
      child: Column(
        children: [
          for (var i = 0; i < campos.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 14, endIndent: 14),
            _FilaDeDato(datos: d, campo: campos[i]),
          ],
        ],
      ),
    );
  }
}

class _FilaDeDato extends StatelessWidget {
  const _FilaDeDato({required this.datos, required this.campo});

  final DatosDeMiHijo datos;
  final CampoDelAlumno campo;

  @override
  Widget build(BuildContext context) {
    final valor = datos.legible(campo.clave, datos.datos[campo.clave]);
    final pedido = datos.pedidoAbiertoDe(campo.clave);
    final pedidoValor = pedido == null
        ? null
        : datos.legible(campo.clave, pedido.campos[campo.clave]);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 124,
            child: Text(campo.etiqueta,
                style: const TextStyle(fontSize: 13, color: _E.tintaApagada)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                SelectableText(
                  valor ?? 'Sin dato',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight:
                        valor == null ? FontWeight.w400 : FontWeight.w600,
                    fontStyle: valor == null ? FontStyle.italic : null,
                    color: valor == null ? _E.tintaApagada : _E.tinta,
                  ),
                ),
                if (pedidoValor != null) ...[
                  const SizedBox(height: 6),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _E.ramaFondo,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text('Pedido: $pedidoValor',
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _E.ramaTinta)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Lo que está esperando a secretaría, pedido a pedido y con quién lo pidió:
/// el acudiente ve lo del alumno y al revés.
class _TarjetaDePendientes extends StatelessWidget {
  const _TarjetaDePendientes({required this.datos});

  final DatosDeMiHijo datos;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _E.ramaFondo,
        borderRadius: BorderRadius.circular(_E.radio),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.hourglass_top_rounded, size: 18, color: _E.ramaTinta),
              SizedBox(width: 6),
              Text('Esperando a secretaría',
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: _E.ramaTinta)),
            ],
          ),
          for (final p in datos.pendientes) ...[
            const SizedBox(height: 10),
            Text(_quien(p),
                style: const TextStyle(fontSize: 12.5, color: _E.tintaSuave)),
            const SizedBox(height: 4),
            for (final e in p.campos.entries)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text.rich(
                    TextSpan(children: [
                      TextSpan(
                          text: '${campoPorClave(e.key)?.etiqueta ?? e.key}: ',
                          style: const TextStyle(color: _E.tintaSuave)),
                      TextSpan(
                          text: datos.legible(e.key, e.value) ?? e.value,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, color: _E.tinta)),
                    ]),
                    style: const TextStyle(fontSize: 14)),
              ),
          ],
        ],
      ),
    );
  }

  static String _quien(PedidoDeCorreccion p) {
    final quien = switch (p.porTipo) {
      'Acudiente' =>
        p.porNombre == null ? 'el acudiente' : '${p.porNombre} (acudiente)',
      'Alumno' => p.porNombre == null ? 'el alumno' : '${p.porNombre} (alumno)',
      _ => p.porNombre ?? 'alguien de la familia',
    };
    final cuando =
        p.pedidoEn == null ? '' : ', ${momentoDeActividad(p.pedidoEn!)}';
    return 'Lo pidió $quien$cuando';
  }
}

class _Resueltos extends StatelessWidget {
  const _Resueltos({required this.datos});

  final DatosDeMiHijo datos;

  @override
  Widget build(BuildContext context) {
    final r = datos.resueltos;
    return Container(
      decoration: _E.bloque(),
      child: Column(
        children: [
          for (var i = 0; i < r.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 14, endIndent: 14),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${campoPorClave(r[i].campo)?.etiqueta ?? r[i].campo}: '
                          '${datos.legible(r[i].campo, r[i].valorPedido) ?? '—'}',
                          style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: _E.tinta),
                        ),
                        if (r[i].resueltoEn != null)
                          Text(
                              fechaDeActividad(r[i].resueltoEn!,
                                  conHora: false),
                              style: const TextStyle(
                                  fontSize: 12, color: _E.tintaApagada)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  r[i].aprobado
                      ? _E.pildora('Aprobado', _E.hechaFondo, _E.hechaTinta)
                      : _E.pildora(
                          'Rechazado', _E.urgenteFondo, _E.urgenteTinta),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// El formulario de la corrección. Sólo viaja lo que se cambió; devuelve
/// `true` al cerrarse si el pedido quedó hecho.
class CorreccionDeDatosScreen extends StatefulWidget {
  const CorreccionDeDatosScreen({
    super.key,
    required this.datos,
    required this.server,
  });

  final DatosDeMiHijo datos;
  final Server server;

  @override
  State<CorreccionDeDatosScreen> createState() =>
      _CorreccionDeDatosScreenState();
}

class _CorreccionDeDatosScreenState extends State<CorreccionDeDatosScreen> {
  final Map<String, TextEditingController> _textos = {};
  final Map<String, String?> _elegidos = {};
  final Map<String, String> _errores = {};

  bool enviando = false;
  String? aviso;
  bool avisoGrave = false;

  DatosDeMiHijo get d => widget.datos;

  @override
  void initState() {
    super.initState();
    for (final c in camposDelAlumno) {
      final actual = d.datos[c.clave];
      if (_conLista(c)) {
        _elegidos[c.clave] = actual;
      } else {
        _textos[c.clave] = TextEditingController(text: actual ?? '')
          ..addListener(() => setState(() => _errores.remove(c.clave)));
      }
    }
  }

  @override
  void dispose() {
    for (final t in _textos.values) {
      t.dispose();
    }
    super.dispose();
  }

  bool _conLista(CampoDelAlumno c) =>
      c.tipo == TipoDeCampo.tipoDoc || c.tipo == TipoDeCampo.estrato;

  String _valor(CampoDelAlumno c) =>
      (_conLista(c) ? _elegidos[c.clave] : _textos[c.clave]!.text) ?? '';

  /// Lo que difiere del valor actual. Un campo que estaba vacío y sigue vacío
  /// no cuenta; uno que tenía valor y se vació sí, y lo frena la validación.
  Map<String, String> _cambios() {
    final cambios = <String, String>{};
    for (final c in camposDelAlumno) {
      final antes = (d.datos[c.clave] ?? '').trim();
      final ahora = _valor(c).trim();
      if (ahora != antes) cambios[c.clave] = ahora;
    }
    return cambios;
  }

  Future<void> _enviar() async {
    final cambios = _cambios();
    if (cambios.isEmpty) return;

    final problemas = <String, String>{};
    for (final e in cambios.entries) {
      final p = problemaDelValor(campoPorClave(e.key)!, e.value);
      if (p != null) problemas[e.key] = p;
    }
    if (problemas.isNotEmpty) {
      setState(() {
        _errores
          ..clear()
          ..addAll(problemas);
        aviso = 'Revisa los datos marcados.';
        avisoGrave = true;
      });
      return;
    }

    setState(() {
      enviando = true;
      aviso = null;
    });

    RespuestaDeCorreccion r;
    try {
      r = await pedirCorreccion(widget.server, d.alumnoId, cambios);
    } catch (err) {
      if (!mounted) return;
      setState(() {
        enviando = false;
        aviso = '$err';
        avisoGrave = true;
      });
      return;
    }
    if (!mounted) return;

    switch (r.resultado) {
      case ResultadoDeCorreccion.enviada:
        Navigator.of(context).pop(true);
        return;
      case ResultadoDeCorreccion.sinCambios:
        Navigator.of(context).pop(false);
        return;
      case ResultadoDeCorreccion.invalida:
        setState(() {
          enviando = false;
          _errores
            ..clear()
            ..addAll({
              for (final k in r.errores) k: 'El colegio no aceptó este dato.'
            });
          aviso = r.mensaje;
          avisoGrave = true;
        });
        return;
      case ResultadoDeCorreccion.sinCuenta:
      case ResultadoDeCorreccion.fallo:
        setState(() {
          enviando = false;
          aviso = r.mensaje;
          avisoGrave = true;
        });
        return;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cuantos = _cambios().length;

    return Scaffold(
      backgroundColor: _E.fondo,
      appBar: AppBar(
        backgroundColor: _E.fondo,
        foregroundColor: _E.tinta,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: TituloPantalla(
            titulo: 'Pedir una corrección', subtitulo: d.nombreCompleto),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          const Text(
            'Cambia sólo lo que está mal. Secretaría revisa cada dato y, si lo '
            'aprueba, queda cambiado.',
            style: TextStyle(fontSize: 13.5, color: _E.tintaSuave),
          ),
          if (aviso != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: avisoGrave ? _E.urgenteFondo : _E.normalFondo,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(aviso!,
                  style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: avisoGrave ? _E.urgenteTinta : _E.normalTinta)),
            ),
          ],
          const SizedBox(height: 8),
          for (final c in camposDelAlumno)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: _campo(c),
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: FilledButton(
          style: _E.botonPrincipal(),
          onPressed: (cuantos == 0 || enviando) ? null : _enviar,
          child: enviando
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2.5, color: Colors.white))
              : Text(cuantos == 0
                  ? 'Cambia algún dato para enviar'
                  : cuantos == 1
                      ? 'Enviar 1 cambio a secretaría'
                      : 'Enviar $cuantos cambios a secretaría'),
        ),
      ),
    );
  }

  Widget _campo(CampoDelAlumno c) {
    final antes = (d.datos[c.clave] ?? '').trim();
    final cambiado = _valor(c).trim() != antes;
    final pedido = d.pedidoAbiertoDe(c.clave);
    final ayuda = cambiado
        ? 'Antes: ${d.legible(c.clave, antes) ?? 'sin dato'}'
        : pedido != null
            ? 'Ya pedido: ${d.legible(c.clave, pedido.campos[c.clave])}'
            : null;

    final decoracion = InputDecoration(
      labelText: c.etiqueta,
      helperText: ayuda,
      errorText: _errores[c.clave],
      filled: true,
      fillColor: cambiado ? const Color(0xFFFFFBEF) : Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
            color: cambiado ? _E.ramaTinta : const Color(0x33172640),
            width: cambiado ? 1.6 : 1),
      ),
    );

    if (c.tipo == TipoDeCampo.tipoDoc) {
      final opciones = d.tiposDoc;
      final actual = _elegidos[c.clave];
      final existe = opciones.any((t) => '${t.id}' == actual);
      return DropdownButtonFormField<String>(
        key: ValueKey('campo-${c.clave}'),
        initialValue: existe ? actual : null,
        isExpanded: true,
        decoration: decoracion,
        items: [
          for (final t in opciones)
            DropdownMenuItem(value: '${t.id}', child: Text(t.tipo)),
        ],
        onChanged: enviando
            ? null
            : (v) => setState(() {
                  _elegidos[c.clave] = v;
                  _errores.remove(c.clave);
                }),
      );
    }

    if (c.tipo == TipoDeCampo.estrato) {
      final actual = _elegidos[c.clave];
      return InputDecorator(
        key: ValueKey('campo-${c.clave}'),
        decoration: decoracion,
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var n = 1; n <= 6; n++)
              ChoiceChip(
                label: Text('$n'),
                selected: actual == '$n',
                onSelected: enviando
                    ? null
                    : (_) => setState(() {
                          _elegidos[c.clave] = '$n';
                          _errores.remove(c.clave);
                        }),
              ),
          ],
        ),
      );
    }

    return TextField(
      key: ValueKey('campo-${c.clave}'),
      controller: _textos[c.clave],
      enabled: !enviando,
      maxLength: 255,
      buildCounter:
          (_, {required currentLength, required isFocused, maxLength}) => null,
      keyboardType: switch (c.tipo) {
        TipoDeCampo.numero => TextInputType.number,
        TipoDeCampo.telefono => TextInputType.phone,
        TipoDeCampo.correo => TextInputType.emailAddress,
        _ => TextInputType.text,
      },
      textCapitalization: c.tipo == TipoDeCampo.texto
          ? TextCapitalization.sentences
          : TextCapitalization.none,
      decoration: decoracion,
    );
  }
}
