import 'package:flutter/material.dart';
import 'package:myvc_flutter/Http/Server.dart';
import 'package:myvc_flutter/Utils/Idioma.dart';

/// Elegir entre «Español» y «Primeras palabras».
///
/// Va en «Mi perfil» y no en «Configuración»: es de cada persona, y «Mi perfil»
/// es la única de las dos que ven también el alumno, el acudiente y la portería.
class SelectorDeIdioma extends StatelessWidget {
  const SelectorDeIdioma({super.key, required this.servidor});

  final Server servidor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: ListenableBuilder(
        listenable: Idioma.instancia,
        builder: (context, _) => RadioGroup<NivelDeIdioma>(
          groupValue: Idioma.instancia.nivel,
          onChanged: (elegido) {
            if (elegido != null) Idioma.instancia.elegir(elegido, servidor);
          },
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(16, 4, 16, 4),
                child: Text('Idioma del menú y los títulos',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              ),
              RadioListTile<NivelDeIdioma>(
                value: NivelDeIdioma.espanol,
                title: Text('Español'),
              ),
              RadioListTile<NivelDeIdioma>(
                value: NivelDeIdioma.palabras,
                title: Text('Primeras palabras'),
                subtitle: Text(
                  'En inglés, con el español debajo. Toca el altavoz para oír '
                  'cómo se dice.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
