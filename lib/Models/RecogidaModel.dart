/// Quién recoge al niño a la salida (17 dic 2026): lo que contesta
/// `routes/api/infancia.php` del backend, `RecogidaController`. Es lo mismo que
/// usa la web (`app2/src/app/datos/infancia.ts`); los nombres de campo son los
/// del servidor.
library;

int _entero(dynamic v) => v is int ? v : int.tryParse('${v ?? ''}') ?? 0;
String? _texto(dynamic v) {
  final t = v?.toString().trim() ?? '';
  return t.isEmpty ? null : t;
}

/// `si`: lo autorizaron. `sin_confirmar`: es acudiente y nadie dijo nada.
/// `no`: le quitaron el permiso. `vencido`: tenía hasta un día que ya pasó.
enum PermisoDeRecogida { si, sinConfirmar, no, vencido }

PermisoDeRecogida _permiso(dynamic v) => switch ('$v') {
      'si' => PermisoDeRecogida.si,
      'no' => PermisoDeRecogida.no,
      'vencido' => PermisoDeRecogida.vencido,
      _ => PermisoDeRecogida.sinConfirmar,
    };

const _meses = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

/// `2026-12-18` → «18 dic».
String diaEnPalabras(String? f) {
  final d = DateTime.tryParse(f ?? '');
  return d == null ? '' : '${d.day} ${_meses[d.month - 1]}';
}

/// `AAAA-MM-DD` para el servidor.
String fechaParaElServidor(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class PersonaQueRecoge {
  PersonaQueRecoge({
    required this.parentescoId,
    required this.alumnoId,
    required this.acudienteId,
    required this.nombre,
    this.parentesco,
    this.documento,
    this.celular,
    this.foto,
    this.soloRecoge = false,
    this.recogeHasta,
    this.permiso = PermisoDeRecogida.sinConfirmar,
    this.soyYo = false,
    this.puedoCambiar = false,
    this.codigo,
  });

  final int parentescoId;
  final int alumnoId;
  final int acudienteId;
  final String nombre;
  final String? parentesco;
  final String? documento;
  final String? celular;
  final String? foto;

  /// Está en la lista para recoger y nada más: no tiene cuenta.
  final bool soloRecoge;

  /// `AAAA-MM-DD`, incluido ese día.
  final String? recogeHasta;
  final PermisoDeRecogida permiso;
  final bool soyYo;
  final bool puedoCambiar;

  /// Sólo para la familia, de quien sólo recoge y mientras tenga permiso: el
  /// código que se le envía.
  final String? codigo;

  String get primerNombre => nombre.split(' ').first;

  /// «Puede recoger hasta el 18 dic», «El permiso se venció el 16 dic»… La
  /// misma redacción que la web.
  String get permisoEnPalabras => switch (permiso) {
        PermisoDeRecogida.si => recogeHasta != null ? 'Puede recoger hasta el ${diaEnPalabras(recogeHasta)}' : 'Puede recoger',
        PermisoDeRecogida.vencido => 'El permiso se venció el ${diaEnPalabras(recogeHasta)}',
        PermisoDeRecogida.no => 'No puede recoger',
        PermisoDeRecogida.sinConfirmar => 'Sin confirmar',
      };

  /// Portería puede entregarle: con permiso, o sin confirmar (preguntando).
  bool get sePuedeEntregar => permiso == PermisoDeRecogida.si || permiso == PermisoDeRecogida.sinConfirmar;

  /// Sólo los dígitos (y el +) del celular, para marcar o copiar.
  String get celularParaMarcar => (celular ?? '').replaceAll(RegExp(r'[^\d+]'), '');

  /// «3001234567» → «300 123 4567».
  String get celularEnGrupos {
    final d = celularParaMarcar;
    return d.length == 10 ? '${d.substring(0, 3)} ${d.substring(3, 6)} ${d.substring(6)}' : d;
  }

  factory PersonaQueRecoge.fromJson(Map<String, dynamic> j) => PersonaQueRecoge(
        parentescoId: _entero(j['parentesco_id']),
        alumnoId: _entero(j['alumno_id']),
        acudienteId: _entero(j['acudiente_id']),
        nombre: _texto(j['nombre']) ?? 'Sin nombre',
        parentesco: _texto(j['parentesco']),
        documento: _texto(j['documento']),
        celular: _texto(j['celular']),
        foto: _texto(j['foto']),
        soloRecoge: j['solo_recoge'] == true,
        recogeHasta: _texto(j['recoge_hasta']),
        permiso: _permiso(j['permiso']),
        soyYo: j['soy_yo'] == true,
        puedoCambiar: j['puedo_cambiar'] == true,
        codigo: _texto(j['codigo']),
      );
}

class SalidaDeAlumno {
  SalidaDeAlumno({
    required this.id,
    required this.alumnoId,
    required this.nombre,
    this.parentesco,
    this.permiso = 'confirmado',
    this.motivo,
    this.fechaHora,
    this.nombres = '',
    this.apellidos = '',
    this.foto,
    this.grupo,
    this.entrego,
  });

  final int id;
  final int alumnoId;

  /// Quién se lo llevó.
  final String nombre;
  final String? parentesco;

  /// `confirmado`, `sin_confirmar` o `excepcion`.
  final String permiso;
  final String? motivo;
  final DateTime? fechaHora;
  final String nombres;
  final String apellidos;
  final String? foto;
  final String? grupo;

  /// Quién lo entregó en la puerta.
  final String? entrego;

  String get alumno => '$nombres $apellidos'.trim();

  factory SalidaDeAlumno.fromJson(Map<String, dynamic> j) => SalidaDeAlumno(
        id: _entero(j['id']),
        alumnoId: _entero(j['alumno_id']),
        nombre: _texto(j['nombre']) ?? '',
        parentesco: _texto(j['parentesco']),
        permiso: _texto(j['permiso']) ?? 'confirmado',
        motivo: _texto(j['motivo']),
        fechaHora: DateTime.tryParse('${j['fecha_hora'] ?? ''}'),
        nombres: _texto(j['nombres']) ?? '',
        apellidos: _texto(j['apellidos']) ?? '',
        foto: _texto(j['foto']),
        grupo: _texto(j['grupo']),
        entrego: _texto(j['entrego']),
      );
}

/// Lo que ve la familia: quién puede recogerlo, su código y las últimas salidas.
class QuienRecoge {
  QuienRecoge({required this.personas, this.miCodigo, this.salidas = const []});
  final List<PersonaQueRecoge> personas;
  final String? miCodigo;
  final List<SalidaDeAlumno> salidas;

  QuienRecoge conPersona(PersonaQueRecoge n) => QuienRecoge(
        personas: [for (final p in personas) p.parentescoId == n.parentescoId ? n : p],
        miCodigo: miCodigo,
        salidas: salidas,
      );

  QuienRecoge conCodigo(String codigo) => QuienRecoge(personas: personas, miCodigo: codigo, salidas: salidas);

  factory QuienRecoge.fromJson(Map<String, dynamic> j) => QuienRecoge(
        personas: [
          for (final p in (j['personas'] as List? ?? const []))
            PersonaQueRecoge.fromJson(Map<String, dynamic>.from(p as Map)),
        ],
        miCodigo: _texto(j['mi_codigo']),
        salidas: [
          for (final s in (j['salidas'] as List? ?? const []))
            SalidaDeAlumno.fromJson(Map<String, dynamic>.from(s as Map)),
        ],
      );
}

/// Un niño en la puerta de salida: quién puede llevárselo y si ya salió hoy.
class NinoQueSale {
  NinoQueSale({
    required this.alumnoId,
    required this.nombre,
    this.grupo,
    this.foto,
    required this.personas,
    this.salida,
    this.puedeExcepcion = false,
    this.porCodigo = false,
  });

  final int alumnoId;
  final String nombre;
  final String? grupo;
  final String? foto;
  final List<PersonaQueRecoge> personas;
  final SalidaDeAlumno? salida;
  final bool puedeExcepcion;

  /// Vino del código: sólo se ofrece a esa persona.
  final bool porCodigo;

  NinoQueSale conSalida(SalidaDeAlumno? s) => NinoQueSale(
        alumnoId: alumnoId,
        nombre: nombre,
        grupo: grupo,
        foto: foto,
        personas: personas,
        salida: s,
        puedeExcepcion: puedeExcepcion,
        porCodigo: porCodigo,
      );

  /// Uno de los que trae `POST porteria/recoge-leer`.
  factory NinoQueSale.delCodigo(Map<String, dynamic> j) => NinoQueSale(
        alumnoId: _entero(j['alumno_id']),
        nombre: '${_texto(j['nombres']) ?? ''} ${_texto(j['apellidos']) ?? ''}'.trim(),
        grupo: _texto(j['grupo']),
        foto: _texto(j['foto']),
        personas: [PersonaQueRecoge.fromJson(Map<String, dynamic>.from(j['persona'] as Map))],
        salida: j['salida'] is Map ? SalidaDeAlumno.fromJson(Map<String, dynamic>.from(j['salida'] as Map)) : null,
        porCodigo: true,
      );
}

/// La respuesta de una escritura: el dato, o la frase del error.
class Respuesta<T> {
  Respuesta.bien(T this.dato) : error = null;
  Respuesta.mal(String this.error) : dato = null;
  final T? dato;
  final String? error;
  bool get ok => error == null;
}
