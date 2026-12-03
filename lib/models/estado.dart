import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

// Un estado (texto y/o foto) publicado en tiempo real en Firestore.
class Estado {
  final String id;
  final String autorUid;
  final String autor;
  final String texto;
  final String? rutaFoto;
  final String? imagenBase64;
  final DateTime fecha;
  final bool? esMioLocal;

  const Estado({
    required this.id,
    this.autorUid = '',
    required this.autor,
    required this.texto,
    this.rutaFoto,
    this.imagenBase64,
    required this.fecha,
    this.esMioLocal,
  });

  bool get esMio {
    if (autorUid.isEmpty) return esMioLocal ?? false;
    if (Firebase.apps.isEmpty) return esMioLocal ?? false;
    final miUid = FirebaseAuth.instance.currentUser?.uid;
    if (miUid == null || miUid.isEmpty) return esMioLocal ?? false;
    return autorUid == miUid;
  }

  bool get tieneFoto =>
      (imagenBase64 != null && imagenBase64!.isNotEmpty) ||
      (rutaFoto != null && rutaFoto!.isNotEmpty);

  // "hace 5 min" / "hace 2 h" para mostrar junto al estado
  String get hace {
    final dif = DateTime.now().difference(fecha);
    if (dif.inMinutes < 1) return 'ahora mismo';
    if (dif.inMinutes < 60) return 'hace ${dif.inMinutes} min';
    if (dif.inHours < 24) return 'hace ${dif.inHours} h';
    return 'hace ${dif.inDays} d';
  }

  factory Estado.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final ts = data['creadoEn'];
    final fecha = ts is Timestamp ? ts.toDate() : DateTime.now();

    return Estado(
      id: doc.id,
      autorUid: data['autorUid'] as String? ?? '',
      autor: (data['autor'] as String? ?? '').trim().isNotEmpty
          ? (data['autor'] as String).trim()
          : 'Usuario',
      texto: data['texto'] as String? ?? '',
      imagenBase64: data['imagenBase64'] as String?,
      fecha: fecha,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'autorUid': autorUid,
    'autor': autor,
    'texto': texto,
    'rutaFoto': rutaFoto,
    'imagenBase64': imagenBase64,
    'fecha': fecha.toIso8601String(),
    'esMio': esMio,
  };

  factory Estado.fromJson(Map<String, dynamic> json) {
    return Estado(
      id: json['id'] as String,
      autorUid: json['autorUid'] as String? ?? '',
      autor: json['autor'] as String,
      texto: json['texto'] as String? ?? '',
      rutaFoto: json['rutaFoto'] as String?,
      imagenBase64: json['imagenBase64'] as String?,
      fecha: DateTime.parse(json['fecha'] as String),
      esMioLocal: json['esMio'] as bool? ?? false,
    );
  }

  static List<Estado> listaFromJson(String raw) {
    final lista = jsonDecode(raw) as List<dynamic>;
    return lista
        .map((e) => Estado.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  static String listaToJson(List<Estado> estados) {
    return jsonEncode(estados.map((e) => e.toJson()).toList());
  }
}
