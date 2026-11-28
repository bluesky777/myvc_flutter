import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:myvc_flutter/Http/CredencialDeImagen.dart';

/// Una imagen del servidor del colegio, con la credencial que exige
/// `images/perfil` desde el 28 nov 2026. Ver [CredencialDeImagen].
///
/// El reparto web/móvil es el que ya tenían [AvatarPersona], [LogoDelColegio] y
/// [Publicacion], con sus motivos explicados en `AvatarPersona._foto`:
///
/// - **En móvil**, [CachedNetworkImage] —caché en disco— con la cabecera
///   `X-Credencial-Imagen`. Si vuelve 403, se renueva la credencial y se pide
///   **una** vez más.
/// - **En web**, los bytes con `http.get` y la cabecera, pintados con
///   `Image.memory` ([CredencialDeImagen.bytesDe]): un `<img>` no lleva
///   cabeceras y la cookie `myvc_img` no cruza de app.micolevirtual.com al
///   colegio. Si la descarga ni siquiera se puede hacer —un colegio cuyo
///   `ver-imagen.php` aún no contesta CORS— o no hay credencial, queda el
///   `Image.network` con `webHtmlElementStrategy.fallback` de antes.
///
/// Se repinta cuando llega o cambia la credencial, para que una imagen pedida
/// antes de tenerla —el logo mientras se restaura la sesión— no se quede en el
/// [error] para siempre.
class ImagenDelColegio extends StatefulWidget {
  final String url;
  final double? width;
  final double? height;
  final BoxFit? fit;

  /// Mientras carga. Por defecto, nada.
  final WidgetBuilder? cargando;

  /// Si no se pudo. Por defecto, nada.
  final WidgetBuilder? error;

  const ImagenDelColegio(
    this.url, {
    super.key,
    this.width,
    this.height,
    this.fit,
    this.cargando,
    this.error,
  });

  @override
  State<ImagenDelColegio> createState() => _ImagenDelColegioState();
}

class _ImagenDelColegioState extends State<ImagenDelColegio> {
  bool _reintentada = false;

  /// Cambia la `key` de la imagen para obligarla a pedirse otra vez: con la
  /// misma URL, `Image` no vuelve a resolver un proveedor que considera igual.
  int _vuelta = 0;

  @override
  void didUpdateWidget(ImagenDelColegio viejo) {
    super.didUpdateWidget(viejo);
    if (viejo.url != widget.url) _reintentada = false;
  }

  Widget _nada(BuildContext _) => const SizedBox.shrink();

  @override
  Widget build(BuildContext context) {
    final error = widget.error ?? _nada;
    final cargando = widget.cargando ?? _nada;

    if (kIsWeb) {
      return ListenableBuilder(
        listenable: CredencialDeImagen.instancia,
        builder: (context, _) => _enLaWeb(context, error, cargando),
      );
    }

    return ListenableBuilder(
      listenable: CredencialDeImagen.instancia,
      builder: (context, _) {
        final credencial = CredencialDeImagen.instancia.valor;
        return CachedNetworkImage(
          key: ValueKey('${widget.url}|$credencial|$_vuelta'),
          imageUrl: widget.url,
          httpHeaders: CredencialDeImagen.cabecerasPara(widget.url),
          width: widget.width,
          height: widget.height,
          fit: widget.fit,
          placeholder: (context, _) => cargando(context),
          errorWidget: (context, _, err) {
            _alFallar(err);
            return error(context);
          },
        );
      },
    );
  }

  Widget _enLaWeb(
      BuildContext context, WidgetBuilder error, WidgetBuilder cargando) {
    final yo = CredencialDeImagen.instancia;
    final credencial = yo.valor;
    if (credencial == null ||
        !CredencialDeImagen.esDelColegio(widget.url) ||
        !yo.puedeBajar(widget.url)) {
      return _etiquetaImg(error, cargando);
    }

    final listos = yo.bytesListos(widget.url);
    if (listos != null) return _deMemoria(listos, error);

    return FutureBuilder<Uint8List?>(
      key: ValueKey('${widget.url}|$credencial'),
      future: yo.bytesDe(widget.url),
      builder: (context, foto) {
        if (foto.hasError) return _etiquetaImg(error, cargando);
        if (foto.connectionState != ConnectionState.done) {
          return cargando(context);
        }
        final bytes = foto.data;
        return bytes == null ? error(context) : _deMemoria(bytes, error);
      },
    );
  }

  Widget _deMemoria(Uint8List bytes, WidgetBuilder error) => Image.memory(
        bytes,
        width: widget.width,
        height: widget.height,
        fit: widget.fit,
        gaplessPlayback: true,
        errorBuilder: (context, _, __) => error(context),
      );

  Widget _etiquetaImg(WidgetBuilder error, WidgetBuilder cargando) {
    return Image.network(
      widget.url,
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
      webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
      errorBuilder: (context, _, __) => error(context),
      loadingBuilder: (context, hijo, progreso) =>
          progreso == null ? hijo : cargando(context),
    );
  }

  void _alFallar(Object err) {
    if (_reintentada || _estado(err) != 403) return;
    if (!CredencialDeImagen.esDelColegio(widget.url)) return;
    _reintentada = true;
    CredencialDeImagen.instancia.renovarTrasRechazo().then((_) {
      if (mounted) setState(() => _vuelta++);
    });
  }

  /// El código HTTP del error de `flutter_cache_manager`
  /// (`HttpExceptionWithStatus.statusCode`). Por nombre y no por tipo: ese
  /// paquete llega de rebote y su clase extiende una de `dart:io`, que no
  /// compila en web.
  static int? _estado(Object err) {
    try {
      final codigo = (err as dynamic).statusCode;
      return codigo is int ? codigo : null;
    } catch (_) {
      return null;
    }
  }
}
