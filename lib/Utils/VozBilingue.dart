import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:myvc_flutter/Http/Server.dart';
import 'package:myvc_flutter/Utils/Idioma.dart';
import 'package:path_provider/path_provider.dart';

/// Dice una palabra del glosario: en inglés y después en español.
///
/// Las grabaciones NO van dentro de la app (desde la 1.5.1, 18 dic 2026):
/// empaquetadas eran 14 MB más en la descarga de Play para todos, y casi nadie
/// usa «Primeras palabras». Se bajan del colegio —`<colegio>/up2/bilingue/`,
/// los mismos mp3 que usa la web— la primera vez que suenan, y se quedan
/// guardadas en el teléfono: la segunda vez suenan sin internet. Sin red y sin
/// haberla oído antes, el altavoz no suena (`decir` devuelve false).
///
/// No es la voz del teléfono (`flutter_tts`), que se queda para los retos de
/// inglés: aquí la pronunciación es lo que se enseña.
class VozBilingue {
  VozBilingue._();

  /// La palabra que está sonando, en español, o null. La pinta el altavoz.
  static final ValueNotifier<String?> sonando = ValueNotifier(null);

  /// Toca un archivo de `bilingue/` y termina cuando termina de sonar. Suelta
  /// para que las pruebas pongan la suya: ahí no hay reproductor.
  @visibleForTesting
  static Future<void> Function(String archivo) reproducir = _reproducir;

  static AudioPlayer? _reproductor;

  /// Sube con cada toque: la palabra anterior se calla y no sigue con su
  /// segunda mitad.
  static int _turno = 0;

  /// false si no se pudo oír.
  static Future<bool> decir(PalabraDelGlosario palabra) async {
    if (!palabra.suena) return false;

    final turno = ++_turno;
    sonando.value = palabra.espanol;

    try {
      await reproducir('bilingue/en/${palabra.vozEnIngles}.mp3');
      if (turno != _turno) return true;

      await reproducir('bilingue/es/${palabra.vozEnEspanol}.mp3');
      return true;
    } catch (err) {
      debugPrint('No sonó «${palabra.ingles}»: $err');
      // Si ya se tocó otra, el fallo de ésta no le importa a nadie.
      return turno != _turno;
    } finally {
      if (turno == _turno) sonando.value = null;
    }
  }

  static String _url(String archivo) => '${Server.urlServer}/up2/$archivo';

  /// La copia en el teléfono; si no está, la baja. Se escribe aparte y se
  /// renombra al final: un corte a mitad no deja un mp3 roto que luego pase
  /// por bueno.
  static Future<File> _guardada(String archivo) async {
    final carpeta = await getApplicationSupportDirectory();
    final destino = File('${carpeta.path}/$archivo');
    if (await destino.exists()) return destino;

    final res = await http
        .get(Uri.parse(_url(archivo)))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200 || res.bodyBytes.isEmpty) {
      throw HttpException('${res.statusCode} al bajar $archivo');
    }
    await destino.parent.create(recursive: true);
    final aMedias = File('${destino.path}.bajando');
    await aMedias.writeAsBytes(res.bodyBytes, flush: true);
    return aMedias.rename(destino.path);
  }

  static Future<void> _reproducir(String archivo) async {
    var reproductor = _reproductor;
    if (reproductor == null) {
      reproductor = _reproductor = AudioPlayer();
      // Baja la música que esté sonando en vez de cortarla, y suena aunque el
      // iPhone esté en silencio: quien toca un altavoz quiere oírlo.
      await reproductor.setAudioContext(
        AudioContextConfig(focus: AudioContextConfigFocus.duckOthers).build(),
      );
    }

    // En la web el navegador ya guarda lo que baja: se le da la dirección.
    final Source fuente = kIsWeb
        ? UrlSource(_url(archivo))
        : DeviceFileSource((await _guardada(archivo)).path);

    await reproductor.stop();
    final termino = reproductor.onPlayerComplete.first;
    await reproductor.play(fuente);
    // Las grabaciones duran uno o dos segundos. Sin tope, un audio que no
    // avisa de que terminó dejaría el altavoz encendido para siempre.
    await termino.timeout(const Duration(seconds: 10));
  }
}
