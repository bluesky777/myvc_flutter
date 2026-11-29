import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:myvc_flutter/Utils/PreferenciasAnalitica.dart';
import 'package:myvc_flutter/Utils/analitica/gtag.dart';

/// La analítica de uso, y el único sitio que habla con Firebase Analytics.
///
/// Existe por dos razones, y la segunda es la que importa:
///
/// 1. Para que apagarla, o cambiarla de proveedor, sea tocar un archivo.
/// 2. Para que **la regla de qué se puede mandar viva en un solo lugar**. La
///    regla es: a Analytics no va nada que identifique a una persona —ni
///    nombres, ni documentos, ni `alumno_id`, ni una nota, ni el nombre de un
///    grupo—. Son menores, los términos de Google lo prohíben, y ninguna de las
///    preguntas que motivan esto necesita saber quién. Ver docs/analitica.md.
///
/// Todo lo de aquí es *fire and forget* y no se espera: una métrica no puede
/// hacer esperar a un docente que está pasando notas, y menos aún tumbarle la
/// pantalla si Google no contesta.
class Analitica {
  Analitica._();

  /// Si hay una instancia viva a la que mandarle eventos.
  ///
  /// Nula mientras no se llame a [arrancar], y **nula siempre en web y en las
  /// pruebas**, donde no hay un Firebase en pie detrás: ver [arrancar]. Todo lo
  /// demás de esta clase se apoya en esto, no en [disponible].
  static FirebaseAnalytics? _analytics;

  /// El ID de medición de la versión web: la app «MyVC app web» del Firebase
  /// `micolevirtual-mobile`, registrada el 29 nov 2026. Es un flujo propio
  /// dentro de la misma propiedad que Android y que app2 («MyVC web»,
  /// G-89FECCEF6L), para que las tres se vean juntas y se distingan sin
  /// filtrar por dominio.
  static const idWeb = 'G-N83X4VKCDY';

  /// Si gtag.js ya se cargó en esta pestaña. Sólo en web; ver [aplicarPreferencia].
  static bool _web = false;

  /// Dónde se intenta medir.
  ///
  /// Android, por Firebase, y la web, por gtag.js (29 nov 2026). La web **no**
  /// pasa por Firebase: `Firebase.initializeApp()` sin opciones no encuentra
  /// proyecto allí y reventaría el arranque, y para medir basta el ID de
  /// medición. Ver [usaFirebase] e [idWeb]. iOS sigue fuera.
  ///
  /// Ojo: esto dice **dónde se quiere** medir, no si se está midiendo. Lo
  /// segundo lo dice `_analytics`, que solo deja de ser nulo si [arrancar] pudo
  /// de verdad. En `flutter test` esto vale `true` —el entorno de pruebas se
  /// presenta como Android— y aun así no se mide nada, que es lo correcto.
  static bool get disponible => kIsWeb || usaFirebase;

  /// Si la analítica de esta plataforma necesita `Firebase.initializeApp()`.
  static bool get usaFirebase =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Si el dueño de este teléfono no la ha apagado.
  ///
  /// Se lee del disco al arrancar y se conserva aquí para que consultarla no
  /// sea `async`: los sitios que cuentan algo —el `initState` de una pantalla,
  /// el guardado de una columna de notas— no pueden esperar a `SharedPreferences`
  /// solo para decidir si mandan un evento.
  ///
  /// Arranca en `true` para que el valor de partida no dependa de que el disco
  /// conteste a tiempo; si estaba apagada, [aplicarPreferencia] lo corrige unos
  /// milisegundos después, y de todas formas el propio SDK ya tiene guardado
  /// del arranque anterior que la recogida está apagada.
  static bool _activa = true;

  /// Si ahora mismo se está midiendo. Es lo que pinta el interruptor.
  static bool get activa => _activa;

  /// Enciende la analítica. Se llama una vez, después de `Firebase.initializeApp`.
  ///
  /// Si Firebase no está en pie, se queda apagada y no dice nada. El `try` no
  /// es de adorno: `FirebaseAnalytics.instance` lanza `[core/no-app]` en cuanto
  /// se toca sin haber inicializado, y eso pasa en las pruebas y pasaría en un
  /// arranque donde `initializeApp` fallara. Que el motivo de que la app no
  /// abra sea la analítica es justo lo que no puede ocurrir.
  static void arrancar() {
    if (!disponible) return;
    try {
      _analytics = FirebaseAnalytics.instance;
    } catch (_) {
      _analytics = null;
    }
  }

  /// Lee del disco si este teléfono quiere aparecer, y se lo dice al SDK.
  ///
  /// Se llama al arrancar, justo después de [arrancar]. Se hace en dos pasos
  /// —encender y luego aplicar— porque leer el disco es `async` y el arranque
  /// no debe esperar a esto para seguir montando la app.
  static Future<void> aplicarPreferencia() async {
    _activa = await PreferenciasAnalitica.activa();
    if (kIsWeb) {
      _encenderWeb();
      return;
    }
    _intentarSiempre(
      () => _analytics?.setAnalyticsCollectionEnabled(_activa),
    );
  }

  /// Enciende o apaga las estadísticas en este dispositivo, y lo recuerda.
  ///
  /// Apagarlas es de verdad: `setAnalyticsCollectionEnabled(false)` corta la
  /// recogida en el propio SDK y **el SDK lo recuerda entre arranques**, así
  /// que no queda un hueco entre que la app abre y esta preferencia se lee.
  static Future<void> cambiar(bool valor) async {
    _activa = valor;
    await PreferenciasAnalitica.setActiva(valor);
    if (kIsWeb) {
      _encenderWeb();
      return;
    }
    _intentarSiempre(() => _analytics?.setAnalyticsCollectionEnabled(valor));
  }

  /// El observador que registra los cambios de pantalla.
  ///
  /// Devuelve una lista para poder pegarla tal cual en `navigatorObservers` sin
  /// un condicional en `main`: vacía cuando no hay analítica.
  ///
  /// **Se crea una sola vez.** Esto se lee dentro del `build` de `MyApp`, y un
  /// observador nuevo en cada reconstrucción haría que el `Navigator` tuviera
  /// que soltar el viejo y enganchar el nuevo, perdiendo de paso lo que el
  /// observador sabe de la pantalla anterior — que es justo con lo que arma el
  /// `screen_view`.
  ///
  /// **Solo ve las rutas que tienen nombre.** Las que se abren con un `push`
  /// directo hay que darles `settings: RouteSettings(name: …)` o saldrían como
  /// huecos — y son justo las que más interesan. Ver docs/analitica.md → «Una
  /// trampa del código».
  static List<NavigatorObserver>? _observadores;

  static List<NavigatorObserver> get observadores {
    // En la web el observador existe siempre: si gtag.js no se cargó, lo que
    // manda se queda en [pantalla], que no hace nada.
    if (kIsWeb) return _observadores ??= [_ObservadorWeb()];

    final instancia = _analytics;
    if (instancia == null) return const [];
    return _observadores ??= [FirebaseAnalyticsObserver(analytics: instancia)];
  }

  /// Quién está usando la app, en las dos únicas dimensiones que se guardan.
  ///
  /// - [rol] separa «los docentes no la usan» de «los acudientes no la usan»,
  ///   que son dos problemas distintos.
  /// - [servidor] es de qué colegio de los quince se trata. Se guarda solo
  ///   el **host**: la URL completa no añade nada y arrastra rutas.
  ///
  /// Ninguna de las dos identifica a una persona, y no se añade una tercera:
  /// en un colegio pequeño, cruzar rol con grupo o con asignatura deja a
  /// alguien solo en una casilla.
  static void sesion({required String rol, required String servidor}) {
    if (kIsWeb) {
      if (_enWeb) gtagSet({'rol': rol, 'colegio': _host(servidor)});
      return;
    }
    _intentar(() async {
      await _analytics?.setUserProperty(name: 'rol', value: rol);
      await _analytics?.setUserProperty(
        name: 'colegio',
        value: _host(servidor),
      );
    });
  }

  /// Al cerrar sesión: olvidar quién era.
  ///
  /// Sin esto, el teléfono prestado o el del colegio seguiría contando sus
  /// pantallas bajo el rol del usuario anterior. Es el mismo cuidado que ya se
  /// tiene con el token en `AuthService.limpiar()`.
  static void olvidar() {
    if (kIsWeb) {
      if (_enWeb) gtagSet({'rol': null, 'colegio': null});
      return;
    }
    _intentar(() async {
      await _analytics?.setUserProperty(name: 'rol', value: null);
      await _analytics?.setUserProperty(name: 'colegio', value: null);
    });
  }

  /// Una pantalla que no llegó por una ruta con nombre.
  static void pantalla(String nombre) {
    if (kIsWeb) {
      // El nombre de la ruta y no la URL de verdad, como app2: la página nunca
      // lleva el id de nadie, y así tampoco podría colarse uno en el futuro.
      final ruta = nombre.startsWith('/') ? nombre : '/$nombre';
      if (_enWeb) {
        final donde = {
          'page_title': ruta,
          'page_location': '${Uri.base.origin}/app$ruta',
        };
        // Fijado también para los eventos que gtag manda por su cuenta, que si
        // no llevarían el título de la pestaña y la URL real. Lo mismo hace app2.
        gtagSetGeneral(donde);
        gtagEvento('page_view', donde);
      }
      return;
    }
    _intentar(() => _analytics?.logScreenView(screenName: nombre));
  }

  /// Un evento con sus parámetros.
  ///
  /// Los parámetros son **cantidades y nombres de pantalla**, nunca un dato de
  /// una persona: «se guardaron 28 notas» contesta lo mismo que «Ana guardó 28
  /// notas» y no arrastra a nadie.
  static void evento(String nombre, {Map<String, Object>? datos}) {
    if (kIsWeb) {
      if (_enWeb) gtagEvento(nombre, datos ?? const {});
      return;
    }
    _intentar(() => _analytics?.logEvent(name: nombre, parameters: datos));
  }

  /// Envuelve el `onRefresh` de un `RefreshIndicator` para contarlo.
  ///
  /// Tirar hacia abajo es lo que hace alguien que no se fía de lo que está
  /// viendo, y saber en qué pantalla pasa dice dónde el dato llega tarde o
  /// parece equivocado. Se envuelve en vez de poner la línea en cada sitio para
  /// que el nombre de la pantalla se escriba **una vez y al lado del uso**, y
  /// para que no haya diez formas ligeramente distintas de contar lo mismo.
  ///
  /// Devuelve la recarga tal cual: no la espera, no la cambia y no la puede
  /// romper.
  static Future<void> Function() refresco(
    String pantalla,
    Future<void> Function() recargar,
  ) {
    return () {
      evento('refresco_manual', datos: {'pantalla': pantalla});
      return recargar();
    };
  }

  /// Si en esta pestaña se puede mandar algo a gtag.
  static bool get _enWeb => _web && _activa;

  /// Carga gtag.js la primera vez que la preferencia lo permite, y pone o
  /// quita `ga-disable-<ID>`. Apagada, gtag.js **ni se descarga**: quien dijo
  /// que no, no contacta a Google en absoluto. Encender vale desde ya.
  static void _encenderWeb() {
    if (_activa && !_web) _web = gtagCargar(idWeb);
    gtagApagado(idWeb, !_activa);
  }

  /// El host de una URL de colegio, o la cadena tal cual si no se puede leer.
  static String _host(String servidor) {
    final leida = Uri.tryParse(servidor);
    final host = leida?.host;
    return (host == null || host.isEmpty) ? servidor : host;
  }

  /// Manda algo, si hay a quién y si este teléfono quiere aparecer.
  ///
  /// La comprobación de [_activa] es un cinturón sobre el tirante: apagar ya
  /// corta la recogida dentro del SDK. Está porque el interruptor tiene que ser
  /// creíble, y que ni siquiera se construya el evento es más fácil de afirmar
  /// —y de leer aquí— que fiarse de lo que hace Google por dentro.
  static void _intentar(Future<void>? Function() accion) {
    if (!_activa) return;
    _intentarSiempre(accion);
  }

  /// Ejecuta sin esperar y sin dejar que un fallo suba.
  ///
  /// Que Google no conteste, o que el paquete cambie de idea sobre qué acepta,
  /// no puede ser nunca la razón de que una pantalla se caiga.
  ///
  /// No mira [_activa] a propósito: por aquí pasa justamente la llamada que
  /// **apaga** la recogida, y filtrarla por la preferencia que acaba de
  /// cambiar la dejaría sin efecto.
  static void _intentarSiempre(Future<void>? Function() accion) {
    if (_analytics == null) return;
    try {
      accion()?.catchError((_) {});
    } catch (_) {
      // Una métrica perdida no es un fallo de la app.
    }
  }
}

/// Las pantallas de la web, con el nombre de la ruta. Hace lo que
/// `FirebaseAnalyticsObserver` en Android: sólo rutas con nombre.
class _ObservadorWeb extends RouteObserver<ModalRoute<dynamic>> {
  void _contar(Route<dynamic>? ruta) {
    final nombre = ruta?.settings.name;
    if (ruta is PageRoute && nombre != null) Analitica.pantalla(nombre);
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    _contar(route);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    _contar(newRoute);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    _contar(previousRoute);
  }
}
