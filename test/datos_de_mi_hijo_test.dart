import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:myvc_flutter/Http/AuthService.dart';
import 'package:myvc_flutter/Http/DatosDeMiHijoApi.dart';
import 'package:myvc_flutter/Http/MensajesDelServidor.dart';
import 'package:myvc_flutter/Http/Server.dart';
import 'package:myvc_flutter/Menu/MenuLateral.dart';
import 'package:myvc_flutter/Screens/DatosDeMiHijoScreen.dart';

/// El ejemplo del contrato (57-datos-de-mi-hijo.md), con un dato sin llenar.
Map<String, dynamic> ejemplo() => {
      'alumno': {'id': 812, 'nombres': 'Ana', 'apellidos': 'Pérez Gil'},
      'datos': {
        'tipo_doc': 3,
        'documento': '1023456789',
        'tipo_sangre': 'O+',
        'eps': 'Sura',
        'telefono': '6041234567',
        'celular': '3001234567',
        'direccion': 'Cra 1 # 2-3',
        'barrio': 'Centro',
        'estrato': 3,
        'religion': 'Adventista',
        'email': 'ana@x.com',
        'facebook': null,
      },
      'tipos_doc': [
        {'id': 3, 'tipo': 'Tarjeta de identidad', 'abrev': 'TI'},
        {'id': 1, 'tipo': 'Registro civil', 'abrev': 'RC'},
      ],
      'pendientes': [
        {
          'asked_id': 4410,
          'pedido_en': '2026-11-28 15:02:11',
          'pedido_por': {'tipo': 'Alumno', 'nombre': 'Ana Pérez Gil'},
          'campos': {'celular': '3109876543'},
        },
      ],
      'resueltos_recientes': [
        {
          'campo': 'barrio',
          'valor_pedido': 'Centro',
          'estado': 'aprobado',
          'resuelto_en': '2026-11-27 10:00:00',
        },
        {
          'campo': 'tipo_doc',
          'valor_pedido': '1',
          'estado': 'rechazado',
          'resuelto_en': '2026-11-26 09:00:00',
        },
      ],
    };

/// Contesta el GET con [datos] y el PUT con [codigoPut]/[cuerpoPut], y apunta
/// lo que le piden.
class ServidorFingido extends Server {
  ServidorFingido({
    Map<String, dynamic>? datos,
    this.codigoGet = 200,
    this.codigoPut = 200,
    this.cuerpoPut = '{"asked_id":4411,"cambios":{"eps":"Sanitas"}}',
  }) : datos = datos ?? ejemplo();

  final Map<String, dynamic> datos;
  final int codigoGet;
  final int codigoPut;
  final String cuerpoPut;

  final List<String> gets = [];
  final List<({String direccion, dynamic params})> puts = [];

  @override
  Future get(String direccion) async {
    gets.add(direccion);
    return http.Response(
        codigoGet == 200
            ? jsonEncode(datos)
            : '{"message":"This action is unauthorized."}',
        codigoGet);
  }

  @override
  Future put(String direccion, params) async {
    puts.add((direccion: direccion, params: params));
    return http.Response(cuerpoPut, codigoPut);
  }
}

void main() {
  setUp(AuthService.limpiar);

  group('lo que trae el GET', () {
    test('se lee entero, y el tipo de documento por su nombre', () {
      final d = DatosDeMiHijo.fromJson(ejemplo());

      expect(d.alumnoId, 812);
      expect(d.nombreCompleto, 'Ana Pérez Gil');
      expect(d.datos['estrato'], '3');
      expect(d.datos['facebook'], isNull);
      expect(
          d.legible('tipo_doc', d.datos['tipo_doc']), 'Tarjeta de identidad');
      expect(d.pendientes.single.porTipo, 'Alumno');
      expect(d.pedidoAbiertoDe('celular')?.askedId, 4410);
      expect(d.pedidoAbiertoDe('eps'), isNull);
      expect(d.resueltos.map((r) => r.aprobado), [true, false]);
    });

    test('de dos pedidos abiertos sobre el mismo dato manda el último', () {
      final j = ejemplo();
      (j['pendientes'] as List).add({
        'asked_id': 4412,
        'pedido_en': '2026-11-28 16:00:00',
        'pedido_por': {'tipo': 'Acudiente', 'nombre': 'Luz Gil'},
        'campos': {'celular': '3110000000'},
      });

      final d = DatosDeMiHijo.fromJson(j);

      expect(d.pedidoAbiertoDe('celular')?.campos['celular'], '3110000000');
    });

    test('va a la ruta del alumno, y pide JSON', () async {
      final s = ServidorFingido();
      await traerDatosDeMiHijo(s, 812);

      expect(s.gets, ['/mis-hijos/812/datos']);
      // Sin la cabecera, el 422 de la corrección vuelve como redirección.
      expect(Server.pideJson('/mis-hijos/812/datos/correccion'), isTrue);
    });

    test('un 403 se dice en castellano, no con la frase de Laravel', () async {
      final s = ServidorFingido(codigoGet: 403);

      expect(
        () => traerDatosDeMiHijo(s, 99),
        throwsA(isA<FalloDelServidor>().having((f) => f.mensaje, 'mensaje',
            'No puedes ver los datos de este alumno.')),
      );
    });
  });

  group('la corrección', () {
    test('estrato y tipo de documento viajan como número', () async {
      final s = ServidorFingido();
      final r = await pedirCorreccion(
          s, 812, {'estrato': '4', 'tipo_doc': '1', 'eps': ' Sanitas '});

      expect(r.resultado, ResultadoDeCorreccion.enviada);
      expect(s.puts.single.direccion, '/mis-hijos/812/datos/correccion');
      expect(s.puts.single.params,
          {'estrato': 4, 'tipo_doc': 1, 'eps': 'Sanitas'});
    });

    test('nada distinto del valor actual', () async {
      final s = ServidorFingido(cuerpoPut: '{"asked_id":null,"cambios":{}}');
      final r = await pedirCorreccion(s, 812, {'eps': 'Sura'});

      expect(r.resultado, ResultadoDeCorreccion.sinCambios);
    });

    test('409: el alumno sin cuenta, con la frase del servidor', () async {
      final s = ServidorFingido(
          codigoPut: 409,
          cuerpoPut: '{"message":"Este alumno no tiene usuario en la '
              'plataforma: pide la corrección en secretaría."}');
      final r = await pedirCorreccion(s, 812, {'eps': 'Sanitas'});

      expect(r.resultado, ResultadoDeCorreccion.sinCuenta);
      expect(r.mensaje, contains('secretaría'));
    });

    test('422: marca los campos que nombra `errors`', () async {
      final s = ServidorFingido(
          codigoPut: 422,
          cuerpoPut: '{"message":"Revisa los datos.","errors":'
              '{"email":["The email field must be a valid email address."]}}');
      final r = await pedirCorreccion(s, 812, {'email': 'x'});

      expect(r.resultado, ResultadoDeCorreccion.invalida);
      expect(r.errores, {'email'});
    });

    test('la app frena lo que el servidor rechazaría', () {
      final correo = campoPorClave('email')!;
      final estrato = campoPorClave('estrato')!;
      final eps = campoPorClave('eps')!;

      expect(problemaDelValor(eps, '  '), isNotNull);
      expect(problemaDelValor(eps, 'x' * 256), isNotNull);
      expect(problemaDelValor(correo, 'ana@'), isNotNull);
      expect(problemaDelValor(correo, 'ana@x.com'), isNull);
      expect(problemaDelValor(estrato, '7'), isNotNull);
      expect(problemaDelValor(estrato, '6'), isNull);
    });

    test('son exactamente las doce claves del contrato', () {
      expect(camposDelAlumno.map((c) => c.clave).toSet(), {
        'tipo_doc',
        'documento',
        'tipo_sangre',
        'eps',
        'telefono',
        'celular',
        'direccion',
        'barrio',
        'estrato',
        'religion',
        'email',
        'facebook',
      });
    });
  });

  group('la pantalla del alumno', () {
    Future<void> montar(WidgetTester tester, ServidorFingido s) async {
      tester.view.physicalSize = const Size(430, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      AuthService.user = UserAutenticado(username: 'ana', tipo: 'Alumno')
        ..personaId = 812;

      await tester
          .pumpWidget(MaterialApp(home: DatosDeMiHijoScreen(server: s)));
      await tester.pumpAndSettle();
    }

    testWidgets('enseña lo que hay, lo que falta y lo pedido',
        (WidgetTester tester) async {
      final s = ServidorFingido();
      await montar(tester, s);

      expect(s.gets, ['/mis-hijos/812/datos']);
      expect(
          find.descendant(
              of: find.byType(AppBar), matching: find.text('Mis datos')),
          findsOneWidget);
      expect(find.text('Sura'), findsOneWidget);
      expect(find.text('Tarjeta de identidad'), findsOneWidget);
      expect(find.text('Sin dato'), findsOneWidget);
      expect(find.text('Esperando a secretaría'), findsOneWidget);
      expect(find.text('Pedido: 3109876543'), findsOneWidget);
      expect(find.text('Aprobado'), findsOneWidget);
      expect(find.text('Rechazado'), findsOneWidget);
    });

    testWidgets('pide sólo lo que se cambió, y vuelve a traer los datos',
        (WidgetTester tester) async {
      final s = ServidorFingido();
      await montar(tester, s);

      await tester.tap(find.text('Pedir una corrección'));
      await tester.pumpAndSettle();

      expect(find.text('Cambia algún dato para enviar'), findsOneWidget);

      await tester.enterText(
          find.byKey(const ValueKey('campo-eps')), 'Sanitas');
      await tester.pump();
      expect(find.text('Antes: Sura'), findsOneWidget);

      await tester.tap(find.text('Enviar 1 cambio a secretaría'));
      await tester.pumpAndSettle();

      expect(s.puts.single.params, {'eps': 'Sanitas'});
      expect(
          find.text('Pedido enviado. Secretaría lo revisará.'), findsOneWidget);
      expect(s.gets.length, 2);
    });

    testWidgets('un dato vaciado no sale: es corrección, no borrado',
        (WidgetTester tester) async {
      final s = ServidorFingido();
      await montar(tester, s);

      await tester.tap(find.text('Pedir una corrección'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('campo-eps')), '');
      await tester.pump();
      await tester.tap(find.text('Enviar 1 cambio a secretaría'));
      await tester.pumpAndSettle();

      expect(s.puts, isEmpty);
      expect(find.textContaining('No se puede dejar vacío'), findsOneWidget);
    });

    testWidgets('el 409 se queda en el formulario con su frase',
        (WidgetTester tester) async {
      final s = ServidorFingido(
          codigoPut: 409,
          cuerpoPut: '{"message":"Este alumno no tiene usuario en la '
              'plataforma: pide la corrección en secretaría."}');
      await montar(tester, s);

      await tester.tap(find.text('Pedir una corrección'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('4'));
      await tester.pump();
      await tester.tap(find.text('Enviar 1 cambio a secretaría'));
      await tester.pumpAndSettle();

      expect(s.puts.single.params, {'estrato': 4});
      expect(find.textContaining('no tiene usuario en la plataforma'),
          findsOneWidget);
      expect(find.text('Pedir una corrección'), findsOneWidget);
    });
  });

  group('la opción del menú', () {
    Future<List<String?>> montar(WidgetTester tester) async {
      tester.view.physicalSize = const Size(800, 2000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final visitadas = <String?>[];
      await tester.pumpWidget(MaterialApp(
        home: MenuLateral(),
        onGenerateRoute: (settings) {
          visitadas.add(settings.name);
          return MaterialPageRoute(builder: (_) => const SizedBox());
        },
      ));
      await tester.pump();
      return visitadas;
    }

    testWidgets('el alumno la ve como «Mis datos»',
        (WidgetTester tester) async {
      AuthService.user = UserAutenticado(username: 'a', tipo: 'Alumno');
      final visitadas = await montar(tester);

      await tester.tap(find.text('Mis datos'));
      await tester.pumpAndSettle();

      expect(visitadas, contains('/datos-de-mi-hijo'));
    });

    testWidgets('el acudiente, como «Datos de mi hijo»',
        (WidgetTester tester) async {
      AuthService.user = UserAutenticado(username: 'b', tipo: 'Acudiente');
      final visitadas = await montar(tester);

      await tester.tap(find.text('Datos de mi hijo'));
      await tester.pumpAndSettle();

      expect(visitadas, contains('/datos-de-mi-hijo'));
    });

    testWidgets('el personal no: tiene la ficha del alumno',
        (WidgetTester tester) async {
      AuthService.user = UserAutenticado(username: 'c', tipo: 'Profesor');
      await montar(tester);

      expect(find.text('Datos de mi hijo'), findsNothing);
      expect(find.text('Mis datos'), findsNothing);
    });
  });
}
