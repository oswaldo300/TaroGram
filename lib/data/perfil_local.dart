import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Foto de perfil y portada del usuario: sincronizadas en tiempo real con
// Firestore (usuarios/{uid}) y respaldadas localmente.
class PerfilLocal {
  PerfilLocal._();

  static const String _claveFoto = 'foto_perfil_ruta';
  static const String _clavePortada = 'foto_portada_ruta';

  static final ValueNotifier<String?> fotoPerfil = ValueNotifier<String?>(null);
  static final ValueNotifier<String?> fotoPortada = ValueNotifier<String?>(
    null,
  );
  static final ValueNotifier<String?> fotoPerfilBase64 = ValueNotifier<String?>(
    null,
  );
  static final ValueNotifier<String?> fotoPortadaBase64 =
      ValueNotifier<String?>(null);

  static StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _subPerfil;
  static String? _uidEscuchado;

  static Future<void> cargar() async {
    final prefs = await SharedPreferences.getInstance();
    final foto = prefs.getString(_claveFoto);
    final portada = prefs.getString(_clavePortada);
    if (foto != null && await File(foto).exists()) {
      fotoPerfil.value = foto;
    }
    if (portada != null && await File(portada).exists()) {
      fotoPortada.value = portada;
    }
  }

  // Escucha en tiempo real usuarios/{uid} para reflejar foto de perfil y portada.
  static void escucharUsuario(String uid) {
    if (uid.isEmpty || Firebase.apps.isEmpty) return;
    if (_uidEscuchado == uid && _subPerfil != null) return;

    _subPerfil?.cancel();
    _uidEscuchado = uid;
    fotoPerfil.value = null;
    fotoPortada.value = null;
    fotoPerfilBase64.value = null;
    fotoPortadaBase64.value = null;

    _subPerfil = FirebaseFirestore.instance
        .collection('usuarios')
        .doc(uid)
        .snapshots()
        .listen((doc) {
          final data = doc.data();
          if (data == null) return;
          final perfil = data['fotoPerfilBase64'] as String?;
          final portada = data['fotoPortadaBase64'] as String?;
          fotoPerfilBase64.value = (perfil != null && perfil.isNotEmpty)
              ? perfil
              : null;
          fotoPortadaBase64.value = (portada != null && portada.isNotEmpty)
              ? portada
              : null;
        });
  }

  // Limpia suscripción y fotos en memoria al cerrar sesión.
  static Future<void> limpiarSesion() async {
    await _subPerfil?.cancel();
    _subPerfil = null;
    _uidEscuchado = null;
    fotoPerfil.value = null;
    fotoPortada.value = null;
    fotoPerfilBase64.value = null;
    fotoPortadaBase64.value = null;
  }

  // Copia la imagen elegida a documentos y devuelve su ruta local.
  static Future<String?> guardarFoto(XFile imagen, String nombre) async {
    final dir = await getApplicationDocumentsDirectory();
    final destino = File(
      '${dir.path}/$nombre${DateTime.now().millisecondsSinceEpoch}.jpg',
    );
    await File(imagen.path).copy(destino.path);
    return destino.path;
  }

  // Actualiza foto de perfil en Firestore + memoria local.
  static Future<void> ponerFotoPerfil(
    String ruta, {
    Uint8List? bytes,
  }) async {
    fotoPerfil.value = ruta;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_claveFoto, ruta);

    if (bytes != null && Firebase.apps.isNotEmpty) {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null && uid.isNotEmpty) {
        final b64 = base64Encode(bytes);
        if (b64.length > 420000) {
          throw Exception(
            'La foto de perfil es demasiado grande. Intenta con otra.',
          );
        }
        fotoPerfilBase64.value = b64;
        await FirebaseFirestore.instance.collection('usuarios').doc(uid).set({
          'fotoPerfilBase64': b64,
        }, SetOptions(merge: true));
      }
    }
  }

  // Actualiza foto de portada en Firestore + memoria local.
  static Future<void> ponerFotoPortada(
    String ruta, {
    Uint8List? bytes,
  }) async {
    fotoPortada.value = ruta;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_clavePortada, ruta);

    if (bytes != null && Firebase.apps.isNotEmpty) {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null && uid.isNotEmpty) {
        final b64 = base64Encode(bytes);
        if (b64.length > 450000) {
          throw Exception(
            'La foto de portada es demasiado grande. Intenta con otra.',
          );
        }
        fotoPortadaBase64.value = b64;
        await FirebaseFirestore.instance.collection('usuarios').doc(uid).set({
          'fotoPortadaBase64': b64,
        }, SetOptions(merge: true));
      }
    }
  }

  static Future<void> quitarFotoPerfil() async {
    fotoPerfil.value = null;
    fotoPerfilBase64.value = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_claveFoto);

    if (Firebase.apps.isNotEmpty) {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null && uid.isNotEmpty) {
        await FirebaseFirestore.instance.collection('usuarios').doc(uid).set({
          'fotoPerfilBase64': FieldValue.delete(),
        }, SetOptions(merge: true));
      }
    }
  }

  static Future<void> quitarFotoPortada() async {
    fotoPortada.value = null;
    fotoPortadaBase64.value = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_clavePortada);

    if (Firebase.apps.isNotEmpty) {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null && uid.isNotEmpty) {
        await FirebaseFirestore.instance.collection('usuarios').doc(uid).set({
          'fotoPortadaBase64': FieldValue.delete(),
        }, SetOptions(merge: true));
      }
    }
  }
}
