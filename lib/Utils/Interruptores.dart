/// Lo que está escrito en la app pero todavía no se puede encender.
///
/// **Por qué existe este archivo, que es lo que hay que entender antes de tocar
/// un valor de aquí.** El backend vive en `app/`, que es **una copia por
/// colegio**, y `myvc_flutter` es **una sola app para todos**. O sea que entre
/// que un endpoint nuevo se fusiona y está en todos los servidores hay una
/// ventana en la que existe para unos colegios y no para otros — y en esa
/// ventana la app es la misma para todos.
///
/// ## La condición NO lleva un número, y eso se aprendió por las malas
///
/// Aquí ponía **«los quince»**, con su fecha y su porqué, y **estuvo mal desde
/// el 30 de agosto de 2026**: ese día entró `lal` —montado en la otra cuenta de
/// cPanel, `lalvirtual.edu.co`— y volvieron a ser **dieciséis**. Antes habían
/// sido dieciséis, luego quince durante cinco días por una baja, y luego
/// dieciséis otra vez. Lo levantó la sesión de la API el 19 sep 2026 y se
/// comprobó desde aquí en `8myvc/docs/DESPLIEGUE.md:966` y `:143`: **el bucle de
/// despliegue devuelve 17 carpetas — dieciséis colegios y `demo`**.
///
/// **Así que el número se quita de la condición.** Un recuento escrito en un
/// docblock envejece en silencio y **falla del lado peligroso**: quien verifique
/// «los quince» habiendo dieciséis enciende un interruptor con un colegio sin
/// desplegar, y el fallo le sale a ése en la pantalla que usa todos los días.
/// La condición buena es **«todos los que recorre el bucle de despliegue»**, que
/// no hay que mantener al día porque se lee del servidor cada vez.
///
/// Y ojo con la segunda cuenta: el `for` de `micolev1` **no alcanza a `lal`**.
/// Un despliegue que sólo corra ese bucle deja un colegio atrás sin avisar.
///
/// Llamar «a ver si está» es la respuesta equivocada: gasta un 404 antes de caer
/// al camino viejo, y multiplicado por los colegios que aún no lo tengan es
/// exactamente la carga que este proyecto lleva un año evitando en un hosting
/// compartido.
///
/// Así que el camino viejo sigue siendo el que corre, el nuevo queda escrito y
/// probado, y **encenderlo es cambiar un `false` por un `true` aquí**.
///
/// ## Cómo se enciende uno
///
/// 1. Que el endpoint esté **desplegado en todos los colegios** —los que
///    devuelve el bucle, las dos cuentas de cPanel incluidas—. No fusionado en
///    el backend: desplegado. Es la única condición, y no se puede comprobar
///    desde la app.
///
///    Y «desplegado» se comprueba por el **hash de la tanda**, no por `main`:
///    lo que corre es el commit que Joseth verificó igual en todos, y `main` va
///    por delante. La pregunta no es «¿está en `main`?» sino «¿el commit que
///    trae esto es ancestro del hash desplegado?».
/// 2. Cambiar el valor aquí.
/// 3. Publicar la app.
///
/// Los tres pasos, en ese orden. Encender antes del despliegue rompe a los
/// colegios que van rezagados, y para ellos el fallo sale en la pantalla que
/// usan todos los días.
class Interruptores {
  Interruptores._();

  /// Guardar una columna de notas con `PUT notas/lote` en vez de una a una.
  ///
  /// Lo que ahorra **no son las peticiones**: cada `notas/update` llama al
  /// recalculador, que agrega **todas** las notas de la asignatura y el periodo
  /// y sólo después se queda con un alumno. Una columna de treinta notas son
  /// treinta agregados de la asignatura entera, veintinueve para tirarlos. El
  /// lote recalcula **una vez** por par (asignatura, periodo).
  ///
  /// Ver docs/backend-pendiente.md §1.
  static const bool notasLote = false;

  /// La ficha de disciplina para el alumno y el acudiente,
  /// con `GET disciplina/mis-fichas`.
  ///
  /// **Encendido el 26 de agosto de 2026.** La ruta entró en el backend con el
  /// commit `83bf717` (23 ago), que es ancestro de `eb95cbc`, la tanda que
  /// Joseth desplegó el 25 ago **con el mismo hash en todos** (quince ese día:
  /// `lal` entró el 30 ago). Y
  /// `git diff eb95cbc HEAD` no toca ni una línea de `getMisFichas`, así que lo
  /// que corre es lo mismo que se leyó para escribir esto.
  ///
  /// Ver docs/backend-pendiente.md §2 y docs/disciplina.md → «La ficha del
  /// alumno y del acudiente».
  static const bool disciplinaMisFichas = true;

  /// La pantalla «Mis competencias» del docente, del modelo plano por
  /// competencias. Ver `docs/competencias.md`.
  ///
  /// **Lo que espera no es una ruta: son dos columnas.** La pantalla agrupa las
  /// asignaturas del docente en pares (materia, grado) —porque el plan de área
  /// se escribe por ahí y no por asignatura— y para eso necesita `materia_id` y
  /// `grado_id`, que `asignaturas/listasignaturas` **no manda todavía**.
  ///
  /// Están escritas en el backend desde el 19 sep 2026 —`fe95da8`, rama
  /// `feat/materia-id-y-grado-id-en-asignaturas`, con el gemelo de
  /// `PiarsAsignaturasController` tocado en el mismo commit— pero **sin fundir a
  /// `main` y sin desplegar**, que son dos pasos más y los da Joseth.
  ///
  /// **Sin ellas la pantalla no sale vacía: sale diciendo que no las tiene.**
  /// `clasesDelDocente` cuenta aparte las asignaturas que no puede resolver, y
  /// eso es a propósito — una lista vacía y «tu colegio aún no tiene esto» se
  /// leen igual, y no son lo mismo.
  ///
  /// Las siete rutas de `desempenos/` tampoco están desplegadas: están en `main`
  /// de `8myvc` (`8329718`). O sea que este interruptor espera a **dos** cosas,
  /// y las dos se comprueban por el hash de la tanda.
  static const bool competenciasDocente = false;

  /// Las frases del boletín de un grupo entero, con `GET` y
  /// `PUT frases_asignatura/grupo/{asignatura_id}`.
  ///
  /// **Lo que enciende no es una pantalla más: arregla dos cosas que la app
  /// hace mal hoy.** Las frases se ponen de una en una —una petición por
  /// frase— y **siempre en el periodo de la sesión**, porque el `postStore`
  /// viejo escribe en `$user->periodo_id` y no mira lo que se le mande. Medido
  /// por el front sobre «Transición» de 2018 —18 matriculados, 7 asignaturas—,
  /// un periodo entero pasa de **322 peticiones a 14**.
  ///
  /// Las dos rutas entraron con el contrato de preescolar (`53b50fa`) y están
  /// en `main` de `8myvc` **sin desplegar**, así que apagado el camino viejo
  /// sigue siendo el que corre: [FichaAlumnoNotasScreen] no cambia y lo único
  /// que esconde este `false` es el botón del libro de notas.
  ///
  /// Y cuando se encienda, las de una en una **se quedan**: la ficha de un
  /// alumno no necesita el grupo. Ver `docs/competencias.md` §9 y
  /// [FrasesDelGrupoScreen].
  static const bool frasesPorGrupo = false;

  /// Pedir el muro por `GET muro/app` en vez de por `ChangesAsked/to-me`.
  ///
  /// **Lo que ahorra es peso, y el peso es casi todo calendario.** `to-me` es
  /// el cajón de sastre del panel del front web: a un acudiente le manda
  /// **108 KB** de los que la app lee unos **5**, y el 99 % es la tabla
  /// `calendario` entera —593 filas, ninguna de 2026— que **esta app no lee en
  /// ningún rol**. (Medido en septiembre; desde 8myvc 88a9814b va acotada al
  /// año, pero sigue siendo lo más pesado de la respuesta.)
  ///
  /// Y lo que lo hace urgente no es el coste medio sino **el pico, que lo
  /// fabrica el push**: una notificación de «ya están las notas» abre cientos
  /// de teléfonos en el mismo medio minuto, sobre un hosting de un núcleo.
  ///
  /// **La respuesta nueva es un subconjunto de la vieja, con los mismos
  /// nombres de clave**, así que encender esto no cambia una línea de lo que
  /// lee [traerMuro]: cambia la dirección y nada más. Cada rol recibe lo que ya
  /// recibía, ni una clave de más — y ninguno recibe `eventos`.
  ///
  /// **Encendido el 28 nov 2026 para el docente, la familia y el alumno** (ver
  /// [rutaDelMuro]). `muro/app` (8myvc 997945ee) está en los diecisiete desde
  /// 21629bfd, y la rama del docente de `to-me` se volvió cara el 23 nov
  /// (b44df464: calcula el avance de todas las asignaturas del año en cada
  /// apertura).
  ///
  /// La familia necesita además `prematricula/familia` (8myvc dcea523b), porque
  /// `muro/app` no trae la prematrícula. **Esta versión no puede salir antes
  /// de que esa ruta esté desplegada**: con la campaña abierta, la tarjeta no
  /// saldría. El `Usuario` sigue en `to-me`.
  ///
  /// Ver `docs/backend-pendiente.md` §5.
  static const bool muroApp = true;

  /// Las estaciones del día de matrículas, atendidas desde el teléfono.
  ///
  /// **Lo que espera cambió el 20 sep 2026 por la tarde, y a mejor.** Esto decía
  /// «espera a que se autoricen ocho rutas que no existen». Existen: la familia
  /// `estaciones/*` entera está escrita en `main` de `8myvc`
  /// (`routes/api/estaciones.php`), y son **nueve** —la novena,
  /// `PUT estaciones/nota/{id}/resuelta`, salió de un hueco que esta app
  /// encontró escribiendo las pantallas—.
  ///
  /// **Así que ya no espera a una decisión: espera a un despliegue.** Que es una
  /// espera distinta y mucho más corta, pero se comprueba igual: por el hash de
  /// la tanda, no por `main`. Y hoy `main` acumula meses sin desplegar.
  ///
  /// **Lo que hay escrito detrás de este `false`** son tres pantallas —elegir
  /// estación, la cola y la ficha— con su capa de datos y sus modelos. No están
  /// a medias: están enteras y apagadas, que es lo que hace barato encender el
  /// día que las ocho rutas estén desplegadas.
  ///
  /// **Apagado, la entrada NO sale en el menú, y eso es la mitad del diseño.**
  /// `docs/estaciones.md` §2.8: *«si el colegio no configuró estaciones, la
  /// entrada del menú no aparece — no una pantalla vacía que parezca rota»*. Una
  /// lista vacía y «esto todavía no existe» **se leen igual y no son lo mismo**,
  /// y aquí hay una tercera que tampoco lo es: «tu colegio no armó el recorrido».
  /// Por eso el día que esto se encienda **siguen haciendo falta dos puertas**,
  /// como en [competenciasDocente]: el interruptor espera al despliegue, y la
  /// respuesta de `GET estaciones` dice si **este** colegio tiene recorrido.
  ///
  /// **Y una que estuvo abierta unas horas y ya no lo está.** Aquí ponía que la
  /// cola no era fiable porque `cerrado_at` se escribía con `COALESCE` —una
  /// sola vez— y un paso reabierto seguiría contando como cerrado. **Está
  /// arreglado el mismo día** (`RequisitosController.php:305-308`): reabrir pone
  /// `cerrado_por` y `cerrado_at` a NULL, y **`devuelto` cuenta como reabrir**,
  /// que es más de lo que esta app había pedido y es lo correcto — un paso
  /// devuelto es un paso que se sigue debiendo.
  ///
  /// Se deja escrito en vez de borrado porque la corrección **vino de medir el
  /// modo de fallo, no de leer el código**: una pantalla que miente en silencio
  /// no la encuentra nadie leyendo.
  ///
  /// ## Para probarlo sin publicar nada (24 sep 2026)
  ///
  /// Sigue `false` en la app que se publica. Para encenderlo en un teléfono de
  /// pruebas, sin tocar este archivo:
  ///
  ///     flutter run --dart-define=ESTACIONES=true \
  ///       --dart-define=RECORRIDO_MATRICULA=true --dart-define=MI_MATRICULA=true
  ///
  /// (más el `--dart-define=SERVIDOR=…` de siempre). Es `const` igual: un
  /// `--dart-define` se resuelve al compilar, así que un APK de la tienda
  /// construido sin él lleva el `false`.
  /// Receta entera en `docs/estaciones.md` §8.
  ///
  /// **Encendido desde el 16 oct 2026**, con 8myvc `4f0ffa51` en los dieciocho
  /// colegios: lo de arriba es la historia. Para apagarlo en una prueba,
  /// `--dart-define=ESTACIONES=false`. Ver `docs/estaciones.md` §9.
  static const bool estaciones =
      bool.fromEnvironment('ESTACIONES', defaultValue: true);

  /// El recorrido de matrícula de una persona, con `GET requisitos/recorrido/{id}`.
  ///
  /// **Se separa de [estaciones] a propósito, y ésa es la gracia.** Esa ruta
  /// **no es de las ocho**: la entregó Joseth el 20 sep 2026 en la tanda del día
  /// de matrículas y está en `main` de `8myvc`. O sea que **esta pantalla no
  /// espera a que se autoricen las ocho rutas**: espera solo a un despliegue, y
  /// puede encenderse meses antes que el resto del módulo.
  ///
  /// Es la que contesta *«¿y mi hija en qué va?»*, que era la mitad de la
  /// pregunta con la que nació todo esto, y la contesta **sin nada del día de
  /// matrículas montado**: sirve el lunes siguiente, en la secretaría, con la
  /// mamá delante.
  ///
  /// **Lo que hay al lado no lleva interruptor**, y conviene saber por qué: la
  /// búsqueda por nombre y por apellido usa `PUT buscar/por-nombre` y
  /// `por-apellido`, que llevan desplegadas desde mucho antes. Buscar funciona
  /// hoy; abrir el recorrido de lo encontrado es lo que espera.
  ///
  /// Para probarlo: `--dart-define=RECORRIDO_MATRICULA=true` (ver [estaciones]).
  static const bool recorridoDeMatricula =
      bool.fromEnvironment('RECORRIDO_MATRICULA', defaultValue: true);

  /// «Mi proceso»: lo que ve la FAMILIA, con `GET requisitos/mi-recorrido/{id}`.
  ///
  /// **No es el mismo interruptor que [recorridoDeMatricula] y no puede serlo**,
  /// aunque las dos pantallas enseñen los mismos pasos. Son dos rutas, dos
  /// guards y dos despliegues distintos: `requisitos/recorrido` está en
  /// `origin/main` de `8myvc` desde el 20 sep 2026 y `mi-recorrido` entró
  /// después, en el merge `74d5028`, que el 20 sep **seguía sin empujar**.
  /// Colgarlas del mismo `bool` encendería una de las dos contra una ruta que
  /// todavía da 404.
  ///
  /// **Lo que abre esta pantalla es el círculo que quedaba sin cerrar.** El
  /// aviso que le llega al acudiente dice «Laura fue devuelta en Documentos.
  /// Abre la app para ver por qué» y **no lleva el motivo dentro**, a propósito:
  /// una notificación se lee en la pantalla bloqueada de un bus. El motivo lo
  /// escribió un docente para que lo lea la familia, y se lee aquí. Sin esta
  /// pantalla, el aviso apunta a un sitio que no existe — *y un aviso que
  /// apunta a un sitio que no existe es peor que no avisar, porque enseña que
  /// los avisos no sirven*.
  ///
  /// **No depende del push**, que Joseth descartó el 20 sep 2026. Sirve igual
  /// entrando a mano, que es como se va a usar el primer año.
  ///
  /// Para probarlo: `--dart-define=MI_MATRICULA=true` (ver [estaciones]).
  static const bool miMatricula =
      bool.fromEnvironment('MI_MATRICULA', defaultValue: true);

  /// Votar desde el teléfono: personero, contralor y los demás cargos.
  ///
  /// **Lo que espera es un despliegue, y de los grandes.** El módulo de
  /// votaciones de `8myvc` se rehízo de raíz el 22 de septiembre de 2026
  /// (`docs/migracion/11-votaciones.md` §8) y su despliegue son **seis
  /// migraciones, dos de ellas destructivas**: la `400000` tira
  /// `vt_participantes` y la `600000` borra filas de `vt_votos`. Van colegio por
  /// colegio, y hasta que corran en uno **la mitad de lo que esta app llama no
  /// existe ahí**:
  ///
  /// - `votaciones/en-accion-inscrito` **llevaba en 500** desde la migración del
  ///   voto, porque leía una columna tirada. O sea que en un colegio a medio
  ///   desplegar no da 404: da 500, que es peor de diagnosticar.
  /// - `resultados/{id}` y `censo/*` son rutas **nuevas**: ahí sí, 404.
  /// - `votos/store` **existe en los dos mundos y contesta distinto**. Antes
  ///   devolvía 200 con un `msg` dentro y **reemplazaba el voto anterior**;
  ///   ahora es 201, o 409/423/403/422. Una app que lea los códigos contra un
  ///   servidor viejo leería un «ya votaste» como si el voto hubiera entrado.
  ///
  /// Ese tercer punto es el que hace que este interruptor no sea prudencia sino
  /// lo único correcto: no es que falte una pantalla, es que **el mismo endpoint
  /// significa dos cosas distintas** según si el colegio está desplegado.
  ///
  /// **Y como en [estaciones], encenderlo no basta: hacen falta dos puertas.**
  /// La segunda la contesta el propio servidor —si hay una votación abierta en
  /// la que esta persona vota—, y sale gratis: viene **dentro de la respuesta
  /// del login**, en la clave `votaciones` que cuelga
  /// `App\Services\VotacionesPendientes`. Apagado esto, la tarjeta de la portada
  /// no se pinta y el aviso no se abre, así que un colegio sin desplegar no ve
  /// nada nuevo y no se gasta ni una petición.
  ///
  /// **Lo que hay escrito detrás de este `false`** son las seis pantallas
  /// enteras —la tarjeta del muro, el aviso que se abre solo, el tarjetón, la
  /// confirmación, «ya votaste» y los resultados— con su capa de datos y sus
  /// modelos. Ver `docs/votaciones.md`.
  static const bool votaciones = false;

  /// La firma del titular dentro de «Mi perfil», con `firmas-del-titular/*`.
  ///
  /// **Espera un despliegue.** Las rutas entraron en `8myvc` con `4f44e06`
  /// —«la firma del titular se pide y la aprueba otro»— y un colegio que no lo
  /// tenga contesta 404 a `mia`. La foto y la contraseña de la misma pantalla
  /// **no llevan interruptor**: usan rutas de siempre.
  ///
  /// Se enciende cuando esté en todos los colegios, medido con la tanda de
  /// despliegue y no con `main`. Para probarlo antes:
  /// `--dart-define=MI_FIRMA=true` (ver [estaciones]).
  static const bool miFirma = bool.fromEnvironment('MI_FIRMA');

  /// Las actividades nuevas —tareas, cuestionarios y encuestas— del alumno y
  /// del acudiente, con `act/*`. Ver `docs/actividades.md`.
  ///
  /// **Espera más que un despliegue**: las rutas viven en la rama
  /// `feat/actividades` de `8myvc` (tandas 1 a 3, 26 sep 2026), sin fundir a
  /// `main`, y llevan **migraciones** —las tablas `ws_*` nuevas—. Un colegio
  /// sin ellas contesta 404 a `act/bandeja`, y uno con el código pero sin la
  /// migración corrida tumba la API entera. Apagado, la entrada del menú no
  /// sale y el aviso de actividad cae al muro.
  ///
  /// Para probarlo: `--dart-define=ACTIVIDADES=true` (ver [estaciones]).
  static const bool actividades = bool.fromEnvironment('ACTIVIDADES');

  /// La portería —escanear el carné del que llega tarde— y «Mi carné» del
  /// alumno y del acudiente (Joseth, 9 oct 2026). Ver `docs/porteria.md`.
  ///
  /// Espera al despliegue de `8myvc`: `routes/api/tardanzas.php` con
  /// `PorteriaController` y la migración `2026_10_09_100000_porteria_rol_y_codigos_de_carnet`
  /// corrida —sin ella `porteria/*` revienta con la tabla que falta—.
  ///
  /// **Encendido desde el 29 oct 2026** para la 1.4.0 (9), con 8myvc `9c9ccf6a`
  /// —la novedad de uniforme incluida, migración `2026_10_28_100000`— en los
  /// dieciocho colegios. Para apagarlo en una prueba, `--dart-define=PORTERIA=false`.
  static const bool porteria =
      bool.fromEnvironment('PORTERIA', defaultValue: true);

  /// Primera infancia (17 dic 2026): la salida en la portería, «Quién lo
  /// recoge» de la familia y el portafolio del docente. Ver
  /// myvc_front/docs/planes/PLAN-BELEN-CAMPESTRE.md.
  ///
  /// Espera al despliegue de `8myvc`: `routes/api/infancia.php` y la migración
  /// `2026_12_16_200000_primera_infancia` corrida en los colegios —sin ella
  /// `recogida/*`, `porteria/salida*` y `aprendizaje/*` revientan—. Encendido
  /// porque la app sale a la tienda después de ese despliegue; para una
  /// versión antes de él, `--dart-define=INFANCIA=false`.
  static const bool infancia =
      bool.fromEnvironment('INFANCIA', defaultValue: true);

  /// Las PQRS del acudiente —radicar, seguir el plazo, leer la respuesta y
  /// contestar la encuesta— y su aviso (Joseth, 9 oct 2026). Ver `docs/pqrs.md`.
  ///
  /// Espera al despliegue de `8myvc`: `routes/api/pqrs.php` con
  /// `MisPqrsController` y la migración `2026_10_09_520000_pqrs` corrida —sin
  /// ella `mis-pqrs` revienta con la tabla que falta—. Apagado, no sale en el
  /// menú, el teléfono no se apunta a su tema y su aviso cae al muro.
  ///
  /// Para probarlo: `--dart-define=PQRS=true` (ver [estaciones]).
  static const bool pqrs = bool.fromEnvironment('PQRS');

  /// El aviso «pasó por la enfermería» (9 oct 2026). Hoy ningún colegio usa
  /// enfermería: apagado, su interruptor no sale en «Notificaciones» y el
  /// teléfono no se apunta a su tema. Se enciende cuando un colegio la use.
  ///
  /// Para probarlo: `--dart-define=ENFERMERIA=true` (ver [estaciones]).
  static const bool enfermeria = bool.fromEnvironment('ENFERMERIA');

  /// Los juegos 3D de la web (16 oct 2026), para todos. Son estáticos del
  /// colegio (`up2/juegos3d/`), ya desplegados en los dieciocho. Ver
  /// `docs/juegos.md`.
  static const bool juegos =
      bool.fromEnvironment('JUEGOS', defaultValue: true);

  /// English Quest: la racha para jugar y la del curso para el personal (16
  /// oct 2026). Las rutas `ingles/*` de 8myvc están en `4f0ffa51`. Ver
  /// `docs/ingles.md`, fase 2.
  static const bool ingles =
      bool.fromEnvironment('INGLES', defaultValue: true);
}
