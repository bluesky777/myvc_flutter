import 'dart:convert';

import 'package:myvc_flutter/Http/Server.dart';
import 'package:myvc_flutter/Utils/Idioma.dart';

/// El nivel de idioma de quien entró: `GET idioma` y `PUT idioma`.
///
/// Las dos contestan `{"nivel": …, "propuesto": …}`. `nivel` es lo que eligió
/// la persona; null es que no ha elegido, y vale `propuesto`, lo que propone el
/// colegio según el grado.
///
/// Las dos devuelven null cuando el servidor no lo dijo —404 de un colegio sin
/// actualizar, sin red, un 500—. No lanzan a propósito: el idioma de los
/// títulos no puede ser el motivo de un error en pantalla.
Future<NivelDeIdioma?> traerNivelDeIdioma(Server server) =>
    _nivelDe(() => server.get('/idioma'));

Future<NivelDeIdioma?> mandarNivelDeIdioma(
        Server server, NivelDeIdioma nivel) =>
    _nivelDe(() => server.put('/idioma', {'nivel': nivel.name}));

Future<NivelDeIdioma?> _nivelDe(Future Function() peticion) async {
  try {
    final res = await peticion();
    if (res.statusCode != 200) return null;

    final cuerpo = jsonDecode(res.body);
    if (cuerpo is! Map) return null;

    return NivelDeIdioma.deTexto(cuerpo['nivel'] ?? cuerpo['propuesto']);
  } catch (_) {
    return null;
  }
}
