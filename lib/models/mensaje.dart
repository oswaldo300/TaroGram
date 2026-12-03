import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

// Un mensaje dentro de una sala de chat (Firestore o local en Mensajes guardados).
class Mensaje {
  final String id;
  final String remitenteId;
  final String texto;
  final DateTime creadoEn;
  final String tipo; // 'texto', 'imagen' o 'archivo'
  final String? url;
  final String? imagenBase64;
  final String? nombreArchivo;
  final List<String> leidoPor;
  final String? rutaImagen; // ruta local (Mensajes guardados / fase B)
  final String? rutaArchivo; // ruta local (Mensajes guardados / fase B)
  final bool? esMioLocal;
  final bool leidoLocal;

  const Mensaje({
    this.id = '',
    this.remitenteId = '',
    required this.texto,
    required this.creadoEn,
    this.tipo = 'texto',
    this.url,
    this.imagenBase64,
    this.nombreArchivo,
    this.leidoPor = const [],
    this.rutaImagen,
    this.rutaArchivo,
    this.esMioLocal,
    this.leidoLocal = false,
  });

  DateTime get hora => creadoEn;

  // Compara remitenteId contra el UID del usuario autenticado en Firebase Auth.
  bool get esMio {
    if (remitenteId.isEmpty) return esMioLocal ?? false;
    if (Firebase.apps.isEmpty) return esMioLocal ?? false;
    final miUid = FirebaseAuth.instance.currentUser?.uid;
    if (miUid == null || miUid.isEmpty) return esMioLocal ?? false;
    return remitenteId == miUid;
  }

  // En mensajes propios: true si al menos otro participante ya lo leyó.
  // En mensajes recibidos: true si mi UID está en leidoPor.
  bool get leido {
    if (leidoPor.isEmpty) return leidoLocal;
    if (esMio) {
      return leidoPor.any((uid) => uid != remitenteId);
    }
    if (Firebase.apps.isEmpty) return leidoLocal;
    final miUid = FirebaseAuth.instance.currentUser?.uid;
    if (miUid == null || miUid.isEmpty) return leidoLocal;
    return leidoPor.contains(miUid);
  }

  bool get esImagen =>
      tipo == 'imagen' ||
      (imagenBase64 != null && imagenBase64!.isNotEmpty) ||
      (rutaImagen != null && rutaImagen!.isNotEmpty);

  bool get esArchivo =>
      tipo == 'archivo' ||
      (nombreArchivo != null && nombreArchivo!.isNotEmpty);

  factory Mensaje.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final ts = data['creadoEn'];
    final fecha = ts is Timestamp ? ts.toDate() : DateTime.now();
    final leidos = (data['leidoPor'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList();

    return Mensaje(
      id: doc.id,
      remitenteId: data['remitenteId'] as String? ?? '',
      texto: data['texto'] as String? ?? '',
      creadoEn: fecha,
      tipo: data['tipo'] as String? ?? 'texto',
      url: data['url'] as String?,
      imagenBase64: data['imagenBase64'] as String?,
      nombreArchivo: data['nombreArchivo'] as String?,
      leidoPor: leidos,
    );
  }

  Map<String, dynamic> toFirestore({bool usarServerTimestamp = true}) {
    return {
      'remitenteId': remitenteId,
      'texto': texto,
      'tipo': tipo,
      'creadoEn': usarServerTimestamp
          ? FieldValue.serverTimestamp()
          : Timestamp.fromDate(creadoEn),
      'leidoPor': leidoPor,
      if (url != null) 'url': url,
      if (imagenBase64 != null) 'imagenBase64': imagenBase64,
      if (nombreArchivo != null) 'nombreArchivo': nombreArchivo,
    };
  }
}
