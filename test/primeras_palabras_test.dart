import 'dart:convert';
import 'dart:io';
import 'dart:ui' show LocaleStringAttribute;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:myvc_flutter/Http/AuthService.dart';
import 'package:myvc_flutter/Http/Server.dart';
import 'package:myvc_flutter/Menu/MenuLateral.dart';
import 'package:myvc_flutter/Utils/Idioma.dart';
import 'package:myvc_flutter/Utils/VozBilingue.dart';
import 'package:myvc_flutter/Widgets/SelectorDeIdioma.dart';
import 'package:myvc_flutter/Widgets/TituloPantalla.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// `GET idioma` y `PUT idioma`, con el código y el cuerpo que se le pidan.
class ServidorFingido extends Server {
  int codigo = 200;
  String? nivel;
  String propuesto = 'espanol';
  final List<String> pedidos = [];

  http.Response _respuesta() => http.Response(
      codigo == 200 ? jsonEncode({'nivel': nivel, 'propuesto': propuesto}) : '',
      codigo);

  @override
  Future get(String direccion) async {
    pedidos.add('GET $direccion');
    return _respuesta();
  }

  @override
  Future put(String direccion, params) async {
    pedidos.add('PUT $direccion ${params['nivel']}');
    if (codigo == 200) nivel = params['nivel'];
    return _respuesta();
  }
}

const glosario = '{"Notas": ["Grades", "grades", "notas"],'
    ' "Inicio": ["Home", "home", "inicio"],'
    ' "Cartera": ["Payments"]}';

void main() {
  final idioma = Idioma.instancia;
  late List<String> sonaron;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Server.urlServer = 'https://colegio.test';
    AuthService.user = UserAutenticado(id: 7, username: 'x', tipo: 'Profesor');
    idioma.limpiar();
    sonaron = [];
    VozBilingue.reproducir = (archivo) async => sonaron.add(archivo);
  });

  tearDown(() {
    idioma.limpiar();
    AuthService.limpiar();
    Server.urlServer = '';
  });

  Future<void> barra(WidgetTester tester, Widget titulo,
      {double ancho = 360, double letra = 1}) async {
    tester.view.physicalSize = Size(ancho, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      builder: (context, hijo) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(letra)),
        child: hijo!,
      ),
      home: Scaffold(appBar: AppBar(title: titulo)),
    ));
  }

  group('el título', () {
    testWidgets('en español es el de siempre, sin nada alrededor',
        (tester) async {
      idioma.ponerParaPruebas(NivelDeIdioma.espanol, glosario);

      await barra(tester,
          const TituloPantalla(titulo: 'Notas', subtitulo: '2026 · Periodo 3'));
      expect(find.text('Notas'), findsOneWidget);
      expect(find.text('2026 · Periodo 3'), findsOneWidget);
      expect(find.byType(IconButton), findsNothing);

      // El sencillo ocupa lo mismo que el Text al que reemplaza.
      await barra(tester, const Text('Notas'));
      final antes = tester.getRect(find.text('Notas'));
      await barra(tester, const TituloPantalla.sencillo('Notas'));
      expect(tester.getRect(find.text('Notas')), antes);
    });

    testWidgets('en palabras: el inglés, y debajo el español con lo suyo',
        (tester) async {
      idioma.ponerParaPruebas(NivelDeIdioma.palabras, glosario);

      await barra(tester,
          const TituloPantalla(titulo: 'Notas', subtitulo: '2026 · Periodo 3'));

      expect(find.text('Grades'), findsOneWidget);
      expect(find.text('Notas · 2026 · Periodo 3'), findsOneWidget);

      final altavoz = find.byTooltip('Escuchar Grades');
      expect(tester.getSize(altavoz).shortestSide, greaterThanOrEqualTo(44));

      await tester.tap(altavoz);
      await tester.pump();
      expect(sonaron, ['bilingue/en/grades.mp3', 'bilingue/es/notas.mp3']);
    });

    testWidgets('cabe en la barra con la letra del sistema al doble',
        (tester) async {
      idioma.ponerParaPruebas(NivelDeIdioma.palabras, glosario);

      await barra(
        tester,
        const TituloPantalla(
            titulo: 'Notas', subtitulo: 'María Fernanda Rodríguez Castañeda'),
        letra: 2,
      );

      expect(tester.takeException(), isNull);
      final abajo = find.textContaining('Notas ·');
      expect(tester.getRect(abajo).bottom, lessThanOrEqualTo(56));
      expect(tester.getRect(find.text('Grades')).top, greaterThanOrEqualTo(0));
    });

    testWidgets('sin traducir, sale en español; sin voz, sin altavoz',
        (tester) async {
      idioma.ponerParaPruebas(NivelDeIdioma.palabras, glosario);

      await barra(tester, const TituloPantalla(titulo: 'Devolver'));
      expect(find.text('Devolver'), findsOneWidget);
      expect(find.byType(IconButton), findsNothing);

      await barra(tester, const TituloPantalla(titulo: 'Cartera'));
      expect(find.text('Payments'), findsOneWidget);
      expect(find.byType(IconButton), findsNothing);
    });

    testWidgets('el nombre que puso el colegio no se traduce', (tester) async {
      idioma.ponerParaPruebas(NivelDeIdioma.palabras, glosario);

      await barra(tester, const TituloPantalla(titulo: 'Cartera', esDato: true));
      expect(find.text('Cartera'), findsOneWidget);
      expect(find.text('Payments'), findsNothing);
    });

    testWidgets('el inglés va marcado como inglés', (tester) async {
      idioma.ponerParaPruebas(NivelDeIdioma.palabras, glosario);
      await barra(tester, const TituloPantalla(titulo: 'Notas'));

      final etiqueta = tester
          .getSemantics(find.text('Grades'))
          .getSemanticsData()
          .attributedLabel;
      expect(
        etiqueta.attributes.whereType<LocaleStringAttribute>().single.locale,
        const Locale('en', 'US'),
      );
    });
  });

  group('el menú', () {
    Future<void> menu(WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: const MenuLateral(),
        onGenerateRoute: (ruta) => MaterialPageRoute(
            builder: (_) => Scaffold(body: Text('en ${ruta.name}'))),
      ));
      await tester.pump();
    }

    testWidgets('en español no cambia nada', (tester) async {
      idioma.ponerParaPruebas(NivelDeIdioma.espanol, glosario);
      await menu(tester);

      expect(find.text('Notas'), findsOneWidget);
      expect(find.text('Grades'), findsNothing);
      expect(find.byType(IconButton), findsNothing);
    });

    testWidgets('el altavoz suena sin salir del menú, y el resto abre',
        (tester) async {
      idioma.ponerParaPruebas(NivelDeIdioma.palabras, glosario);
      await menu(tester);

      expect(find.text('Grades'), findsOneWidget);
      expect(find.text('Notas'), findsOneWidget);
      // Fuera del glosario de estas pruebas: como siempre.
      expect(find.text('Unidades'), findsOneWidget);

      await tester.tap(find.byTooltip('Escuchar Grades'));
      await tester.pumpAndSettle();
      expect(sonaron, hasLength(2));
      expect(find.byType(MenuLateral), findsOneWidget);

      await tester.tap(find.text('Grades'));
      await tester.pumpAndSettle();
      expect(find.text('en /notas'), findsOneWidget);
    });
  });

  group('el nivel', () {
    test('sin elegir, vale lo que propone el colegio', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      await idioma.recordar();
      await idioma.preguntar(ServidorFingido()..propuesto = 'palabras');
      expect(idioma.nivel, NivelDeIdioma.palabras);
    });

    test('un colegio sin actualizar (404) sigue con lo del teléfono', () async {
      final servidor = ServidorFingido()..codigo = 404;
      await idioma.elegir(NivelDeIdioma.palabras, servidor);
      idioma.limpiar();

      await idioma.recordar();
      expect(idioma.nivel, NivelDeIdioma.palabras);
      await idioma.preguntar(servidor);
      expect(idioma.nivel, NivelDeIdioma.palabras);

      // Y cuando el colegio se actualiza, se entera de lo que se eligió.
      servidor.codigo = 200;
      await idioma.preguntar(servidor);
      expect(servidor.nivel, 'palabras');
      await idioma.preguntar(servidor);
      expect(servidor.pedidos.last, 'GET /idioma');
    });

    test('la siguiente cuenta no hereda el nivel', () async {
      await idioma.elegir(NivelDeIdioma.palabras, ServidorFingido());

      AuthService.user = UserAutenticado(id: 8, username: 'y');
      await idioma.recordar();
      expect(idioma.nivel, NivelDeIdioma.espanol);
    });

    testWidgets('se elige en Mi perfil y llega al servidor', (tester) async {
      final servidor = ServidorFingido();
      idioma.ponerParaPruebas(NivelDeIdioma.espanol, glosario);
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(body: SelectorDeIdioma(servidor: servidor))));

      await tester.tap(find.text('Primeras palabras'));
      await tester.pumpAndSettle();

      expect(idioma.nivel, NivelDeIdioma.palabras);
      expect(servidor.pedidos, ['PUT /idioma palabras']);
    });
  });

  // Desde la 1.5.1 las voces no van en la app: se bajan de `<colegio>/up2/bilingue/`, que publica
  // el front (`myvc_front/app2/public/bilingue`). Se miran allí si ese repo está al lado; si no, la
  // prueba se salta en vez de dar un verde que no comprobó nada.
  final vocesDeLaWeb = Directory('../myvc_front/app2/public/bilingue');
  test('cada palabra con voz tiene sus dos archivos en la web, de donde la baja la app', () {
    final palabras =
        Idioma.leerGlosario(File(Idioma.rutaDelGlosario).readAsStringSync());
    expect(palabras['Notas']!.ingles, 'Grades');

    for (final p in palabras.values.where((p) => p.suena)) {
      for (final ruta in ['en/${p.vozEnIngles}', 'es/${p.vozEnEspanol}']) {
        expect(File('${vocesDeLaWeb.path}/$ruta.mp3').existsSync(), isTrue,
            reason: ruta);
      }
    }
  }, skip: vocesDeLaWeb.existsSync() ? false : 'sin myvc_front al lado');
}
