import 'package:flutter/material.dart';
import 'package:myvc_flutter/Utils/Avisos.dart';
import 'package:myvc_flutter/Screens/ActividadesScreen.dart';
import 'package:myvc_flutter/Screens/BuscarEnMatriculasScreen.dart';
import 'package:myvc_flutter/Screens/EstacionesScreen.dart';
import 'package:myvc_flutter/Screens/Login/LoginAnimScreen.dart';
import 'package:myvc_flutter/Screens/MiAsistenciaScreen.dart';
import 'package:myvc_flutter/Screens/MiCuentaScreen.dart';
import 'package:myvc_flutter/Screens/MisCompetenciasScreen.dart';
import 'package:myvc_flutter/Screens/MisNotasScreen.dart';
import 'package:myvc_flutter/Screens/MuroScreen.dart';
import 'package:myvc_flutter/Screens/NotasPerdidasScreen.dart';
import 'package:myvc_flutter/Screens/NotasScreen.dart';
import 'package:myvc_flutter/Screens/PanelScreen.dart';
import 'package:myvc_flutter/Screens/DatosDeMiHijoScreen.dart';
import 'package:myvc_flutter/Screens/MiDisciplinaScreen.dart';
import 'package:myvc_flutter/Screens/MiMatriculaScreen.dart';
import 'package:myvc_flutter/Screens/PrivacidadScreen.dart';
import 'package:myvc_flutter/Screens/NotificacionesScreen.dart';
import 'package:myvc_flutter/Screens/UnidadesScreen.dart';
import 'package:myvc_flutter/Screens/UsuariosScreen.dart';
import 'package:myvc_flutter/Screens/ActualizarScreen.dart';
import 'package:myvc_flutter/Utils/VersionMinima.dart';
import 'package:myvc_flutter/Screens/AsistenciaClaseScreen.dart';
import 'package:myvc_flutter/Screens/ConfiguracionScreen.dart';
import 'package:myvc_flutter/Screens/DisciplinaGrupoScreen.dart';
import 'package:myvc_flutter/Screens/MiDiaScreen.dart';
import 'package:myvc_flutter/Screens/PortafolioScreen.dart';
import 'package:myvc_flutter/Screens/FaltasAlumnoScreen.dart';
import 'package:myvc_flutter/Screens/MiPerfilScreen.dart';
import 'package:myvc_flutter/Models/PorteriaModel.dart';
import 'package:myvc_flutter/Screens/PorteriaScreen.dart';
import 'package:myvc_flutter/Screens/MiCarneScreen.dart';
import 'package:myvc_flutter/Screens/MisPqrsScreen.dart';
import 'package:myvc_flutter/Http/AuthService.dart';
import 'package:myvc_flutter/Utils/PermisosPorteria.dart';

import 'AlumTardanzaColeScreen.dart';
import 'InglesScreen.dart';
import 'JuegosScreen.dart';

class RouteGenerator {
  static Route<dynamic> generateRoute(RouteSettings settings) {
    // Antes que nada, y para todas las rutas: si esta versión ya no la acepta
    // el colegio, no se entra a ninguna parte. Va aquí y no en cada pantalla
    // porque una puerta que se comprueba en veinte sitios es una puerta que un
    // día se queda sin comprobar en uno.
    //
    // Y no bloquea por sospecha: `bloquea` solo dice que sí cuando el servidor
    // mandó un número que se entiende y esta app se queda corta. Ver
    // VersionMinima.
    //
    // El login se deja pasar, y no es una rendija: son quince colegios con
    // una sola app, y el número lo pone cada colegio en su servidor. Sin esto,
    // a quien tenga cuenta en dos y le bloquee el primero no le quedaría forma
    // de llegar a la pantalla de entrar para usar el segundo, que sí acepta su
    // versión. No debilita nada, porque entrar vuelve a leer el número: si el
    // colegio nuevo también lo exige, la puerta se cierra otra vez al salir
    // del login.
    const fuera = ['/actualizar', '/login', '/'];

    if (VersionMinima.bloquea && !fuera.contains(settings.name)) {
      return MaterialPageRoute(
        settings: const RouteSettings(name: '/actualizar'),
        builder: (context) => const ActualizarScreen(),
      );
    }

    switch (settings.name) {
      case '/actualizar':
        return MaterialPageRoute(
            settings: settings, builder: (context) => const ActualizarScreen());
      // '/' es el login: es donde cae quien abre la app sin sesión, y antes lo
      // resolvía el `home:` de MaterialApp, que se quitó para poder arrancar en
      // otra pantalla al recuperar la sesión.
      case '/':
      case '/login':
        // El argumento es el motivo por el que se llegó sin pedirlo: la sesión
        // venció. Ver SesionCaducada.
        final aviso = settings.arguments;
        return MaterialPageRoute(
            settings: settings,
            builder: (context) =>
                LoginAnimScreen(aviso: aviso is String ? aviso : null));
      // La cuenta que sólo es de portería no tiene muro: el servidor no la deja
      // salir de `porteria/*`. Todo lo que lleva a «Inicio» —el login, la
      // sesión recuperada, el menú— la deja en la portería.
      case '/muro':
        return MaterialPageRoute(
            settings: settings,
            builder: (context) => AuthService.user.esSoloPorteria
                ? const PorteriaScreen()
                : MuroScreen());
      // El argumento es el modo con que abre: «Novedades de uniforme» del menú
      // manda ModoDeEntrada.soloNovedad; sin él, «Tardanza», como siempre.
      case '/porteria':
        final modo = settings.arguments;
        return MaterialPageRoute(
            settings: settings,
            builder: (context) => PorteriaScreen(
                modo: modo is ModoDeEntrada ? modo : ModoDeEntrada.tardanza));
      case '/mi-carne':
        return MaterialPageRoute(
            settings: settings, builder: (context) => const MiCarneScreen());
      // PQRS del acudiente (9 oct 2026). El detalle y «Radicar» se abren con
      // push desde ésta; el aviso de respuesta llega con su `pqrs_id`.
      case '/mis-pqrs':
        return MaterialPageRoute(
            settings: settings,
            builder: (context) => MisPqrsScreen(
                aviso: settings.arguments is AvisoDePqrs
                    ? settings.arguments as AvisoDePqrs
                    : null));
      case '/mis-notas':
        return MaterialPageRoute(
            settings: settings,
            builder: (context) => MisNotasScreen(
                aviso: settings.arguments is AvisoDeNotas
                    ? settings.arguments as AvisoDeNotas
                    : null));
      // Las demás pantallas de actividades —responder, entregar, mis
      // respuestas— se abren con push directo desde ésta: reciben la fila de
      // la bandeja ya cargada, por lo mismo que la ficha de disciplina.
      case '/actividades':
        return MaterialPageRoute(
            settings: settings,
            builder: (context) => ActividadesScreen(
                aviso: settings.arguments is AvisoDeActividad
                    ? settings.arguments as AvisoDeActividad
                    : null));
      case '/juegos':
        return MaterialPageRoute(
            settings: settings, builder: (context) => const JuegosScreen());
      case '/ingles':
        return MaterialPageRoute(
            settings: settings, builder: (context) => const InglesScreen());
      case '/mi-asistencia':
        return MaterialPageRoute(
            settings: settings, builder: (context) => MiAsistenciaScreen());
      // El estado de cuenta, a donde lleva el recordatorio de tesorería.
      case '/mi-cuenta':
        return MaterialPageRoute(
            settings: settings,
            builder: (context) => MiCuentaScreen(
                aviso: settings.arguments is AvisoDeCartera
                    ? settings.arguments as AvisoDeCartera
                    : null));
      case '/datos-de-mi-hijo':
        return MaterialPageRoute(
            settings: settings,
            builder: (context) => const DatosDeMiHijoScreen());
      case '/mi-disciplina':
        return MaterialPageRoute(
            settings: settings,
            builder: (context) => const MiDisciplinaScreen());
      case '/mi-matricula':
        return MaterialPageRoute(
            settings: settings,
            builder: (context) => const MiMatriculaScreen());
      case '/mi-perfil':
        return MaterialPageRoute(
            settings: settings, builder: (context) => const MiPerfilScreen());
      case '/privacidad':
        return MaterialPageRoute(
            settings: settings, builder: (context) => const PrivacidadScreen());
      case '/notificaciones':
        return MaterialPageRoute(
            settings: settings,
            builder: (context) => const NotificacionesScreen());
      case '/notas':
        return MaterialPageRoute(
            settings: settings, builder: (context) => NotasScreen());
      case '/notas-perdidas':
        return MaterialPageRoute(
            settings: settings, builder: (context) => NotasPerdidasScreen());
      case '/unidades':
        return MaterialPageRoute(
            settings: settings, builder: (context) => UnidadesScreen());
      case '/mis-competencias':
        return MaterialPageRoute(
            settings: settings,
            builder: (context) => const MisCompetenciasScreen());
      // Solo la de entrada tiene nombre. La ficha del alumno, el editor de
      // situaciones y los uniformes se abren con push directo: reciben modelos
      // ya cargados y devuelven el alumno recalculado, y por una ruta con
      // nombre eso viaja como `Object?` y hay que creerse el tipo al bajarlo.
      case '/mi-dia':
        return MaterialPageRoute(
            settings: settings, builder: (context) => const MiDiaScreen());
      case '/portafolio':
        return MaterialPageRoute(
            settings: settings, builder: (context) => const PortafolioScreen());
      case '/disciplina':
        return MaterialPageRoute(
            settings: settings, builder: (context) => DisciplinaGrupoScreen());
      case '/configuracion':
        return MaterialPageRoute(
            settings: settings, builder: (context) => ConfiguracionScreen());
      case '/usuarios':
        return MaterialPageRoute(
            settings: settings, builder: (context) => UsuariosScreen());
      case '/estaciones':
        return MaterialPageRoute(
            settings: settings, builder: (context) => EstacionesScreen());
      case '/buscar-matriculas':
        return MaterialPageRoute(
            settings: settings,
            builder: (context) => BuscarEnMatriculasScreen());
      case '/panel':
        return MaterialPageRoute(
            settings: settings, builder: (context) => PanelScreen());
      case '/alum-tardanza-cole':
        return MaterialPageRoute(
            settings: settings, builder: (context) => AlumTardanzaColeScreen());
      case '/asistencia-clase':
        final argsClase = settings.arguments as AsistenciaClaseArgs;
        return MaterialPageRoute(
            settings: settings,
            builder: (context) => AsistenciaClaseScreen(args: argsClase));
      case '/faltas-alumno':
        final args = settings.arguments as FaltasAlumnoArgs;
        return MaterialPageRoute(
            settings: settings,
            builder: (context) => FaltasAlumnoScreen(args: args));
      default:
        // Y no PanelScreen. Mandar lo desconocido al panel hacía que un nombre
        // de ruta mal escrito no fallara: simplemente llevaba a otro sitio, y
        // eso se busca durante horas. Mejor que se vea dónde está el error.
        return MaterialPageRoute(
          settings: settings,
          builder: (context) => _RutaDesconocida(nombre: settings.name),
        );
    }
  }
}

/// Lo que se ve cuando se navega a una ruta que no existe.
class _RutaDesconocida extends StatelessWidget {
  const _RutaDesconocida({this.nombre});

  final String? nombre;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Ruta desconocida')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.wrong_location, size: 48),
              SizedBox(height: 12),
              Text(
                'No existe ninguna pantalla en «${nombre ?? 'sin nombre'}».',
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => Navigator.pushNamedAndRemoveUntil(
                    context, '/muro', (_) => false),
                child: Text('Ir al inicio'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
