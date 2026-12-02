import 'dart:convert';

// Un estado (texto y/o foto) publicado por un contacto o por mí.
// Todo es local: no hay servidor, los estados viven en el celular.
class Estado {
  final String id;
  final String autor;
  final String texto;
  final String? rutaFoto;
  final DateTime fecha;
  final bool esMio;

  const Estado({
    required this.id,
    required this.autor,
    required this.texto,
    this.rutaFoto,
    required this.fecha,
    this.esMio = false,
  });

  // "hace 5 min" / "hace 2 h" para mostrar junto al estado
  String get hace {
    final dif = DateTime.now().difference(fecha);
    if (dif.inMinutes < 1) return 'ahora mismo';
    if (dif.inMinutes < 60) return 'hace ${dif.inMinutes} min';
    if (dif.inHours < 24) return 'hace ${dif.inHours} h';
    return 'hace ${dif.inDays} d';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'autor': autor,
        'texto': texto,
        'rutaFoto': rutaFoto,
        'fecha': fecha.toIso8601String(),
        'esMio': esMio,
      };

  factory Estado.fromJson(Map<String, dynamic> json) {
    return Estado(
      id: json['id'] as String,
      autor: json['autor'] as String,
      texto: json['texto'] as String? ?? '',
      rutaFoto: json['rutaFoto'] as String?,
      fecha: DateTime.parse(json['fecha'] as String),
      esMio: json['esMio'] as bool? ?? false,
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
