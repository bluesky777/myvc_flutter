import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:myvc_flutter/Utils/Idioma.dart';

/// Dice una palabra del glosario: en inglés y después en español.
///
/// Las grabaciones van dentro de la app (`assets/bilingue/`), así que suenan
/// sin internet. No es la voz del teléfono (`flutter_tts`), que se queda para
/// los retos de inglés: aquí la pronunciación es lo que se enseña.
class VozBilingue {
  VozBilingue._();

  /// La palabra que está sonando, en español, o null. La pinta el altavoz.
  static final ValueNotifier<String?> sonando = ValueNotifier(null);

  /// Toca un archivo de `assets/` y termina cuando termina de sonar. Suelta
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

    await reproductor.stop();
    final termino = reproductor.onPlayerComplete.first;
    await reproductor.play(AssetSource(archivo));
    // Las grabaciones duran uno o dos segundos. Sin tope, un audio que no
    // avisa de que terminó dejaría el altavoz encendido para siempre.
    await termino.timeout(const Duration(seconds: 10));
  }
}
