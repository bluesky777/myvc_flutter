import 'package:myvc_flutter/Http/MensajesDelServidor.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'dart:async';
import 'dart:convert';

import 'package:myvc_flutter/Http/AuthService.dart';
import 'package:myvc_flutter/Http/CredencialDeImagen.dart';
import 'package:myvc_flutter/Utils/Analitica.dart';
import 'package:myvc_flutter/Utils/Avisos.dart';
import 'package:myvc_flutter/Http/Server.dart';
import 'package:myvc_flutter/Utils/ContextoAcademico.dart';
import 'package:myvc_flutter/Utils/VersionMinima.dart';
import 'package:myvc_flutter/Utils/HorarioDeHoy.dart';
import 'package:myvc_flutter/Utils/Idioma.dart';
import 'package:myvc_flutter/Utils/JsonBackend.dart';
import 'package:myvc_flutter/Utils/MuroEnMemoria.dart';
import 'package:myvc_flutter/Utils/VerificacionSesion.dart';
import 'package:myvc_flutter/Utils/EsquemaServidor.dart';
import 'package:myvc_flutter/Utils/PreferenciasSesion.dart';
import 'package:myvc_flutter/Utils/SesionGuardada.dart';
import 'package:myvc_flutter/Utils/VotacionPendiente.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract class LoginBaseController {
  Future<String> login(
    String username,
    String password,
    bool isLocal,
    String servidorElegido,
  );
  Future<String> logout();
}

class LoginController implements LoginBaseController {
  @override
  Future<String> login(
    String username,
    String password,
    bool isLocal,
    String servidorElegido,
  ) async {
    if (isLocal) {
      // https, salvo si apunta a la red local. Ver EsquemaServidor.
      servidorElegido = conEsquema(servidorElegido);
    }

    var server = Server();
    http.Response response;

    try {
      response = await server.credentials(
        username,
        password,
        servidorElegido,
        otro: isLocal,
      );
    } catch (err) {
      // Ni siquiera hubo respuesta: la dirección no existe, no responde, o el
      // navegador la bloqueó. Se nombra la URL, que casi siempre es el fallo.
      throw LoginException(
        'No se pudo conectar con ${Server.urlApi}\n'
        'Revisa la dirección del servidor.',
      );
    }

    final parsed = _cuerpoJson(response);

    if (response.statusCode != 200) {
      throw LoginException(_mensajeDeError(response, parsed));
    }

    final token = parsed == null ? null : parsed['el_token'];
    if (token == null) {
      throw LoginException(
        'El servidor respondió correctamente pero sin token.\n${Server.urlApi}',
      );
    }

    AuthService.setToken('$token');
    var res = await server.login();
    // Las fotos, logos y firmas la exigen desde el 28 nov 2026. Antes de entrar,
    // para que la primera pantalla no salga con iniciales. Nunca lanza.
    await CredencialDeImagen.instancia.asegurar();

    // La respuesta de /login trae el contexto del usuario y antes se
    // descartaba, así que la app nunca supo con qué cuenta estaba abierta.
    // Sin ese dato el menú no podía mostrarlo, y usar la sesión de otro
    // docente no se notaba por ningún lado.
    try {
      tomarUsuarioDe(jsonDecode(res.body), usernameDeRespaldo: username);
    } catch (err) {
      // El contexto es un extra: si no llega, la sesión sigue siendo válida.
      AuthService.user.username = username;
      debugPrint('No se pudo leer el contexto del usuario: $err');
    }

    // El idioma de los títulos de esta persona: lo de este teléfono antes de la
    // primera pantalla, y lo del servidor cuando llegue. Ver Idioma.
    await Idioma.instancia.recordar();
    unawaited(Idioma.instancia.preguntar(server));

    await SesionGuardada.guardar(
      token: '$token',
      servidor: servidorElegido,
      // El cuerpo tal cual: al arrancar se relee con el mismo código que lo
      // acaba de leer aquí, así que no hay dos formas de entenderlo.
      usuario: res.body,
      local: isLocal,
    );

    // Entrar es la mejor prueba que hay de que el token vale: el servidor
    // acaba de emitirlo. Sellarlo aquí es lo que evita que el primer arranque
    // después de entrar gaste otra vez el `GET /years`, y es la mitad del
    // invariante que sostiene VerificacionSesion —la otra mitad la cumple
    // logout(), que lo borra—.
    await VerificacionSesion.sellar();

    // Los temas de avisos de quien acaba de entrar. No hace nada si el permiso
    // no está concedido —el primer día no lo está, y lo ofrece el muro— ni si
    // el colegio no contesta: enterarse de una nota nueva no puede ser el
    // motivo de que entrar falle. Ver Avisos.
    await Avisos.sincronizar(server);

    final preferences = await SharedPreferences.getInstance();

    if (await PreferenciasSesion.guardarDatos()) {
      // El usuario, para no volver a teclearlo. La contraseña no: entrar sin
      // teclear nada ya lo resuelve el token que se acaba de guardar, así que
      // dejarla en claro no compraba nada. Ver PreferenciasSesion.
      await preferences.setString(PreferenciasSesion.claveUsername, username);
    } else {
      // El equipo es compartido: no queda rastro para el docente siguiente.
      await preferences.remove(PreferenciasSesion.claveUsername);
    }

    _contarSesion();

    return 'Token recibido';
  }

  /// Le dice a la analítica qué clase de usuario entró y de qué colegio.
  ///
  /// Las dos únicas dimensiones que se guardan, y ninguna identifica a nadie:
  /// ver [Analitica.sesion] y docs/analitica.md.
  ///
  /// El orden importa porque los roles se solapan —un administrador suele ser
  /// también docente—: alumno y acudiente primero, porque son los que tienen
  /// una app distinta; y de los del personal, administrador antes que docente,
  /// porque un coordinador ve todos los grupos y su uso no se parece al de
  /// quien da clase.
  void _contarSesion() {
    final usuario = AuthService.user;

    final rol = usuario.esAlumno
        ? 'alumno'
        : usuario.esAcudiente
            ? 'acudiente'
            : usuario.esAdmin
                ? 'admin'
                : usuario.esDocente
                    ? 'docente'
                    : 'otro';

    Analitica.sesion(rol: rol, servidor: Server.urlServer);
  }

  /// Vuelve a abrir la sesión guardada, si la hay y si sigue valiendo.
  ///
  /// Se llama al arrancar, antes de pintar nada. Apunta al servidor del
  /// colegio, pone el token y le pregunta al servidor quién es —`POST /login`,
  /// la misma llamada que hace la app nada más entrar—, que de paso devuelve el
  /// año y el periodo del usuario.
  ///
  /// Devuelve false si no había sesión o si el servidor ya no la acepta —token
  /// caducado, clave cambiada, cuenta desactivada—, y entonces deja todo
  /// limpio para que la app arranque en el login. Un fallo de red no cuenta
  /// como sesión inválida, pero tampoco se puede seguir sin saber quién es el
  /// usuario, así que también manda al login: es lo único honesto cuando no se
  /// puede comprobar.
  Future<bool> restaurar() async {
    final guardada = await SesionGuardada.leer();
    if (guardada == null) return false;

    Server.apuntarA(guardada.servidor, otro: guardada.local);
    AuthService.setToken(guardada.token);

    try {
      tomarUsuarioDe(jsonDecode(guardada.usuario));
    } catch (err) {
      // Lo guardado no se entiende: es de una versión anterior de la app o
      // quedó a medias. Se tira y se entra a mano, que es un mal menor.
      debugPrint('La sesión guardada no se pudo leer: $err');
      await _tirarLaSesion();
      return false;
    }

    // Las señas del colegio de la última vez —sigla y logo—, antes de comprobar
    // nada: si el token está sellado no habrá `/years` en este arranque, y la
    // barra abriría sin ellas.
    await ContextoAcademico.instancia.recordarSenasDelColegio();

    await Idioma.instancia.recordar();

    final vale = await _tokenSigueValiendo();
    if (vale) {
      _contarSesion();
      unawaited(Idioma.instancia.preguntar(Server()));
      // Sin esperarla: las imágenes se repintan solas cuando llega.
      unawaited(CredencialDeImagen.instancia.asegurar());
      // Repasar las suscripciones en cada arranque, pero **sin forzar** la
      // petición del catálogo: se trae como mucho una vez por semana. Ver
      // AvisosGuardados.cadaCuanto.
      unawaited(Avisos.sincronizar(Server(), forzar: false));
    }

    return vale;
  }

  /// Si el servidor todavía acepta el token guardado.
  ///
  /// Se pregunta con `GET /years` y no con `POST /login`, aunque este último
  /// sería lo natural: el login está limitado a cinco por minuto y por IP, y en
  /// un colegio todos salen por la misma. Con cada recarga gastando una, el
  /// sexto en recargar se quedaría fuera sin haber tecleado nada. /years exige
  /// token igual, no está limitada, y devuelve poco.
  ///
  /// Un 401 es un no: el token caducó, o le cambiaron la clave, o
  /// desactivaron la cuenta. Cualquier otro fallo —sin red, servidor caído, un
  /// 500— no dice nada sobre el token, así que la sesión se queda y se sigue
  /// con lo guardado; ya fallará lo que tenga que fallar, con su mensaje.
  Future<bool> _tokenSigueValiendo() async {
    // Si se comprobó hace poco, no se vuelve a preguntar. `/years` no es la
    // consulta barata que parece: `YearsController::getIndex` trae todos los
    // años y luego lanza otra consulta por los periodos de cada uno, y de esa
    // respuesta aquí solo se mira el código de estado. Pagarlo en cada arranque
    // en frío daba igual con cincuenta docentes; con las familias dentro es la
    // factura de cada vez que alguien abre la app, y llega en ráfaga detrás de
    // cada notificación. Lo que se pierde a cambio está escrito, sin adornos,
    // en VerificacionSesion.
    if (!await VerificacionSesion.hayQueComprobar()) return true;

    try {
      final res = await Server().get('/years');

      // Solo el 401. El 403 es «esto no te toca» con la sesión bien: la cuenta
      // de portería lo recibe en `/years` («Esta cuenta es sólo de portería»,
      // CuentaDePorteria en 8myvc), y tratarlo como token muerto la echaba
      // cada seis horas.
      if (res.statusCode == 401) {
        await _tirarLaSesion();
        return false;
      }

      // De paso, las señas del colegio: su sigla y su logo. Esta respuesta ya
      // las trae —`/years` selecciona `y.*` y une `images` por `logo_id`— y
      // hasta hoy se tiraba entera mirándole solo el código. Son gratis en el
      // arranque en frío, que es lo único que este proyecto puede permitirse
      // pagar por un rótulo.
      ContextoAcademico.instancia.tomarSenasDelColegio(res.body);

      // Solo se sella cuando el servidor contestó de verdad. Un fallo de red
      // no prueba nada, y sellarlo sería regalarle seis horas de silencio a
      // una sesión de la que no se sabe nada.
      await VerificacionSesion.sellar();

      return true;
    } catch (err) {
      debugPrint('No se pudo comprobar la sesión guardada: $err');
      return true;
    }
  }

  /// La salida por un 401 en mitad del uso. Ver SesionCaducada.
  ///
  /// Sin `login/logout`: el token ya está muerto, y el servidor lo diría con
  /// otro 401.
  Future<void> cerrarSesionCaducada() => _tirarLaSesion();

  Future<void> _tirarLaSesion() async {
    // También aquí, que es la otra puerta de salida: por aquí se cierra sesión
    // sin pasar por el menú —un 401, o lo guardado ilegible— y los temas hay
    // que soltarlos igual.
    await Avisos.soltarTodo();
    AuthService.limpiar();
    // El rol y el colegio de la analítica, como en logout(): quien entre
    // después no puede contar bajo los del que se fue.
    Analitica.olvidar();
    VersionMinima.limpiar();
    ContextoAcademico.instancia.limpiar();
    HorarioDeHoy.instancia.limpiar();
    Idioma.instancia.limpiar();
    // La elección abierta de quien se va, y la marca de que ya se le avisó. Las
    // dos son de esta sesión: en una tablet compartida, dejarlas puestas le
    // ofrecería votar a la siguiente persona una elección que no es la suya.
    VotacionPendiente.instancia.limpiar();
    // El muro guardado lleva los nombres y las fotos de los acudidos de quien
    // se va, y el sello dice que su token estaba bien. Las dos cosas son de la
    // sesión que se está tirando y ninguna puede sobrevivirle. Ver
    // MuroEnMemoria y VerificacionSesion.
    MuroEnMemoria.instancia.limpiar();
    await VerificacionSesion.olvidar();
    await SesionGuardada.borrar();
  }

  /// Llena el usuario y el contexto con lo que devuelve `POST /login`.
  ///
  /// Lo comparten entrar y recuperar la sesión: son el mismo dato leído en dos
  /// momentos, y tenerlo escrito dos veces era la forma de que un día se
  /// leyeran distinto.
  static void tomarUsuarioDe(dynamic cuerpo, {String? usernameDeRespaldo}) {
    final datos = Map<String, dynamic>.from(cuerpo as Map);

    final nombre = [datos['nombres'], datos['apellidos']]
        .where((parte) => parte != null && '$parte'.trim().isNotEmpty)
        .join(' ');

    AuthService.user.id = entero(datos['user_id']);
    AuthService.user.personaId = entero(datos['persona_id']);
    AuthService.user.tipo = texto(datos['tipo']);
    AuthService.user.username = '${datos['username'] ?? usernameDeRespaldo ?? ''}';
    AuthService.user.nombres = nombre.isEmpty ? null : nombre;
    AuthService.user.sexo = '${datos['sexo'] ?? 'M'}';
    AuthService.user.imagenNombre = texto(datos['imagen_nombre']);
    AuthService.user.prematrAntiguos = siONo(datos['prematr_antiguos']) ?? false;
    AuthService.user.isSuperuser = entero(datos['is_superuser']) == 1;
    AuthService.user.roles = _rolesDe(datos['roles']);
    AuthService.user.perms = _permsDe(datos['perms']);
    // Los módulos que el colegio pagó: ver UserAutenticado.modulos.
    AuthService.user.modulos = _modulosDe(datos['modulos']);

    // El año y el periodo con los que entra. De aquí cuelga todo lo demás.
    ContextoAcademico.instancia.tomarDelLogin(datos);

    // Y si esta versión de la app todavía vale. Va aquí porque este
    // método es el único sitio por el que pasan las dos formas de
    // entrar —con usuario y contraseña, y recuperando la sesión
    // guardada—, así que ninguna se lo salta. Ver VersionMinima.
    VersionMinima.tomarDe(datos);

    // Y si hoy hay una votación abierta en la que le falta votar. **Viene en
    // esta misma respuesta**: lo calcula `App\Services\VotacionesPendientes` en
    // el servidor y lo cuelga en la clave `votaciones`, que sólo aparece cuando
    // hay alguna. De ahí salen la tarjeta de la portada y el aviso que se abre
    // solo, sin una petición más. Ver VotacionPendiente.
    VotacionPendiente.instancia.tomarDelLogin(datos);
  }

  /// El cuerpo como mapa, o null si no vino JSON —una página de error de nginx,
  /// por ejemplo—. Antes eso reventaba en jsonDecode antes de poder explicarlo.
  Map<String, dynamic>? _cuerpoJson(dynamic response) {
    try {
      final decodificado = jsonDecode(response.body);
      return decodificado is Map<String, dynamic> ? decodificado : null;
    } catch (_) {
      return null;
    }
  }

  String _mensajeDeError(dynamic response, Map<String, dynamic>? parsed) {
    final codigo = response.statusCode;
    final error = parsed == null ? null : parsed['error'];

    if (error == 'invalid_credentials') {
      return 'Usuario o contraseña incorrectos.';
    }
    if (error == 'too_many_attempts') {
      final segundos = parsed!['segundos'];
      return segundos == null
          ? 'Demasiados intentos fallidos. Espera un momento.'
          : 'Demasiados intentos fallidos. Espera $segundos segundos.';
    }
    if (error != null) {
      return 'El servidor rechazó el ingreso: $error ($codigo).';
    }
    // El límite de `throttle:login` —cinco por minuto, por IP y por cuenta— lo
    // pone el middleware antes del controlador y vuelve como HTML, sin el
    // `too_many_attempts` de arriba. Sin esto se leía «¿Es esta la dirección
    // correcta?», y en un colegio todos salen por la misma IP.
    if (codigo == 429) {
      return 'Demasiados intentos seguidos desde esta red. Espera un minuto y '
          'vuelve a intentarlo.';
    }
    // Un 503 durante un despliegue no es una dirección equivocada.
    if (codigo >= 500) return fraseDeFallo(codigo);
    if (parsed == null) {
      return 'Respuesta inesperada del servidor ($codigo).\n'
          '¿Es esta la dirección correcta?\n${Server.urlApi}';
    }
    return fraseDeFallo(codigo, response.body);
  }

  @override
  Future<String> logout() async {
    // Antes que nada, y sin excusas: soltar los temas de Firebase. Si no, el
    // teléfono prestado —o el del colegio— sigue recibiendo los avisos del
    // alumno anterior. Ver Avisos.soltarTodo.
    await Avisos.soltarTodo();
    // Y el token en el servidor (8 oct 2026): sin esto seguía valiendo hasta 24 h
    // después de salir, en el teléfono y en cualquier sitio donde se hubiera
    // copiado. `putLogout` lo lee de la cabecera y borra el par entero. Sin
    // esperar mucho: si no hay red, se sale igual.
    if (AuthService.user.token != null) {
      try {
        await Server()
            .put('/login/logout', {})
            .timeout(const Duration(seconds: 5));
      } catch (_) {}
    }
    AuthService.limpiar();
    // Y el rol y el colegio de la analítica: en un teléfono prestado o en el
    // del colegio, si no, las pantallas del siguiente se contarían bajo el rol
    // del anterior. Es el mismo cuidado que AuthService.limpiar() tiene con el
    // token.
    Analitica.olvidar();
    // Y el token del disco, o el próximo arranque entraría solo con la sesión
    // de quien acaba de salir.
    await SesionGuardada.borrar();
    // El año y el periodo son de quien entró: no pueden quedarse puestos para
    // el docente siguiente, que es lo mismo que ya se cuida con el token. Y con
    // ellos las clases de hoy, que si no le dirían al siguiente cuántas clases
    // tenía el anterior.
    ContextoAcademico.instancia.limpiar();
    HorarioDeHoy.instancia.limpiar();
    Idioma.instancia.limpiar();
    // Y el muro guardado, por lo mismo y con más motivo: lleva dentro los
    // nombres y las fotos de los acudidos de quien se va.
    MuroEnMemoria.instancia.limpiar();
    // La elección abierta y la marca de «ya se le avisó» son de esta sesión: sin
    // borrarlas, a la siguiente persona de una tablet compartida se le ofrecería
    // votar una elección que no es la suya.
    VotacionPendiente.instancia.limpiar();
    // El sello de la comprobación también es de esta sesión. Sin borrarlo,
    // quien entre después heredaría seis horas de «ya se comprobó» que no le
    // corresponden. Es la otra mitad del invariante de VerificacionSesion.
    await VerificacionSesion.olvidar();
    // La versión mínima es de un colegio, no de este teléfono: son quince
    // colegios y una sola app, y el que se queda es el número del colegio del
    // que se acaba de salir.
    VersionMinima.limpiar();

    // Manda la casilla: si este dispositivo es de uno, cerrar sesión no tiene
    // por qué hacerle reescribir las credenciales. En el equipo compartido se
    // desmarca, y entonces no queda nada para el docente siguiente.
    if (!await PreferenciasSesion.guardarDatos()) {
      final preferences = await SharedPreferences.getInstance();
      await preferences.remove(PreferenciasSesion.claveUsername);
    }

    return "";
  }
}

class LoginException implements Exception {
  final String mensaje;

  LoginException(this.mensaje);

  @override
  String toString() => mensaje;
}

/// Los nombres de los roles que manda /login, en minúsculas.
///
/// Vienen como filas de la tabla `roles`, cada una con su `name`. Se normalizan
/// aquí para no tener que recordar en cada comparación si el colegio escribió
/// 'Admin' o 'admin'.
Set<String> _rolesDe(dynamic crudos) {
  if (crudos is! List) return {};

  final nombres = <String>{};
  for (final rol in crudos) {
    final nombre = rol is Map ? rol['name'] : rol;
    if (nombre == null) continue;

    final limpio = nombre.toString().trim().toLowerCase();
    if (limpio.isNotEmpty) nombres.add(limpio);
  }
  return nombres;
}

/// Los nombres de los permisos que manda /login, en minúsculas.
///
/// Es una **lista plana de cadenas** —no filas con `name`, como los roles— con
/// los permisos de todos sus roles juntos, y con repetidos: el backend
/// reagrupa por rol y un permiso que dan dos roles sale dos veces. El `Set` los
/// deja en uno.
///
/// Se lee aparte de [_rolesDe] porque son dos cosas distintas que hoy se
/// parecen: un rol es un cargo del colegio y un permiso es una puerta, y el día
/// que una de las dos listas cambie de forma no debe arrastrar a la otra.
Set<String> _permsDe(dynamic crudos) {
  if (crudos is! List) return {};

  final nombres = <String>{};
  for (final permiso in crudos) {
    if (permiso == null) continue;

    final limpio = permiso.toString().trim().toLowerCase();
    if (limpio.isNotEmpty) nombres.add(limpio);
  }
  return nombres;
}

/// `usuario.modulos` del login —`{"cartera": true}`— como el conjunto de los
/// encendidos, en minúsculas. Lo que no sea un mapa, vacío.
///
/// **No hace falta refrescarlo aparte**, aunque la sesión guardada sea una
/// copia del login y no se renueve: el token que da `login/credentials` dura
/// 24 h fijas (`sesion.legado_ttl`, y nunca más de `sesion.maximo` desde el
/// login), y la app no lo refresca. O sea que nadie pasa más de un día sin
/// volver a entrar, y cada entrada trae los módulos de ese momento.
Set<String> _modulosDe(dynamic crudos) {
  if (crudos is! Map) return {};

  return {
    for (final entrada in crudos.entries)
      if (siONo(entrada.value) == true) '${entrada.key}'.trim().toLowerCase(),
  };
}
