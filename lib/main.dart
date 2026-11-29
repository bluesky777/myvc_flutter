import 'dart:ui' as ui;

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:hydrated_bloc/hydrated_bloc.dart';
import 'package:myvc_flutter/Controllers/LoginController.dart';
import 'package:myvc_flutter/Http/ClienteApp.dart';
import 'package:myvc_flutter/Http/Server.dart';
import 'package:myvc_flutter/Screens/RouteGenerator.dart';
import 'package:myvc_flutter/Utils/Analitica.dart';
import 'package:myvc_flutter/Utils/Avisos.dart';
import 'package:myvc_flutter/Utils/Navegador.dart';
import 'package:myvc_flutter/Utils/PreferenciasSesion.dart';
import 'package:myvc_flutter/Utils/SesionCaducada.dart';
import 'package:myvc_flutter/Utils/UriColegio.dart';
import 'package:myvc_flutter/Utils/VersionMinima.dart';
import 'package:myvc_flutter/cubit/select_server_cubit.dart';
import 'package:path_provider/path_provider.dart';

import 'Bloc/login_bloc.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // La analítica, antes de nada, para que el arranque también se cuente. Si
  // Firebase falla —sin red al abrir, un google-services.json que no llegó al
  // build— la app tiene que arrancar igual: saber cuánta gente la usa no puede
  // ser el motivo de que no se pueda usar. Ver docs/analitica.md.
  // La condición es de las dos y no solo de la analítica: los avisos push se
  // apoyan en el mismo Firebase, y encadenarlos a que la analítica esté
  // disponible sería dejar que apagar una cosa apague la otra sin decirlo.
  // En la web la analítica va por gtag.js, sin Firebase: ver Analitica.
  if (kIsWeb) await Analitica.aplicarPreferencia();

  if (Analitica.usaFirebase || Avisos.disponible) {
    try {
      await Firebase.initializeApp();

      if (Analitica.usaFirebase) {
        Analitica.arrancar();
        // Y respetar lo que este teléfono decidió la última vez. Va después de
        // arrancar y no antes porque quien lo apaga es el SDK, y para eso tiene
        // que existir. Ver PrivacidadScreen.
        await Analitica.aplicarPreferencia();
      }

      // El canal de Android y los tres caminos por los que llega un aviso. No
      // pide permiso ni se suscribe a nada: solo deja montado lo que hace falta
      // para que un aviso que llegue se vea y se pueda tocar. Ver Avisos.
      await Avisos.arrancar();
    } catch (_) {
      // Sin analítica y sin avisos, y sin ruido para quien solo quiere entrar.
    }
  }

  HydratedBloc.storage = await HydratedStorage.build(
    storageDirectory: kIsWeb
        ? HydratedStorageDirectory.web
        : HydratedStorageDirectory((await getApplicationDocumentsDirectory()).path),
  );

  // Qué versión es esta. Antes de restaurar la sesión, porque restaurarla es
  // lo que lee la versión mínima que exige el colegio y las dos se comparan.
  // Si falla, `nuestra` se queda en null y no se bloquea a nadie.
  await VersionMinima.arrancar();

  // Las cabeceras que identifican a la app, antes de la primera petición, que
  // puede ser la de restaurar la sesión. Ver ClienteApp.
  await ClienteApp.arrancar();

  // Las versiones hasta la 1.0.0+2 guardaban la contraseña en claro en
  // shared_preferences. Se borra al arrancar y no al entrar, porque quien ya
  // tiene la sesión abierta puede pasar meses sin volver a ver el login.
  await PreferenciasSesion.purgarPasswordHeredada();

  // Antes de pintar nada: si hay una sesión guardada y sigue valiendo, se
  // recupera. Es lo que hace que recargar la página en la web no tire al
  // usuario a la calle. Ver LoginController.restaurar().
  final haySesion = await LoginController().restaurar();

  // Desde aquí, un 401 de cualquier pantalla devuelve al login con el motivo
  // arriba, en vez de quedarse en «El servidor respondió 401». Después de
  // restaurar a propósito: ese 401 lo trata restaurar(). Ver SesionCaducada.
  Server.alCaducarSesion = SesionCaducada.notar;

  runApp(
    MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) => SelectServerCubit(UriColegio()),
        ),
        BlocProvider(
          create: (BuildContext buildContext) => LoginBloc(
            selectServerCubit: BlocProvider.of<SelectServerCubit>(buildContext),
          ),
        ),
      ],
      child: MyApp(haySesion: haySesion),
    ),
  );
}

class MyApp extends StatelessWidget {
  MyApp({super.key, this.haySesion = false});

  /// Si al arrancar se recuperó una sesión que el servidor da por buena.
  final bool haySesion;

  // Para las rutas. Global y no un campo de aquí porque tocar una notificación
  // ocurre fuera de todo widget —a veces con la app cerrada— y desde ahí hace
  // falta poder navegar. Ver Navegador.dart.
  final GlobalKey<NavigatorState> navigatorKey = navegadorDeLaApp;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MyVC app',
      theme: ThemeData(
        primarySwatch: Colors.blue,
      ),
      // En español, que es el idioma del colegio. Sin esto, lo que pinta
      // Material por su cuenta —el calendario, sus botones, los meses, los días
      // de la semana— salía en inglés en medio de pantallas en español.
      locale: const Locale('es'),
      supportedLocales: const [Locale('es'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // Sin `home:` a propósito: con él, la ruta '/' era siempre el login y no
      // había forma de arrancar en otra pantalla. Ahora la primera ruta se
      // decide arriba, y '/' la resuelve RouteGenerator como el login.
      initialRoute: rutaDeArranque(
        ui.PlatformDispatcher.instance.defaultRouteName,
        haySesion: haySesion,
      ),
      // Una ruta, no una pila. Flutter, ante un initialRoute como
      // '/mis-notas', monta por debajo también '/' —parte la ruta por sus
      // tramos—, y eso dejaría el login montado debajo de la pantalla del
      // usuario: se vería al volver atrás, y se construiría de balde en cada
      // arranque.
      onGenerateInitialRoutes: (ruta) => [
        RouteGenerator.generateRoute(RouteSettings(name: ruta)),
      ],
      navigatorKey: navigatorKey,
      // Vacío cuando no hay analítica, que es siempre en web y en las pruebas.
      navigatorObservers: Analitica.observadores,
      onGenerateRoute: RouteGenerator.generateRoute,
    );
  }
}

/// Con qué pantalla abre la app.
///
/// En la web, el navegador dice en qué ruta estaba: al recargar en «Mis notas»,
/// `defaultRouteName` llega como '/mis-notas' y hay que volver ahí, no al
/// principio. En el móvil llega siempre '/'.
///
/// Sin sesión no se discute: al login, aunque el navegador pida otra cosa. Es
/// lo que faltaba y por lo que recargar acababa en una pantalla que pedía datos
/// con el token en null y recibía 404 de un servidor que ni siquiera era el del
/// colegio.
String rutaDeArranque(String delNavegador, {required bool haySesion}) {
  if (!haySesion) return '/login';

  return delNavegador == '/' ? '/muro' : delNavegador;
}
