import 'package:flutter/material.dart';
import 'package:myvc_flutter/Utils/Idioma.dart';
import 'package:myvc_flutter/Utils/VozBilingue.dart';

/// Una palabra en inglés, marcada como inglés: TalkBack y VoiceOver la leen con
/// la pronunciación de ese idioma y no deletreada en español.
///
/// Con `TextSpan.locale` y no con `Text.locale`: el segundo sólo elige la
/// letra, y al lector de pantalla no le llega nada.
class TextoEnIngles extends StatelessWidget {
  const TextoEnIngles(this.texto,
      {super.key, this.estilo, this.alineacion, this.maxLines, this.overflow});

  final String texto;
  final TextStyle? estilo;
  final TextAlign? alineacion;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(text: texto, locale: const Locale('en', 'US')),
      style: estilo,
      textAlign: alineacion,
      maxLines: maxLines,
      overflow: overflow,
    );
  }
}

/// El altavoz que dice la palabra en inglés y después en español.
///
/// Sin grabación no ocupa sitio: no se ofrece un sonido que no existe.
class AltavozDePalabra extends StatelessWidget {
  const AltavozDePalabra(this.palabra, {super.key, this.color});

  final PalabraDelGlosario palabra;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    if (!palabra.suena) return const SizedBox.shrink();

    return ValueListenableBuilder<String?>(
      valueListenable: VozBilingue.sonando,
      builder: (context, sonando, _) => IconButton(
        tooltip: 'Escuchar ${palabra.ingles}',
        // 48 y no los 20 del icono: lo toca un niño.
        constraints: const BoxConstraints.tightFor(width: 48, height: 48),
        padding: EdgeInsets.zero,
        color: color,
        iconSize: 22,
        icon: Icon(sonando == palabra.espanol
            ? Icons.volume_up
            : Icons.volume_up_outlined),
        onPressed: () async {
          final avisos = ScaffoldMessenger.maybeOf(context);
          if (await VozBilingue.decir(palabra)) return;

          avisos
            ?..hideCurrentSnackBar()
            ..showSnackBar(
              const SnackBar(content: Text('No se pudo reproducir el audio.')),
            );
        },
      ),
    );
  }
}

/// El rótulo de una opción del menú.
///
/// En español es el `Text` de siempre. En «Primeras palabras», el inglés con el
/// español debajo y el altavoz al lado.
class RotuloDeMenu extends StatelessWidget {
  const RotuloDeMenu(this.texto, {super.key});

  final String texto;

  /// Hasta dónde llega el rótulo, altavoz incluido. Abierto el menú, la
  /// pantalla se aparta 300 px (`PantallaConMenu.slideWidth`) y tapa el resto.
  /// Los 56 de la izquierda son el icono de la opción.
  ///
  /// Y el altavoz va pegado a la palabra, no en una columna a la derecha: la
  /// pantalla se aparta inclinada, y arriba tapaba el de «Inicio».
  static const double _ancho = 300 - 56 - 12;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Idioma.instancia,
      builder: (context, _) {
        final palabra = Idioma.instancia.buscar(texto);
        if (palabra == null) return Text(texto);

        return Align(
          alignment: AlignmentDirectional.centerStart,
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _ancho),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextoEnIngles(palabra.ingles),
                      // «English Quest» se llama igual en los dos.
                      if (palabra.ingles != texto)
                        Text(
                          texto,
                          style: const TextStyle(
                              fontSize: 12.5, color: Colors.black54),
                        ),
                    ],
                  ),
                ),
                AltavozDePalabra(palabra),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Un texto fijo corto dentro de una pantalla: un título de sección, una
/// pestaña, una etiqueta, un chip, el rótulo de un botón.
///
/// En español, o si la frase no está en el glosario, es el `Text` de siempre
/// con el mismo estilo: la pantalla no cambia ni un píxel. En «Primeras
/// palabras», el inglés con ese estilo y el español debajo en pequeño, y el
/// altavoz si se pide. Cambia en vivo al elegir el nivel en «Mi perfil».
///
/// Donde dos líneas no caben —un botón estrecho, un chip apretado— se pasa
/// `conEspanol: false` y queda sólo el inglés. El altavoz mide 48: sólo en
/// títulos con sitio al lado, nunca dentro de un botón.
///
/// Sólo para textos fijos. Un nombre, una nota o una fecha no se traducen
/// aunque coincidan con una palabra del glosario.
class TextoBilingue extends StatelessWidget {
  const TextoBilingue(
    this.texto, {
    super.key,
    this.estilo,
    this.conEspanol = true,
    this.conAltavoz = false,
    this.alineacion,
    this.maxLines,
    this.overflow,
    this.mayusculas = false,
    this.sufijo = '',
  });

  /// El texto en español, tal como lo busca el glosario.
  final String texto;
  final TextStyle? estilo;
  final bool conEspanol;
  final bool conAltavoz;
  final TextAlign? alineacion;
  final int? maxLines;
  final TextOverflow? overflow;

  /// Los títulos de grupo que se pintan en versalitas: se busca [texto] tal
  /// cual y se pinta en mayúsculas; el español de debajo, no.
  final bool mayusculas;

  /// Lo que va pegado detrás y no se traduce: la cuenta de «Pendientes · 3».
  /// Se busca sólo [texto]; el español de debajo va sin él.
  final String sufijo;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Idioma.instancia,
      builder: (context, _) {
        final palabra = Idioma.instancia.buscar(texto);
        if (palabra == null) {
          return Text((mayusculas ? texto.toUpperCase() : texto) + sufijo,
              style: estilo,
              textAlign: alineacion,
              maxLines: maxLines,
              overflow: overflow);
        }
        return _bilingue(context, palabra);
      },
    );
  }

  Widget _bilingue(BuildContext context, PalabraDelGlosario palabra) {
    final base = DefaultTextStyle.of(context).style.merge(estilo);
    final centrado = alineacion == TextAlign.center;
    // «English Quest» se llama igual en los dos: no se repite.
    final debajo = conEspanol && palabra.ingles != texto;

    final columna = Column(
      crossAxisAlignment:
          centrado ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        TextoEnIngles(
            (mayusculas ? palabra.ingles.toUpperCase() : palabra.ingles) +
                sufijo,
            estilo: estilo,
            alineacion: alineacion,
            maxLines: maxLines,
            overflow: overflow),
        if (debajo)
          Text(
            texto,
            textAlign: alineacion,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: ((base.fontSize ?? 14) * 0.78).clamp(10.5, 14),
              fontWeight: FontWeight.w400,
              height: 1.15,
              color: base.color?.withValues(alpha: 0.7),
            ),
          ),
      ],
    );

    if (!conAltavoz || !palabra.suena) return columna;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(child: columna),
        AltavozDePalabra(palabra, color: base.color),
      ],
    );
  }
}
