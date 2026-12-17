import 'package:flutter/material.dart';
import 'package:myvc_flutter/Utils/Idioma.dart';
import 'package:myvc_flutter/Widgets/PalabraBilingue.dart';

/// El título de la barra de arriba, en dos líneas: dónde estoy, y sobre qué.
///
/// Nació de un problema que solo se ve con la app montada. Tres pantallas
/// —el inicio, las unidades y la disciplina— llevaban por título únicamente
/// «2026 · Periodo 3». Es un dato que hay que tener delante, sí, pero al ser el
/// mismo en las tres no había forma de saber en cuál se estaba: se entra por el
/// menú, se mira arriba y pone lo mismo que ponía antes de entrar. Lo mismo
/// pasaba con las de un alumno, que enseñaban su nombre y nada más: un
/// acudiente con un solo hijo veía «Ana Acosta» tanto en las notas como en la
/// asistencia.
///
/// Arriba va el nombre de la pantalla, el mismo con el que se la llama en el
/// menú. Debajo, en pequeño, sobre qué se está trabajando: el periodo, el
/// alumno, el grupo.
///
/// **Y es el único sitio donde un título se traduce.** En «Primeras palabras»
/// consulta el glosario por su cuenta —la pantalla sigue diciendo `'Notas'`— y
/// pinta el inglés arriba y, debajo, el español delante de lo que ya hubiera:
/// «Notas · 2026 · Periodo 3». Siguen siendo dos líneas, que es lo que cabe en
/// la barra. Ver [Idioma].
class TituloPantalla extends StatelessWidget {
  const TituloPantalla({
    super.key,
    required this.titulo,
    this.subtitulo,
    this.conFlecha = false,
    this.esDato = false,
  })  : _sencillo = false,
        estilo = null;

  /// Un título de una sola línea, con la letra de la barra: en español es el
  /// `Text` de siempre, sin nada alrededor.
  const TituloPantalla.sencillo(this.titulo, {super.key, this.estilo})
      : _sencillo = true,
        subtitulo = null,
        conFlecha = false,
        esDato = false;

  final bool _sencillo;

  /// La letra del título sencillo, si no es la de la barra.
  final TextStyle? estilo;

  /// Dónde estoy. Corto, y el mismo nombre que use el menú: si el menú dice
  /// «Disciplina», la barra no puede decir «Convivencia».
  final String titulo;

  /// Sobre qué. Se omite cuando no hay nada que añadir.
  final String? subtitulo;

  /// La flechita que dice que esto se puede tocar para cambiarlo.
  final bool conFlecha;

  /// El título es un dato del colegio —el nombre de una persona, de una materia,
  /// de una estación— y no se traduce aunque coincida con una palabra del
  /// glosario: una estación que se llame «Cartera» se llama así.
  final bool esDato;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Idioma.instancia,
      builder: (context, _) {
        final palabra = esDato ? null : Idioma.instancia.buscar(titulo);
        if (palabra != null) return _bilingue(context, palabra);
        if (_sencillo) return Text(titulo, style: estilo);

        return _dosLineas(
          context,
          Text(titulo, overflow: TextOverflow.ellipsis, style: _letra),
          subtitulo?.trim() ?? '',
        );
      },
    );
  }

  Widget _bilingue(BuildContext context, PalabraDelGlosario palabra) {
    final sobreQue = subtitulo?.trim() ?? '';
    final abajo = [
      // «English Quest» se llama igual en los dos: no se repite.
      if (palabra.ingles != titulo) titulo,
      if (sobreQue.isNotEmpty) sobreQue,
    ].join(' · ');

    return LayoutBuilder(
      builder: (context, hueco) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: _dosLineas(
              context,
              // Se encoge en vez de cortarse: «Failing gr…» no enseña nada.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: TextoEnIngles(palabra.ingles, estilo: _letra),
              ),
              abajo,
            ),
          ),
          // Con la letra del sistema muy grande, el año y el periodo dejan unos
          // cien píxeles: ahí se queda la palabra. El menú también la dice.
          if (hueco.maxWidth >= _minimoConAltavoz)
            AltavozDePalabra(
              palabra,
              // El color de la letra de la barra, que en «Mi cuenta» es blanca.
              color: DefaultTextStyle.of(context).style.color,
            ),
        ],
      ),
    );
  }

  static const double _minimoConAltavoz = 120;

  static const TextStyle _letra = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    // Apretadas, que las dos líneas tienen que caber en los 56 píxeles
    // de alto que mide la barra.
    height: 1.15,
  );

  Widget _dosLineas(BuildContext context, Widget arriba, String abajo) {
    // Del estilo que ya trae la barra, para que valga igual sobre fondo claro
    // que sobre uno oscuro en vez de fijar un gris que solo sirve en uno.
    final color = DefaultTextStyle.of(context).style.color;
    final apagado = color?.withValues(alpha: 0.7);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        arriba,
        if (abajo.isNotEmpty)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  abajo,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, height: 1.2, color: apagado),
                ),
              ),
              if (conFlecha)
                Icon(Icons.expand_more, size: 16, color: apagado),
            ],
          ),
      ],
    );
  }
}
