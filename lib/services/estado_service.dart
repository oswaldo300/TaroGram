import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:tarogram/models/estado.dart';

// Servicio de estados en tiempo real con Cloud Firestore.
// Permite publicar estados (texto y/o foto), ver los de todos en vivo
// y eliminar los propios reflejándose al instante en todos los dispositivos.
class EstadoService {
  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  EstadoService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _db = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  String _uidActual() {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      throw StateError('No hay un usuario autenticado en Firebase Auth.');
    }
    return uid;
  }

  // Todos los estados ordenados del más reciente al más antiguo.
  Stream<List<Estado>> estadosStream() {
    return _db
        .collection('estados')
        .orderBy('creadoEn', descending: true)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs.map((doc) => Estado.fromFirestore(doc)).toList(),
        );
  }

  // Publica un estado nuevo en Firestore (texto y/o foto comprimida).
  Future<void> publicarEstado({
    required String autor,
    required String texto,
    Uint8List? bytesImagen,
  }) async {
    final autorUid = _uidActual();
    final textoLimpio = texto.trim();

    String? imagenBase64;
    if (bytesImagen != null && bytesImagen.isNotEmpty) {
      imagenBase64 = base64Encode(bytesImagen);
      if (imagenBase64.length > 900000) {
        throw Exception(
          'La foto es demasiado grande. Intenta con otra más ligera.',
        );
      }
    }

    if (textoLimpio.isEmpty && imagenBase64 == null) return;

    await _db.collection('estados').add({
      'autorUid': autorUid,
      'autor': autor.trim().isNotEmpty ? autor.trim() : 'Usuario',
      'texto': textoLimpio,
      if (imagenBase64 != null) 'imagenBase64': imagenBase64,
      'creadoEn': FieldValue.serverTimestamp(),
    });
  }

  // Elimina un estado propio en Firestore (se borra al instante en todos los dispositivos).
  Future<void> eliminarEstado(String estadoId) async {
    _uidActual();
    await _db.collection('estados').doc(estadoId).delete();
  }
}
