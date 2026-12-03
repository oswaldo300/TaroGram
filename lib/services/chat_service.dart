import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:tarogram/models/chat.dart';
import 'package:tarogram/models/mensaje.dart';
import 'package:tarogram/models/usuario.dart';

// Servicio de mensajería en tiempo real con Cloud Firestore.
// El UID del remitente SIEMPRE se obtiene de FirebaseAuth.instance.currentUser.
class ChatService {
  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  static final Map<String, Usuario> _cacheUsuarios = {};

  ChatService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _db = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  String _uidActual() {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      throw StateError('No hay un usuario autenticado en Firebase Auth.');
    }
    return uid;
  }

  // Chats en los que participa el usuario, ordenados por última actividad.
  Stream<List<Chat>> chatsDe(String miUid) {
    final uid = _auth.currentUser?.uid ?? miUid;
    return _db
        .collection('chats')
        .where('participantes', arrayContains: uid)
        .orderBy('actualizadoEn', descending: true)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs.map((doc) => Chat.fromFirestore(doc)).toList(),
        );
  }

  // Mensajes de un chat ordenados del más antiguo al más reciente.
  Stream<List<Mensaje>> mensajesDe(String chatId) {
    return _db
        .collection('chats')
        .doc(chatId)
        .collection('mensajes')
        .orderBy('creadoEn', descending: false)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs.map((doc) => Mensaje.fromFirestore(doc)).toList(),
        );
  }

  // Cuenta en tiempo real los mensajes no leídos de un chat para miUid.
  Stream<int> contarNoLeidos(String chatId, String miUid) {
    final uid = _auth.currentUser?.uid ?? miUid;
    return _db
        .collection('chats')
        .doc(chatId)
        .collection('mensajes')
        .snapshots()
        .map((snapshot) {
          var noLeidos = 0;
          for (final doc in snapshot.docs) {
            final data = doc.data();
            final remitente = data['remitenteId'] as String? ?? '';
            final leidoPor = (data['leidoPor'] as List<dynamic>? ?? const [])
                .map((e) => e.toString());
            if (remitente.isNotEmpty &&
                remitente != uid &&
                !leidoPor.contains(uid)) {
              noLeidos++;
            }
          }
          return noLeidos;
        });
  }

  // Crea o reutiliza un chat directo con ID determinista (UIDs ordenados con '_').
  Future<String> crearChatDirecto(String miUid, String otroUid) async {
    final uidActual = _uidActual();
    final ids = [uidActual, otroUid]..sort();
    final chatId = '${ids[0]}_${ids[1]}';
    final docRef = _db.collection('chats').doc(chatId);

    try {
      final existente = await docRef.get();
      if (existente.exists) {
        return chatId;
      }
    } on FirebaseException catch (e) {
      // Con reglas estrictas de Firestore, leer un doc inexistente devuelve
      // permission-denied porque resource es null; procedemos a crearlo.
      if (e.code != 'permission-denied') rethrow;
    }

    await docRef.set({
      'participantes': ids,
      'tipo': 'directo',
      'nombre': '',
      'ultimoMensaje': '',
      'ultimoMensajeEn': FieldValue.serverTimestamp(),
      'ultimoRemitenteId': '',
      'creadoEn': FieldValue.serverTimestamp(),
      'actualizadoEn': FieldValue.serverTimestamp(),
    });

    return chatId;
  }

  // Crea un grupo nuevo en Firestore incluyendo siempre al creador.
  Future<String> crearGrupo(
    String miUid,
    String nombre,
    List<String> miembrosUids,
  ) async {
    final uidActual = _uidActual();
    final participantes = <String>{
      uidActual,
      ...miembrosUids.where((u) => u.isNotEmpty),
    }.toList();

    final docRef = _db.collection('chats').doc();
    await docRef.set({
      'participantes': participantes,
      'tipo': 'grupo',
      'nombre': nombre.trim(),
      'ultimoMensaje': '',
      'ultimoMensajeEn': FieldValue.serverTimestamp(),
      'ultimoRemitenteId': '',
      'creadoEn': FieldValue.serverTimestamp(),
      'actualizadoEn': FieldValue.serverTimestamp(),
    });

    return docRef.id;
  }

  // Envía un mensaje de texto y actualiza el resumen del chat en un batch.
  Future<void> enviarMensaje(String chatId, String miUid, String texto) async {
    final textoLimpio = texto.trim();
    if (textoLimpio.isEmpty) return;

    // Siempre se toma el UID autenticado, nunca el parámetro recibido de la UI.
    final remitenteId = _uidActual();

    final chatRef = _db.collection('chats').doc(chatId);
    final mensajeRef = chatRef.collection('mensajes').doc();

    final batch = _db.batch();
    batch.set(mensajeRef, {
      'remitenteId': remitenteId,
      'texto': textoLimpio,
      'tipo': 'texto',
      'creadoEn': FieldValue.serverTimestamp(),
      'leidoPor': [remitenteId],
    });
    batch.update(chatRef, {
      'ultimoMensaje': textoLimpio,
      'ultimoMensajeEn': FieldValue.serverTimestamp(),
      'ultimoRemitenteId': remitenteId,
      'actualizadoEn': FieldValue.serverTimestamp(),
    });

    await batch.commit();
  }

  // Envía una foto comprimida en base64 dentro del mensaje para que se vea
  // en tiempo real en ambos dispositivos sin requerir plan Blaze de Storage.
  Future<void> enviarImagen(
    String chatId,
    String miUid,
    Uint8List bytesImagen, {
    String texto = '',
  }) async {
    final imagenBase64 = base64Encode(bytesImagen);
    if (imagenBase64.length > 900000) {
      throw Exception(
        'La imagen es demasiado grande. Intenta con una más ligera.',
      );
    }

    // Siempre se toma el UID autenticado, nunca el parámetro recibido de la UI.
    final remitenteId = _uidActual();
    final textoLimpio = texto.trim();
    final resumen = textoLimpio.isNotEmpty ? '📷 $textoLimpio' : '📷 Foto';

    final chatRef = _db.collection('chats').doc(chatId);
    final mensajeRef = chatRef.collection('mensajes').doc();

    final batch = _db.batch();
    batch.set(mensajeRef, {
      'remitenteId': remitenteId,
      'texto': textoLimpio,
      'tipo': 'imagen',
      'imagenBase64': imagenBase64,
      'creadoEn': FieldValue.serverTimestamp(),
      'leidoPor': [remitenteId],
    });
    batch.update(chatRef, {
      'ultimoMensaje': resumen,
      'ultimoMensajeEn': FieldValue.serverTimestamp(),
      'ultimoRemitenteId': remitenteId,
      'actualizadoEn': FieldValue.serverTimestamp(),
    });

    await batch.commit();
  }

  // Elimina un mensaje propio en Firestore y actualiza el último mensaje del chat.
  Future<void> eliminarMensaje(String chatId, String mensajeId) async {
    _uidActual();
    final chatRef = _db.collection('chats').doc(chatId);
    await chatRef.collection('mensajes').doc(mensajeId).delete();

    final ultimoSnap = await chatRef
        .collection('mensajes')
        .orderBy('creadoEn', descending: true)
        .limit(1)
        .get();

    if (ultimoSnap.docs.isEmpty) {
      await chatRef.update({
        'ultimoMensaje': '',
        'ultimoRemitenteId': '',
        'actualizadoEn': FieldValue.serverTimestamp(),
      });
      return;
    }

    final data = ultimoSnap.docs.first.data();
    final tipo = data['tipo'] as String? ?? 'texto';
    final texto = (data['texto'] as String? ?? '').trim();
    final nombreArchivo = data['nombreArchivo'] as String?;

    final String resumen;
    if (tipo == 'imagen') {
      resumen = texto.isNotEmpty ? '📷 $texto' : '📷 Foto';
    } else if (tipo == 'archivo') {
      resumen = '📎 ${nombreArchivo ?? 'Archivo'}';
    } else {
      resumen = texto;
    }

    await chatRef.update({
      'ultimoMensaje': resumen,
      'ultimoMensajeEn': data['creadoEn'] ?? FieldValue.serverTimestamp(),
      'ultimoRemitenteId': data['remitenteId'] as String? ?? '',
      'actualizadoEn': data['creadoEn'] ?? FieldValue.serverTimestamp(),
    });
  }

  // Agrega miUid a leidoPor en los mensajes del chat que no son míos.
  Future<void> marcarLeidos(String chatId, String miUid) async {
    final uidActual = _uidActual();
    final snapshot = await _db
        .collection('chats')
        .doc(chatId)
        .collection('mensajes')
        .get();

    final pendientes = snapshot.docs.where((doc) {
      final data = doc.data();
      final remitente = data['remitenteId'] as String? ?? '';
      if (remitente.isEmpty || remitente == uidActual) return false;
      final leidoPor = (data['leidoPor'] as List<dynamic>? ?? const [])
          .map((e) => e.toString());
      return !leidoPor.contains(uidActual);
    }).toList();

    if (pendientes.isEmpty) return;

    const tamanoLote = 400;
    for (var i = 0; i < pendientes.length; i += tamanoLote) {
      final lote = pendientes.skip(i).take(tamanoLote);
      final batch = _db.batch();
      for (final doc in lote) {
        batch.update(doc.reference, {
          'leidoPor': FieldValue.arrayUnion([uidActual]),
        });
      }
      await batch.commit();
    }
  }

  // Lee usuarios registrados en Firestore (máximo 50), excluyendo al actual.
  Future<List<Usuario>> buscarUsuarios() async {
    final miUid = _auth.currentUser?.uid ?? '';
    final snapshot = await _db.collection('usuarios').limit(50).get();
    final usuarios = snapshot.docs
        .map((doc) => Usuario.fromFirestore(doc))
        .where((u) => u.uid.isNotEmpty && u.uid != miUid)
        .toList();

    for (final u in usuarios) {
      _cacheUsuarios[u.uid] = u;
    }

    usuarios.sort(
      (a, b) => a.nombre.toLowerCase().compareTo(b.nombre.toLowerCase()),
    );
    return usuarios;
  }

  // Obtiene el perfil de un usuario por UID (con caché en memoria).
  Future<Usuario?> obtenerUsuario(String uid) async {
    if (uid.isEmpty) return null;
    final enCache = _cacheUsuarios[uid];
    if (enCache != null) return enCache;

    final doc = await _db.collection('usuarios').doc(uid).get();
    if (!doc.exists) return null;

    final usuario = Usuario.fromFirestore(doc);
    _cacheUsuarios[uid] = usuario;
    return usuario;
  }

  // Escucha en tiempo real el perfil de un usuario (nombre, foto de perfil y portada).
  Stream<Usuario?> usuarioStream(String uid) {
    if (uid.isEmpty) return Stream.value(null);
    return _db.collection('usuarios').doc(uid).snapshots().map((doc) {
      if (!doc.exists) return null;
      final usuario = Usuario.fromFirestore(doc);
      _cacheUsuarios[uid] = usuario;
      return usuario;
    });
  }

  // Permite consultar rápidamente la caché síncrona de usuarios ya cargados.
  Usuario? usuarioEnCache(String uid) => _cacheUsuarios[uid];
}
