import 'package:flutter/material.dart';
import 'package:tarogram/models/chat.dart';
import 'package:tarogram/theme/app_theme.dart';
import 'package:tarogram/widgets/logo_tecgram.dart';

// Un renglón de la bandeja de entrada: avatar, nombre, último mensaje,
// hora y contador de mensajes sin leer.
class TarjetaChat extends StatelessWidget {
  final Chat chat;
  final VoidCallback alTocar;
  final String miUid;
  final int? sinLeerOverride;

  const TarjetaChat({
    super.key,
    required this.chat,
    required this.alTocar,
    this.miUid = '',
    this.sinLeerOverride,
  });

  bool get _ultimoEsMio {
    if (chat.esGuardados) {
      return chat.mensajes.isNotEmpty && chat.mensajes.last.esMio;
    }
    return miUid.isNotEmpty &&
        chat.ultimoMensaje.isNotEmpty &&
        chat.ultimoRemitenteId == miUid;
  }

  @override
  Widget build(BuildContext context) {
    final datos = TemaActual.datos;
    final sinLeer = sinLeerOverride ?? chat.sinLeer;
    final textoUltimo = chat.textoUltimoMensaje;

    return ListTile(
      onTap: alTocar,
      leading: chat.esGuardados
          ? CircleAvatar(
              radius: 26,
              backgroundColor: datos.primario,
              child: const Icon(Icons.bookmark, color: Colors.white),
            )
          : chat.esGrupo
          ? CircleAvatar(
              radius: 26,
              backgroundColor: datos.primario,
              child: const Icon(Icons.group, color: Colors.white),
            )
          : AvatarIniciales(
              iniciales: chat.contacto.iniciales,
              nombre: chat.contacto.nombre,
              fotoBase64: chat.contacto.fotoPerfilBase64,
            ),
      title: Row(
        children: [
          if (chat.fijado)
            const Padding(
              padding: EdgeInsets.only(right: 4),
              child: Icon(Icons.push_pin, size: 14, color: AppTheme.textoGris),
            ),
          Expanded(
            child: Text(
              chat.contacto.nombre,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
            ),
          ),
          Text(
            chat.horaCorta,
            style: TextStyle(
              fontSize: 12,
              color: sinLeer > 0 ? datos.primario : AppTheme.textoGris,
            ),
          ),
        ],
      ),
      subtitle: Row(
        children: [
          if (_ultimoEsMio)
            Padding(
              padding: const EdgeInsets.only(right: 3),
              child: Icon(Icons.done_all, size: 16, color: datos.primario),
            ),
          Expanded(
            child: Text(
              textoUltimo,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppTheme.textoGris),
            ),
          ),
          if (sinLeer > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: datos.primario,
                shape: BoxShape.circle,
              ),
              child: Text(
                '$sinLeer',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
