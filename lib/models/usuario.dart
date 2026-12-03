import 'package:cloud_firestore/cloud_firestore.dart';

// Usuario de la app (el que inicia sesión) o contacto de un chat.
class Usuario {
  final String uid;
  final String nombre;
  final String telefono;
  final String iniciales; // se muestran en el avatar si no hay foto
  final String correo; // vacío en usuarios que solo usan teléfono
  final String? fotoPerfilBase64;
  final String? fotoPortadaBase64;

  const Usuario({
    this.uid = '',
    required this.nombre,
    required this.telefono,
    required this.iniciales,
    this.correo = '',
    this.fotoPerfilBase64,
    this.fotoPortadaBase64,
  });

  // Saca las iniciales del nombre: "Ana Pérez" -> "AP"
  factory Usuario.desdeNombre(
    String nombre,
    String telefono, {
    String uid = '',
    String correo = '',
    String? fotoPerfilBase64,
    String? fotoPortadaBase64,
  }) {
    final limpio = nombre.trim();
    final partes = limpio
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    final ini = partes.isEmpty
        ? '?'
        : partes.map((p) => p[0].toUpperCase()).take(2).join();
    return Usuario(
      uid: uid,
      nombre: limpio.isEmpty ? 'Usuario' : limpio,
      telefono: telefono,
      iniciales: ini,
      correo: correo,
      fotoPerfilBase64: fotoPerfilBase64,
      fotoPortadaBase64: fotoPortadaBase64,
    );
  }

  factory Usuario.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final nombre = (data['nombre'] as String? ?? '').trim();
    final telefono = data['telefono'] as String? ?? '';
    final correo = data['correo'] as String? ?? '';
    final uid = (data['uid'] as String? ?? '').isNotEmpty
        ? data['uid'] as String
        : doc.id;
    final inicialesGuardadas = (data['iniciales'] as String? ?? '').trim();
    final fotoPerfil = data['fotoPerfilBase64'] as String?;
    final fotoPortada = data['fotoPortadaBase64'] as String?;

    if (inicialesGuardadas.isNotEmpty && nombre.isNotEmpty) {
      return Usuario(
        uid: uid,
        nombre: nombre,
        telefono: telefono,
        iniciales: inicialesGuardadas,
        correo: correo,
        fotoPerfilBase64: fotoPerfil,
        fotoPortadaBase64: fotoPortada,
      );
    }

    return Usuario.desdeNombre(
      nombre.isNotEmpty ? nombre : telefono,
      telefono,
      uid: uid,
      correo: correo,
      fotoPerfilBase64: fotoPerfil,
      fotoPortadaBase64: fotoPortada,
    );
  }
}
