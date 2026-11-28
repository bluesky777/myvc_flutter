import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:myvc_flutter/Http/AuthService.dart';
import 'package:myvc_flutter/Http/CredencialDeImagen.dart';
import 'package:myvc_flutter/Http/Server.dart';

void main() {
  final cred = CredencialDeImagen.instancia;

  setUp(() {
    AuthService.limpiar();
    Server.apuntarA('https://maranatha.micolevirtual.com');
  });

  int enHoras(int h) =>
      DateTime.now().add(Duration(hours: h)).millisecondsSinceEpoch ~/ 1000;

  Future<List<http.Request>> pedirCon(int codigo, Object cuerpo) async {
    final pedidas = <http.Request>[];
    await http.runWithClient(
      () => cred.asegurar(),
      () => MockClient((req) async {
        pedidas.add(req);
        return http.Response(jsonEncode(cuerpo), codigo);
      }),
    );
    return pedidas;
  }

  test('la pide con el Bearer y la manda en X-Credencial-Imagen', () async {
    AuthService.setToken('tok');
    final pedidas =
        await pedirCon(200, {'credencial': '7.123.abc', 'caduca': enHoras(24)});

    expect(pedidas.single.url.toString(),
        'https://maranatha.micolevirtual.com/8myvc/public/api/imagenes/credencial');
    expect(pedidas.single.headers['Authorization'], 'Bearer tok');

    final foto = Server.urlFoto('user_2/JRD_8346.JPG');
    expect(CredencialDeImagen.cabecerasPara(foto),
        {'X-Credencial-Imagen': '7.123.abc'});
  });

  test('no se le enseña a otro servidor', () {
    cred.fijar('7.123.abc', DateTime.now().add(const Duration(hours: 24)));
    expect(
        CredencialDeImagen.cabecerasPara(
            'https://img.youtube.com/vi/x/hqdefault.jpg'),
        isEmpty);
  });

  test('con más de 6 h por delante no se vuelve a pedir', () async {
    AuthService.setToken('tok');
    cred.fijar('vieja', DateTime.now().add(const Duration(hours: 10)));
    final pedidas = await pedirCon(200, {'credencial': 'nueva', 'caduca': 0});
    expect(pedidas, isEmpty);
    expect(cred.valor, 'vieja');
  });

  test('con menos de 6 h se renueva', () async {
    AuthService.setToken('tok');
    cred.fijar('vieja', DateTime.now().add(const Duration(hours: 5)));
    await pedirCon(200, {'credencial': 'nueva', 'caduca': enHoras(24)});
    expect(cred.valor, 'nueva');
  });

  test('si el servidor no la da, la app sigue sin ella', () async {
    AuthService.setToken('tok');
    await pedirCon(500, {'message': 'no'});
    expect(cred.valor, isNull);
    expect(CredencialDeImagen.cabecerasPara(Server.urlFoto('a.png')), isEmpty);
  });

  test('al salir se olvida', () {
    cred.fijar('7.123.abc', DateTime.now().add(const Duration(hours: 24)));
    AuthService.limpiar();
    expect(cred.valor, isNull);
  });

  group('los bytes, para la web', () {
    final foto = 'https://maranatha.micolevirtual.com/8myvc/public/images/perfil/user_2/JRD_8346.JPG';

    Future<T> conServidor<T>(
        Future<T> Function() hacer, Future<http.Response> Function(http.Request) responder) {
      return http.runWithClient(hacer, () => MockClient(responder));
    }

    test('se bajan con la cabecera y la segunda vez salen de memoria',
        () async {
      AuthService.setToken('tok');
      cred.fijar('c1', DateTime.now().add(const Duration(hours: 24)));
      var pedidas = 0;
      Future<http.Response> responder(http.Request req) async {
        pedidas++;
        expect(req.headers['X-Credencial-Imagen'], 'c1');
        return http.Response.bytes([1, 2, 3], 200);
      }

      expect(await conServidor(() => cred.bytesDe(foto), responder), [1, 2, 3]);
      expect(await conServidor(() => cred.bytesDe(foto), responder), [1, 2, 3]);
      expect(pedidas, 1);
      expect(cred.bytesListos(foto), [1, 2, 3]);
    });

    test('tras un 403 renueva la credencial y reintenta una vez', () async {
      AuthService.setToken('tok');
      cred.fijar('vencida', DateTime.now().add(const Duration(hours: 24)));
      final bytes = await conServidor(() => cred.bytesDe(foto), (req) async {
        if (req.url.path.endsWith('/imagenes/credencial')) {
          return http.Response(
              jsonEncode({'credencial': 'nueva', 'caduca': enHoras(24)}), 200);
        }
        return req.headers['X-Credencial-Imagen'] == 'nueva'
            ? http.Response.bytes([9], 200)
            : http.Response('', 403);
      });
      expect(bytes, [9]);
    });

    test('si la descarga ni se puede hacer, ese servidor vuelve al <img>',
        () async {
      AuthService.setToken('tok');
      cred.fijar('c1', DateTime.now().add(const Duration(hours: 24)));
      await expectLater(
          conServidor(() => cred.bytesDe(foto),
              (_) async => throw http.ClientException('CORS')),
          throwsA(isA<http.ClientException>()));
      expect(cred.puedeBajar(foto), isFalse);
      AuthService.limpiar();
      expect(cred.puedeBajar(foto), isTrue);
    });
  });
}
