import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:myvc_flutter/Http/AuthService.dart';
import 'package:myvc_flutter/Http/IdiomaApi.dart';
import 'package:myvc_flutter/Http/Server.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// En qué idioma se ven el menú y los títulos.
enum NivelDeIdioma {
  /// Todo en español. El de siempre.
  espanol,

  /// «Primeras palabras»: el menú y los títulos en inglés, con el español
  /// debajo y un altavoz.
  palabras;

  /// El nivel que se llama así, o null si esta versión no lo conoce: el día que
  /// el servidor mande «ingles», una app vieja se queda como estaba.
  static NivelDeIdioma? deTexto(Object? texto) {
    for (final nivel in values) {
      if (nivel.name == texto) return nivel;
    }
    return null;
  }
}

/// Una palabra del glosario: cómo se dice en inglés y con qué archivos suena.
@immutable
class PalabraDelGlosario {
  const PalabraDelGlosario({
    required this.espanol,
    required this.ingles,
    this.vozEnIngles,
    this.vozEnEspanol,
  });

  final String espanol;
  final String ingles;

  /// El nombre del archivo, sin carpeta ni extensión.
  final String? vozEnIngles;
  final String? vozEnEspanol;

  /// Sin las dos grabaciones no hay altavoz: no se ofrece un sonido a medias.
  bool get suena => vozEnIngles != null && vozEnEspanol != null;
}

/// El nivel de idioma de quien entró, y el glosario con el que se traduce.
///
/// El nivel es de la persona y no del teléfono: vive en el servidor
/// —`GET idioma`— y aquí se guarda una copia para pintar bien desde el primer
/// momento y sin internet. **La clave de esa copia lleva el colegio y el id del
/// usuario**, por lo mismo que la de `PreferenciaGrupo`: en un teléfono
/// compartido, la siguiente persona no puede heredar el idioma de la anterior.
///
/// En [NivelDeIdioma.espanol] el glosario ni se lee: la app es la de siempre.
///
/// El glosario (`assets/bilingue/`) lo genera `bilingue/repartir.mjs` de
/// myvc_front, que es la fuente única para la web y la app. No se edita aquí.
class Idioma extends ChangeNotifier {
  Idioma._();

  static final Idioma instancia = Idioma._();

  static const String rutaDelGlosario = 'assets/bilingue/glosario.json';

  NivelDeIdioma _nivel = NivelDeIdioma.espanol;
  NivelDeIdioma get nivel => _nivel;

  Map<String, PalabraDelGlosario>? _glosario;

  /// Sube con cada elección y cada cambio de cuenta. Una respuesta del servidor
  /// que salió antes ya no manda: ver [preguntar].
  int _turno = 0;

  /// Sin id —el contexto del login no llegó— va el nombre de usuario: un cero
  /// sería el mismo para dos personas.
  static String _clave(String que) => 'idioma.$que.${Server.urlServer}.'
      '${AuthService.user.id ?? AuthService.user.username}';

  /// La traducción de ese texto, o null si se queda en español: porque el nivel
  /// es ése, o porque la palabra no está en el glosario.
  PalabraDelGlosario? buscar(String espanol) {
    if (_nivel != NivelDeIdioma.palabras) return null;
    return _glosario?[espanol.trim()];
  }

  /// Pone el nivel que esta persona tenía en este teléfono. No usa la red.
  Future<void> recordar() async {
    final turno = ++_turno;
    final clave = _clave('nivel');
    final preferences = await SharedPreferences.getInstance();
    final guardado = NivelDeIdioma.deTexto(preferences.getString(clave));

    if (turno == _turno) await _poner(guardado ?? NivelDeIdioma.espanol, turno);
  }

  /// Le pregunta al servidor, o le manda lo que se eligió sin red.
  ///
  /// Nunca lanza ni avisa: un colegio sin actualizar contesta 404, y entonces
  /// vale lo que hay en el teléfono.
  Future<void> preguntar(Server server) async {
    final turno = _turno;
    final claveNivel = _clave('nivel');
    final clavePendiente = _clave('porMandar');
    final preferences = await SharedPreferences.getInstance();
    if (turno != _turno) return;

    final porMandar = preferences.getBool(clavePendiente) ?? false;

    final delServidor = porMandar
        ? await mandarNivelDeIdioma(server, _nivel)
        : await traerNivelDeIdioma(server);

    // Mientras tanto eligió otra cosa, o entró otra persona.
    if (delServidor == null || turno != _turno) return;

    await preferences.setString(claveNivel, delServidor.name);
    await preferences.remove(clavePendiente);
    await _poner(delServidor, turno);
  }

  /// Lo que se toca en «Mi perfil». Se ve enseguida, y el servidor se entera
  /// después; si no se puede, queda apuntado para el próximo arranque.
  Future<void> elegir(NivelDeIdioma nuevo, Server server) async {
    final turno = ++_turno;
    final claveNivel = _clave('nivel');
    final clavePendiente = _clave('porMandar');
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(claveNivel, nuevo.name);
    await preferences.setBool(clavePendiente, true);
    await _poner(nuevo, turno);

    await preguntar(server);
  }

  /// Vuelve al español: la cuenta de la que era el nivel ya no está.
  void limpiar() {
    _turno++;
    if (_nivel == NivelDeIdioma.espanol) return;
    _nivel = NivelDeIdioma.espanol;
    notifyListeners();
  }

  Future<void> _poner(NivelDeIdioma nuevo, int turno) async {
    if (nuevo == NivelDeIdioma.palabras) _glosario ??= await _leerGlosario();
    if (turno != _turno || nuevo == _nivel) return;

    _nivel = nuevo;
    notifyListeners();
  }

  Future<Map<String, PalabraDelGlosario>?> _leerGlosario() async {
    try {
      return leerGlosario(await rootBundle.loadString(rutaDelGlosario));
    } catch (err) {
      // Sin glosario todo sale en español, que es como estaba.
      debugPrint('No se pudo leer el glosario: $err');
      return null;
    }
  }

  /// `{"Notas": ["Grades", "grades", "notas"], "Cartera": ["Payments"]}`.
  static Map<String, PalabraDelGlosario> leerGlosario(String json) {
    final palabras = <String, PalabraDelGlosario>{};

    (jsonDecode(json) as Map<String, dynamic>).forEach((espanol, datos) {
      final partes = (datos as List).cast<String>();
      if (partes.isEmpty) return;

      final conVoz = partes.length >= 3;
      palabras[espanol] = PalabraDelGlosario(
        espanol: espanol,
        ingles: partes[0],
        vozEnIngles: conVoz ? partes[1] : null,
        vozEnEspanol: conVoz ? partes[2] : null,
      );
    });

    return palabras;
  }

  /// Sólo para las pruebas: el nivel y el glosario, sin disco ni red.
  @visibleForTesting
  void ponerParaPruebas(NivelDeIdioma nivel, [String? glosario]) {
    _turno++;
    _glosario = glosario == null ? null : leerGlosario(glosario);
    _nivel = nivel;
    notifyListeners();
  }
}
