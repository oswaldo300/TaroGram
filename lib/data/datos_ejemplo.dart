import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:tarogram/models/chat.dart';
import 'package:tarogram/models/mensaje.dart';
import 'package:tarogram/models/usuario.dart';

// Chat local de "Mensajes guardados": UNA sola instancia compartida para que
// lo que se guarde desde cualquier sala aparezca en la lista.
class DatosEjemplo {
  DatosEjemplo._();

  static final Chat mensajesGuardados = Chat(
    id: 'guardados',
    fijado: true,
    esGuardados: true,
    contacto: const Usuario(
      nombre: 'Mensajes guardados',
      telefono: '',
      iniciales: 'MG',
    ),
    mensajes: [
      Mensaje(
        texto: 'Guarda aquí tus notas, ideas y recordatorios.',
        creadoEn: DateTime.now().subtract(const Duration(minutes: 2)),
        esMioLocal: false,
        leidoLocal: true,
      ),
    ],
  );

  // Guarda una copia de un mensaje en "Mensajes guardados".
  static void guardarMensaje(Mensaje original) {
    final miUid = Firebase.apps.isNotEmpty
        ? (FirebaseAuth.instance.currentUser?.uid ?? '')
        : '';
    mensajesGuardados.mensajes.add(
      Mensaje(
        remitenteId: miUid,
        texto: original.texto,
        creadoEn: DateTime.now(),
        tipo: original.tipo,
        url: original.url,
        imagenBase64: original.imagenBase64,
        rutaImagen: original.rutaImagen,
        nombreArchivo: original.nombreArchivo,
        rutaArchivo: original.rutaArchivo,
        esMioLocal: true,
        leidoLocal: true,
      ),
    );
  }
}
