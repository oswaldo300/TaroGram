import 'dart:io';

import 'package:flutter/material.dart';
import 'package:tarogram/models/mensaje.dart';
import 'package:tarogram/theme/app_theme.dart';

// Burbuja de mensaje: a la derecha si es mía, a la izquierda si es del
// otro. Igual que en Telegram, la hora va dentro de la burbuja, abajo a
// la derecha. Soporta texto, foto y archivo. Mantener presionado un
// mensaje permite guardarlo en Mensajes guardados.
class BurbujaMensaje extends StatelessWidget {
  final Mensaje mensaje;
  final VoidCallback? onGuardar;

  const BurbujaMensaje({super.key, required this.mensaje, this.onGuardar});

  String get _hora {
    final h = mensaje.hora;
    return '${h.hour}:${h.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final esMio = mensaje.esMio;
    final datos = TemaActual.datos;
    final contenido = GestureDetector(
      onLongPress: onGuardar == null
          ? null
          : () {
              onGuardar!();
            },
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
                color: Colors.black12, blurRadius: 1, offset: Offset(0, 1)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (mensaje.esImagen) _foto(),
            if (mensaje.esArchivo) _archivo(),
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
              Align(
                alignment: Alignment.centerRight,
                child: _pie(esMio),
              ),
          ],
        ),
      ),
    );
    return Align(
      alignment: esMio ? Alignment.centerRight : Alignment.centerLeft,
      child: contenido,
    );
  }

  // Foto del mensaje (local, tomada o elegida de la galería)
  Widget _foto() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.file(
          File(mensaje.rutaImagen!),
          width: 220,
          height: 180,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const SizedBox(
            width: 220,
            height: 120,
            child: Center(child: Icon(Icons.broken_image)),
          ),
        ),
      ),
    );
  }

  // Tarjeta del archivo adjunto (nombre + icono)
  Widget _archivo() {
    return Container(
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
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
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
