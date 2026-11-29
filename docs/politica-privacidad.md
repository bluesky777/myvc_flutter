# Política de privacidad — Mi Cole Virtual

**Borrador.** Google Play exige una URL pública y viva con este texto antes de
enviar la app a revisión; sin ella, la revisión se rechaza. Lo natural es
publicarlo en `https://micolevirtual.com/privacidad.html`.

Los campos entre `⟨corchetes⟩` hay que llenarlos antes de publicar. Y como esto
toca datos de menores de edad, **que lo revise quien lleve el tema legal del
colegio** antes de subirlo: aquí se describe con fidelidad lo que la app hace,
pero quién responde legalmente por esos datos es una decisión que no está en el
código.

> **La web (app2) — publicado el 29 nov 2026.** Joseth eligió Google Analytics
> también para la web (ID `G-89FECCEF6L`, flujo web «MyVC web» en la propiedad de
> `micolevirtual-mobile`). El párrafo «En la página web» entró en `privacidad.html`.
>
> **La analítica ya está dentro de la app** y este texto la describe: ver «Datos
> de uso de la aplicación», que además dice cómo apagarla, porque el
> interruptor existe —menú ▸ Privacidad—.
>
> **Queda una cosa por hacer para que lo escrito aquí sea verdad y no una
> intención:** en la consola de Analytics, poner la retención a nivel de usuario
> en 2 meses (*Administrar ▸ Configuración de datos ▸ Retención de datos*). El
> texto promete dos meses; por defecto Google trae ese valor, pero conviene
> confirmarlo y no fiarse.
>
> **Publicado el 16 oct 2026 con la versión 1.3.0 (8):** los bloques `⏸ CARTERA`
> y `⏸ PORTERÍA` entraron en `privacidad.html`, junto con el párrafo nuevo de juegos
> y English Quest. Lo que sigue explica por qué esperaban.
>
> **Lo de la cuenta con el colegio, igual: escrito y NO publicado.** Los bloques
> `⏸ CARTERA` describen «Mi cuenta», el estado de cuenta de la familia con la
> tesorería (ver [cartera.md](cartera.md)). Se publican con la versión que la
> estrene, por lo mismo que las notificaciones, y en la misma tanda que el
> formulario de Play y las etiquetas de App Store, que también cambian: hasta
> hoy decían que la app **no** maneja información financiera.
>
> **Lo de las notificaciones ya está escrito, pero NO publicado.** Los bloques
> marcados con `⏸ NOTIFICACIONES` describen algo que la app todavía no hace:
> `firebase_messaging` no está ni en `pubspec.yaml`. Se publican **el día que
> salga a Play la versión que las estrene**, ni antes —prometería un tratamiento
> de datos que no ocurre— ni después —la versión estaría recogiendo un
> identificador que la política no menciona—. Van en la misma tanda que el
> formulario de seguridad de datos ([seguridad-datos-play.md](seguridad-datos-play.md))
> y que el `privacidad.html`, donde el mismo texto espera comentado.

---

## Política de privacidad de Mi Cole Virtual

*Última actualización: ⟨fecha⟩*

### Quiénes somos

Mi Cole Virtual es una aplicación para la comunidad educativa —docentes,
acudientes y alumnos— que permite consultar y registrar información académica
del colegio.

El responsable del tratamiento de los datos es ⟨nombre legal del responsable⟩,
identificado con ⟨NIT o documento⟩, con domicilio en ⟨dirección⟩, y correo de
contacto ⟨correo⟩.

Cada colegio que usa Mi Cole Virtual es responsable de la información de sus
estudiantes. La aplicación es el medio por el que esa información se consulta.

### Qué datos tratamos

**Datos de acceso.** Su nombre de usuario y contraseña, que usted teclea para
entrar. La contraseña se envía al servidor de su colegio para verificarla y
**no se guarda en el teléfono**.

**Datos de su perfil.** Nombre, tipo de usuario (alumno, acudiente, docente o
administrador), los roles que tenga asignados, y el año y periodo académico con
el que trabaja.

**Datos académicos.** Según su rol, la aplicación muestra y —en el caso de los
docentes— permite registrar: calificaciones, asistencia a clase, tardanzas y
ausencias a la institución, anotaciones de disciplina y porte del uniforme.

**Datos personales del alumno.** El acudiente, y el propio alumno, pueden ver en
la aplicación los datos personales que el colegio tiene del alumno: tipo y número
de documento, tipo de sangre, EPS, teléfonos, correo, dirección, barrio, estrato,
religión y Facebook. Algunos de ellos —el tipo de sangre, la EPS y la religión—
son **datos sensibles**. Solo los ven el acudiente de ese alumno y el propio
alumno; se consultan al servidor del colegio cada vez que se abre la pantalla y no
se guardan en el teléfono. Si alguno está errado, se puede pedir que se corrija:
el pedido llega a la secretaría del colegio, que lo aprueba o lo rechaza dato por
dato, y hasta que lo aprueba el dato no cambia. Estos datos los recoge y responde
por ellos el colegio, como el resto de la información del alumno; no se envían a
las estadísticas de uso ni a ningún tercero.

<!-- ⏸ CARTERA — no publicar hasta la versión que la estrene. Ver la cabecera. -->

**Datos de su cuenta con el colegio.** Si su colegio lleva la tesorería en la
plataforma y usted es quien responde por el pago, la aplicación le muestra su
estado de cuenta: lo que debe, lo vencido, los cobros pendientes con el primer
nombre del alumno al que corresponden, el acuerdo de pago si lo hay, los recibos
de lo que ha pagado, su referencia para consignar y los mensajes que le ha
escrito la tesorería. Si usted es acudiente pero no responde por el pago, solo
ve si cada alumno está al día o no, sin valores. **La aplicación solo muestra
esta información: no recibe pagos ni datos de tarjetas o cuentas bancarias**, y
no la guarda en el teléfono; se consulta al servidor del colegio cada vez que
se abre.

<!-- ⏸ fin del bloque de cartera -->

**Juegos y práctica de inglés.** Los juegos educativos y English Quest se abren
dentro de la aplicación desde el servidor de su colegio. Lo que se guarda es el
progreso —niveles, puntos y días de práctica—, en el teléfono o en el servidor
del colegio junto a su usuario, para que usted continúe donde iba y el docente
vea el avance de su curso. Uno de los juegos, Destello, todavía en pruebas, es
una página externa (destello.pages.dev): la aplicación la abre sin enviarle su
nombre, su usuario ni ningún otro dato suyo.

**Registro de accesos.** Cada vez que usted entra, el servidor de su colegio
anota la fecha y la hora, la dirección IP desde la que se conectó y con qué
entró: si fue con la aplicación o con un navegador, la versión de la aplicación,
el sistema operativo y su versión, y el modelo del teléfono. Queda anotado junto
a su usuario, porque sirve para proteger su cuenta y para saber por qué medio se
hizo un cambio; por ejemplo, si una calificación se modificó desde la aplicación
o desde la página web.

**Datos de uso de la aplicación.** Para saber qué partes de la aplicación se
usan de verdad y cuáles no, y poder mejorarla, recogemos estadísticas de uso con
Google Analytics para Firebase, un servicio de Google. Se registra qué pantallas
se abren y cuándo, acciones contadas —por ejemplo, que se guardaron veintiocho
calificaciones de una vez, o que se abrió la planilla de un indicador— y los
datos técnicos que Google recoge por su cuenta: el modelo del dispositivo, la
versión de Android o de iOS, el idioma, el país y un identificador aleatorio que Google
asigna a esa instalación de la aplicación.

**Estas estadísticas no dicen quién es usted.** No se envía su nombre, su
documento, su nombre de usuario, ninguna calificación, ninguna anotación de
disciplina ni el nombre de su grupo. Los únicos dos rasgos que se guardan junto
a ellas son **el tipo de usuario** —alumno, acudiente, docente o
administrador— y **de qué colegio se trata**, y son los que permiten distinguir,
por ejemplo, si son los docentes o los acudientes quienes no encuentran una
pantalla. Ni Google ni nosotros podemos saber, a partir de esas estadísticas, a
qué persona corresponden.

Ese identificador aleatorio **no es el identificador de publicidad de Android**:
la aplicación lo tiene desactivado y ni siquiera pide el permiso para leerlo. El
identificador de la instalación desaparece si usted borra los datos de la
aplicación o la desinstala.

**Puede desactivarlas cuando quiera.** En el menú de la aplicación, en
**Privacidad**, hay un interruptor para dejar de enviar estadísticas de uso.
Apagarlo tiene efecto inmediato y la aplicación lo recuerda; el resto de la
aplicación sigue funcionando igual. El ajuste es **de ese dispositivo**: si
usted usa la aplicación en el teléfono y en una tableta, tendrá que apagarlo en
cada uno.

**En la página web.** Las versiones web de Mi Cole Virtual —la que se abre en
el navegador con la dirección de su colegio, y la aplicación en
**app.micolevirtual.com**— recogen las mismas estadísticas de uso
con Google Analytics, también de Google. Se registra qué pantallas se abren,
pero **nunca la dirección exacta de la página ni su título**, porque pueden
llevar el nombre de un alumno: se envía sólo el tipo de pantalla —por ejemplo,
«ficha de un alumno», sin decir de cuál—. Igual que en la aplicación, no se
envía su nombre, su documento, su usuario, ninguna calificación ni ninguna
anotación, y los únicos rasgos que acompañan a las estadísticas son el tipo de
usuario y el colegio. No se usan para publicidad ni se cruzan con otros
servicios de Google.

Para funcionar, Google Analytics guarda en su navegador una cookie con un
identificador aleatorio y recibe la dirección IP desde la que usted se conecta,
como cualquier página que se visita. Ese identificador no dice quién es usted y
desaparece si borra las cookies del navegador. Las estadísticas se conservan
**dos meses**, igual que las de la aplicación.

**También puede desactivarlas en la web.** En la página de su colegio, en su
perfil, en **Configuración ▸ Privacidad**; en app.micolevirtual.com, en el menú,
en **Privacidad**, como en la aplicación. Ahí hay un interruptor para dejar de
enviarlas. El ajuste es **de ese
navegador**: si entra desde otro equipo, o desde la aplicación, se elige aparte.

<!-- ⏸ NOTIFICACIONES — no publicar hasta la versión que las estrene. Ver la cabecera. -->

**Avisos en el teléfono.** Si usted lo permite, la aplicación le avisa cuando hay
calificaciones, ausencias, anotaciones de disciplina o publicaciones nuevas. Los
entrega Firebase Cloud Messaging, un servicio de Google, y para poder
entregárselos Google asigna a esa instalación de la aplicación un identificador
de registro.

**Qué dice el aviso.** De qué alumno se trata, por su primer nombre, y qué hay
de nuevo: cuántas calificaciones y en qué asignatura —«Laura tiene 3 notas
nuevas en Sociales»—, cuántas novedades de asistencia o de disciplina, en qué
paso va la matrícula o que hay un compromiso académico por leer. **Nunca lleva
la calificación, el apellido del alumno, el texto de la anotación ni el del
compromiso.** Para verlos hay que abrir la aplicación y entrar con su usuario y
su contraseña.

<!-- ⏸ CARTERA --> El aviso de la tesorería dice solamente «Tiene un mensaje
sobre su cuenta», **sin valores ni nombres**, y le llega solo a quien responde
por el pago: no al alumno ni a los demás acudientes.

**Su teléfono no le dice a nadie quién es usted.** La aplicación no envía a
ningún servidor el identificador de su dispositivo. En su lugar, el teléfono se
apunta a unos canales cuyo nombre es un código: no contiene su nombre, ni su
documento, ni el de su colegio, y de él no se puede volver atrás para averiguar
a quién pertenece.

**Puede apagarlos cuando quiera.** El teléfono le pedirá permiso la primera vez y
usted puede decir que no: el resto de la aplicación funciona igual. Dentro de la
aplicación puede además elegir qué avisos quiere recibir y cuáles no, y **al
cerrar sesión el teléfono deja de recibirlos todos**.

<!-- ⏸ fin del bloque de notificaciones -->

<!-- ⏸ PORTERÍA — este párrafo sustituye al publicado, que decía «no accede a su
cámara» y «el único permiso … es el de mostrarle avisos». Publicar con la PRIMERA
versión que lleve a9aa91d (9 oct 2026), aunque Portería siga apagada: el permiso de
cámara lo declara mobile_scanner y viaja en el APK igual. Lo de «Mi perfil» ya
pedía la cámara en iOS antes de eso, así que el texto viejo ya era inexacto. -->
**Lo que NO recogemos.** La aplicación no accede a su micrófono, contactos,
ubicación ni agenda, y no le pedirá permiso para ninguna de esas cosas. **La
cámara la usa solo cuando usted lo pide**, y en dos sitios: para tomarse la foto
de perfil en «Mi perfil» y —solo el personal del colegio— para leer el código del
carné de un alumno en Portería. De ese código, al servidor del colegio solo viaja
el texto leído: **la imagen no se guarda ni se envía a nadie**. Los demás
permisos que declara son técnicos —comprobar si hay conexión, por ejemplo— y
ninguno da acceso a información personal guardada en su dispositivo. Los únicos
permisos que la aplicación le puede pedir son el de mostrarle avisos y, cuando
use una de esas dos funciones, el de la cámara; puede negar los dos y el resto
de la aplicación funciona igual. **No hay publicidad, no se lee el identificador de publicidad y no
se crean perfiles publicitarios.** Tampoco vendemos ni cedemos a nadie la
información académica <!-- ⏸ CARTERA -->ni la de su cuenta con el colegio.

### Para qué los usamos

**Los datos académicos y de su perfil, únicamente para prestar el servicio
académico**: mostrarle la información que le corresponde según su rol y permitir
a los docentes registrar la que la institución les pide llevar. No se usan para
ningún otro fin.

**El registro de accesos, únicamente para la seguridad de las cuentas y para
poder revisar los cambios**: detectar un ingreso que no reconoce y saber por qué
medio se registró o se modificó una información. No se usa para localizar a
nadie ni con fines publicitarios.

**Las estadísticas de uso, únicamente para mejorar la aplicación**: saber qué
pantallas se usan, cuáles sobran y dónde la gente se atasca, para decidir qué
corregir y qué construir después. No se usan para evaluar ni supervisar a
ninguna persona —no llevan datos que permitan identificarla—, no se cruzan con
la información académica y no se emplean con fines publicitarios.

<!-- ⏸ NOTIFICACIONES -->
**Los avisos, únicamente para decirle que hay algo nuevo**: no se usan para
promocionar nada, ni para recordarle que abra la aplicación, ni para medir si
los abre o no.

### Con quién los compartimos

**La información académica, con nadie fuera de su colegio.** Sus calificaciones,
su asistencia, sus anotaciones de disciplina, <!-- ⏸ CARTERA -->su estado de
cuenta, sus datos de perfil y el registro de sus accesos viajan
exclusivamente entre la aplicación y el servidor de la institución educativa a
la que usted pertenece. No los vendemos, no los alquilamos y no los cedemos a
terceros.

**Las estadísticas de uso, con Google.** Es el único tercero que interviene, y
solo para eso: recibe lo descrito en «Datos de uso de la aplicación» y las
procesa por encargo nuestro, sujeto a sus propias condiciones de tratamiento de
datos. Google no recibe ninguna calificación, ningún nombre y ningún dato que
permita identificar a un estudiante.

<!-- ⏸ PORTERÍA — con la misma versión que el párrafo de la cámara. -->
**La lectura del carné, en el propio teléfono.** En Android la hace ML Kit, una
biblioteca de Google que funciona dentro del teléfono. Para su propio
diagnóstico, ML Kit le envía a Google datos técnicos —el modelo y el sistema del
teléfono, la versión de la aplicación, un identificador de la instalación,
tiempos de respuesta y códigos de error—, **nunca la imagen ni el código leído**,
y Google no los cede a terceros. En iPhone y iPad la lectura la hace el propio
sistema del dispositivo.

<!-- ⏸ NOTIFICACIONES -->
**Los avisos, también con Google.** Firebase Cloud Messaging es quien los
entrega a su teléfono, por encargo nuestro y sujeto a sus condiciones de
tratamiento de datos. Recibe el texto del aviso —el primer nombre del alumno y
lo descrito en «Qué dice el aviso», nunca una calificación— y el identificador
de registro del dispositivo; nada más. Ni Google ni el servidor
de su colegio guardan a quién pertenece ese identificador.

No hay servicios de publicidad ni de redes sociales integrados en la
aplicación.

### Cómo los protegemos

Toda la comunicación entre la aplicación y el servidor viaja cifrada mediante
HTTPS.

Al entrar, la aplicación puede guardar en el teléfono una credencial temporal
(un *token* de sesión) para no pedirle la contraseña en cada uso. **Esto solo
ocurre si usted deja marcada la casilla de recordar sesión.** Si la desmarca
—recomendado en equipos compartidos, como el de la portería del colegio— no se
guarda nada en el dispositivo. Al cerrar sesión, esa credencial se borra.

La contraseña nunca se almacena en el teléfono.

### Cuánto tiempo los conservamos

Los datos académicos y el registro de accesos los conserva el colegio según sus propias políticas y las
obligaciones legales de archivo que le apliquen. La credencial de sesión
guardada en el teléfono se borra al cerrar sesión o al desinstalar la
aplicación.

Las estadísticas de uso asociadas a una instalación se conservan **dos meses**,
que es el plazo más corto que permite el servicio; pasado ese tiempo solo quedan
totales agregados, en los que ya no se distingue ninguna instalación.

### Datos de menores de edad

Buena parte de la información que la aplicación muestra corresponde a
estudiantes que pueden ser menores de edad. Esa información la aporta el
colegio como parte del proceso de matrícula, y su tratamiento se ampara en la
autorización que el padre, madre o acudiente otorga a la institución en ese
momento.

Los estudiantes menores de edad no crean cuentas por su cuenta: las credenciales
las entrega el colegio.

Las estadísticas de uso descritas arriba se recogen igual en el teléfono de un
estudiante que en el de un docente, y en ninguno de los dos casos llevan datos
que permitan identificar a la persona. **No se elabora ningún perfil de un
menor, no se le muestra publicidad y no se lee ningún identificador
publicitario de su dispositivo.**

⟨Si el colegio tiene un aviso de privacidad o un formato de autorización
firmado por los acudientes, enlazarlo aquí.⟩

### Sus derechos

Usted puede pedir que le informemos qué datos suyos tratamos, que los
corrijamos si están errados, que los actualicemos, o que los suprimamos cuando
no exista un deber legal o contractual que obligue a conservarlos. También
puede revocar la autorización que haya otorgado.

Como los datos académicos los administra su institución educativa, **estas
solicitudes se tramitan a través del colegio**, escribiendo a ⟨correo de
contacto del colegio o del responsable⟩. Le responderemos dentro de los plazos
que fija la ley.

⟨Para Colombia: este tratamiento se rige por la Ley 1581 de 2012 y el Decreto
1074 de 2015, y usted puede acudir a la Superintendencia de Industria y
Comercio si considera que sus derechos no fueron atendidos. Confirmar con el
colegio si esta es la normativa aplicable.⟩

### Cambios en esta política

Si modificamos esta política, publicaremos la nueva versión en esta misma
dirección y actualizaremos la fecha del encabezado. Los cambios importantes se
avisarán dentro de la aplicación.

### Contacto

⟨correo⟩ — ⟨teléfono, si aplica⟩ — ⟨dirección⟩
