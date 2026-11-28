import 'package:myvc_flutter/Http/CredencialDeImagen.dart';

class AuthService {
  static UserAutenticado user = UserAutenticado();
  static void setToken(String mytoken) => AuthService.user.token = mytoken;

  /// Deja el servicio como recién arrancado.
  ///
  /// El token vive en un estático, así que sobrevivía a la navegación de vuelta
  /// al login: la sesión del docente anterior seguía abierta y era la que
  /// firmaba las tardanzas del siguiente.
  ///
  /// Y la credencial de las imágenes, que es del mismo usuario.
  static void limpiar() {
    AuthService.user = UserAutenticado();
    CredencialDeImagen.instancia.olvidar();
  }
}

class UserAutenticado {
  String? token;
  int? id;

  /// Alumno, Profesor, Acudiente o Usuario. Lo decide el backend por la tabla
  /// de la que cuelga la cuenta, no por sus roles.
  String? tipo;

  /// Si el colegio abrió la prematrícula de antiguos (`years.prematr_antiguos`
  /// del contexto de la sesión). Decide si se pide `prematricula/familia`.
  bool prematrAntiguos = false;

  String username;
  String? nombres;
  String sexo;
  Map<String, dynamic>? periodo;

  /// Los nombres de los roles, en minúsculas.
  ///
  /// El backend los manda tal como estén escritos en la tabla `roles`, y ahí
  /// conviven 'Admin' con 'admin' y 'Profesor' con 'profesor': el front web no
  /// lo nota porque su filtro de Angular compara sin distinguir mayúsculas.
  /// Aquí se normalizan al entrar para que la comparación sea una sola.
  Set<String> roles;

  /// Los nombres de los permisos de **todos** sus roles, en minúsculas.
  ///
  /// El backend los aplana en una sola lista y la manda en la respuesta del
  /// login —`ContextoDeUsuario`, que los junta en una consulta y los repite si
  /// dos roles dan el mismo—. Aquí se guardan en un `Set`, así que los
  /// repetidos se caen solos: lo único que se pregunta es si está o no.
  ///
  /// Se normalizan a minúsculas por lo mismo que [roles], aunque el motivo no
  /// muerda igual: éstos nacen de código —`can_edit_plantilla_notas`, de una
  /// migración— y no de lo que teclee un colegio. **Y la normalización deja
  /// esto más ancho que el servidor**, que compara con `in_array(..., true)`,
  /// o sea exacto: una fila escrita `Can_Edit_Plantilla_Notas` pasaría aquí y
  /// daría 403 allí. Se prefiere ese lado: lo que abre de verdad es el backend,
  /// y aquí lo peor que pasa es enseñar un botón que después explica que no.
  Set<String> perms;

  bool isSuperuser;

  /// El id de la ficha —profesor, alumno, acudiente—, que no es el del usuario.
  int? personaId;

  /// Su imagen de perfil —`imagen_nombre` del login—, la que se cambia en «Mi
  /// perfil». Sin foto propia el servidor manda `default_male.png` o
  /// `default_female.png`, que también se pintan.
  String? imagenNombre;

  /// Los módulos de pago que este colegio tiene encendidos —hoy sólo
  /// `cartera`—, de `usuario.modulos` del login.
  ///
  /// **No es un interruptor de la app, y por eso no vive en `Interruptores`.**
  /// Aquéllos dicen si un endpoint está desplegado en todos los colegios; éste
  /// dice si **este** colegio pagó el módulo —`MODULO_CARTERA` en su `.env`—,
  /// y una sola app sirve a todos. La web mira lo mismo
  /// (`tieneElModuloDeCartera`, en `app2/.../menu/visibilidad.ts`).
  ///
  /// Un servidor que no manda la clave deja esto vacío, y vacío es «no lo
  /// tiene»: el lado seguro, porque lo que cuelga de aquí es enseñar algo.
  Set<String> modulos;

  UserAutenticado({
    this.token,
    this.id,
    this.tipo,
    this.username = '',
    this.sexo = 'M',
    this.nombres,
    this.periodo,
    Set<String>? roles,
    Set<String>? perms,
    this.isSuperuser = false,
    this.personaId,
    this.imagenNombre,
    Set<String>? modulos,
  })  : roles = roles ?? {},
        perms = perms ?? {},
        modulos = modulos ?? {};

  bool tieneRol(String nombre) => roles.contains(nombre.toLowerCase());

  /// Si tiene ese permiso por alguno de sus roles.
  ///
  /// **No mira [isSuperuser]**, y es a propósito: en el servidor el
  /// superusuario es una rama aparte de cada guarda —`Autoriza` pregunta
  /// primero por él y después por el permiso—, así que quien copie una de esas
  /// reglas tiene que ver las dos ramas escritas y no una escondida aquí
  /// dentro.
  bool tienePermiso(String nombre) => perms.contains(nombre.toLowerCase());

  bool get esAlumno => tipo == 'Alumno' || tieneRol('alumno');

  bool get esAcudiente => tipo == 'Acudiente' || tieneRol('acudiente');

  bool get esDocente => tipo == 'Profesor' || tieneRol('profesor');

  bool get esAdmin => isSuperuser || tieneRol('admin');

  /// Quien ve el colegio entero y no solo lo suyo.
  ///
  /// En disciplina decide algo concreto: si el selector de grupos trae todos
  /// los del año o solo aquellos en los que el docente da clase. La
  /// coordinación entra porque es la que lleva el observador de todos los
  /// grados; los cargos se buscan por prefijo porque en la tabla aparecen con
  /// apellido —'Coord disciplinario', 'Coord académico'— y cada colegio tiene
  /// los suyos.
  ///
  /// No sustituye a lo que comprueba el backend: allí la puerta es
  /// `auth.personal`, que solo deja fuera a alumnos y acudientes. Esto es
  /// alcance, no permiso.
  /// Quien ve «Mi cuenta», el estado de cuenta con la tesorería.
  ///
  /// El mismo criterio que el servidor, que es el que cierra la puerta: la ruta
  /// lleva `modulo:cartera` —404 en un colegio sin el módulo— y el controlador
  /// pide `tipo === 'Acudiente'` —403 a cualquier otro—. Por eso aquí se mira
  /// el **tipo** y no el rol, a diferencia de [esAcudiente]: un docente con el
  /// rol de acudiente vería el menú y se encontraría un 403.
  bool get veSuCuenta => tipo == 'Acudiente' && modulos.contains('cartera');

  bool get esEspecial =>
      esAdmin || roles.any((rol) => rol.startsWith('coord'));

  /// Quien administra las cuentas del colegio.
  ///
  /// Es el mismo criterio que `Autoriza::esAdministrativo` en el servidor
  /// —superusuario, `Admin` o `Secretario`—, y por eso incluye un rol que hoy
  /// no tiene nadie: el `Secretario` se creó el 21 de agosto de 2026 sin
  /// dárselo a ninguna cuenta. La razón de existir de ese rol es justamente
  /// esto: una secretaria docente que arregla usuarios y contraseñas sin ser
  /// superusuaria.
  ///
  /// **Y como siempre, esto es alcance y no permiso.** Decide qué enseña el
  /// menú; lo que niega de verdad es la guarda del backend, que en algunas de
  /// estas operaciones pide más —ver docs/usuarios.md—.
  bool get administraCuentas =>
      isSuperuser || tieneRol('admin') || tieneRol('secretario');

  /// Quien puede comentar una publicación del muro.
  ///
  /// Los alumnos y los acudientes leen; escriben los del colegio. Los cargos de
  /// coordinación se buscan por prefijo porque en la tabla aparecen con
  /// apellido —'Coord disciplinario', 'Coord académico'— y cada colegio puede
  /// tener los suyos.
  bool get puedeComentar {
    if (esAlumno || esAcudiente) return false;
    if (isSuperuser || esDocente || esAdmin) return true;

    const cargos = {'secretario', 'tesorero', 'rector'};
    return roles.any((rol) => cargos.contains(rol) || rol.startsWith('coord'));
  }

  /// Cómo se nombra a este usuario, con la misma regla que el resto de la
  /// plataforma: los de tipo Usuario no tienen ficha con nombres, y ahí el
  /// nombre de usuario ES el nombre.
  String get nombreVisible =>
      (nombres != null && nombres!.trim().isNotEmpty) ? nombres! : username;
}
