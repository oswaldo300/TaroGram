import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:tarogram/models/mensaje.dart';
import 'package:tarogram/theme/app_theme.dart';

// Burbuja de mensaje: a la derecha si es mía, a la izquierda si es del
// otro. Igual que en Telegram, la hora va dentro de la burbuja, abajo a
// la derecha. Soporta texto, foto (base64, URL o local) y archivo.
// Mantener presionado un mensaje abre las opciones (guardar / eliminar).
class BurbujaMensaje extends StatelessWidget {
  final Mensaje mensaje;
  final VoidCallback? onMantenerPresionado;

  const BurbujaMensaje({
    super.key,
    required this.mensaje,
    this.onMantenerPresionado,
  });

  String get _hora {
    final h = mensaje.hora;
    return '${h.hour}:${h.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final esMio = mensaje.esMio;
    final datos = TemaActual.datos;
    final contenido = GestureDetector(
      onLongPress: onMantenerPresionado,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.75,
        ),
        margin: const EdgeInsets.symmetric(vertical: 3, horizontal: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: esMio ? datos.burbujaMia : datos.burbujaOtro,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(14),
            topRight: const Radius.circular(14),
            bottomLeft: Radius.circular(esMio ? 14 : 4),
            bottomRight: Radius.circular(esMio ? 4 : 14),
          ),
          boxShadow: const [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 1,
              offset: Offset(0, 1),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (mensaje.esImagen) _foto(context),
            if (mensaje.esArchivo) _archivo(context),
            if (mensaje.texto.isNotEmpty)
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Flexible(
                    child: Text(
                      mensaje.texto,
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _pie(esMio),
                ],
              )
            else
              Align(alignment: Alignment.centerRight, child: _pie(esMio)),
          ],
        ),
      ),
    );
    return Align(
      alignment: esMio ? Alignment.centerRight : Alignment.centerLeft,
      child: contenido,
    );
  }

  Uint8List? _decodificarBase64(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return base64Decode(raw);
    } catch (_) {
      return null;
    }
  }

  void _abrirFotoCompleta(BuildContext context, Widget imagenCompleta) {
    showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            InteractiveViewer(child: Center(child: imagenCompleta)),
            IconButton(
              icon: const Icon(Icons.close, color: Colors.white),
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }

  // Foto del mensaje (base64 en Firestore, remota por URL o local)
  Widget _foto(BuildContext context) {
    final bytes = _decodificarBase64(mensaje.imagenBase64);
    final tieneUrl = mensaje.url != null && mensaje.url!.isNotEmpty;
    final tieneRuta =
        mensaje.rutaImagen != null && mensaje.rutaImagen!.isNotEmpty;

    if (bytes == null && !tieneUrl && !tieneRuta) {
      return const SizedBox.shrink();
    }

    Widget errorBox() => const SizedBox(
      width: 220,
      height: 120,
      child: Center(child: Icon(Icons.broken_image)),
    );

    final Widget miniatura;
    final Widget completa;

    if (bytes != null) {
      miniatura = Image.memory(
        bytes,
        width: 220,
        height: 180,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => errorBox(),
      );
      completa = Image.memory(bytes, fit: BoxFit.contain);
    } else if (tieneUrl) {
      miniatura = Image.network(
        mensaje.url!,
        width: 220,
        height: 180,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => errorBox(),
      );
      completa = Image.network(mensaje.url!, fit: BoxFit.contain);
    } else {
      miniatura = Image.file(
        File(mensaje.rutaImagen!),
        width: 220,
        height: 180,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => errorBox(),
      );
      completa = Image.file(File(mensaje.rutaImagen!), fit: BoxFit.contain);
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: GestureDetector(
        onTap: () => _abrirFotoCompleta(context, completa),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: miniatura,
        ),
      ),
    );
  }

  // Tarjeta del archivo adjunto (nombre + icono). Al tocarla abre el
  // archivo con el selector de apps de Android.
  Widget _archivo(BuildContext context) {
    return GestureDetector(
      onTap: () => _abrirArchivo(context),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        margin: const EdgeInsets.only(bottom: 6),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.06),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.insert_drive_file, size: 30),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                mensaje.nombreArchivo ?? 'Archivo',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Abre el archivo local con el selector de apps de Android.
  Future<void> _abrirArchivo(BuildContext context) async {
    final ruta = mensaje.rutaArchivo;
    if (ruta == null || ruta.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No hay archivo para abrir')),
      );
      return;
    }
    final resultado = await OpenFilex.open(ruta);
    if (resultado.type != ResultType.done) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo abrir el archivo: ${resultado.message}'),
        ),
      );
    }
  }

  // Hora + palomitas (solo en mis mensajes)
  Widget _pie(bool esMio) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          _hora,
          style: const TextStyle(fontSize: 11, color: AppTheme.textoGris),
        ),
        if (esMio) ...[
          const SizedBox(width: 3),
          Icon(
            mensaje.leido ? Icons.done_all : Icons.done,
            size: 15,
            color: mensaje.leido
                ? TemaActual.datos.primario
                : AppTheme.textoGris,
          ),
        ],
      ],
    );
  }
}
