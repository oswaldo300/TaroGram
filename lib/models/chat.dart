import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:tarogram/models/mensaje.dart';
import 'package:tarogram/models/usuario.dart';

// Una conversación de la bandeja de entrada (directo, grupo o Mensajes guardados).
class Chat {
  final String id;
  final List<String> participantes;
  final String tipo; // 'directo' o 'grupo'
  final String nombreGrupo;
  final String ultimoMensaje;
  final DateTime? ultimoMensajeEn;
  final String ultimoRemitenteId;
  final DateTime? creadoEn;
  final DateTime actualizadoEn;
  final Usuario contacto;
  final List<Mensaje> mensajes;
  final bool fijado;
  final bool silenciado;
  final bool esGuardados;
  final int sinLeer;

  Chat({
    required this.id,
    this.participantes = const [],
    this.tipo = 'directo',
    this.nombreGrupo = '',
    this.ultimoMensaje = '',
    this.ultimoMensajeEn,
    this.ultimoRemitenteId = '',
    this.creadoEn,
    DateTime? actualizadoEn,
    required this.contacto,
    this.mensajes = const [],
    this.fijado = false,
    this.silenciado = false,
    this.esGuardados = false,
    this.sinLeer = 0,
  }) : actualizadoEn = actualizadoEn ?? DateTime.now();

  bool get esGrupo => tipo == 'grupo';

  // Texto del último mensaje para mostrar en la bandeja
  String get textoUltimoMensaje {
    if (esGuardados) {
      if (mensajes.isEmpty) return '';
      final ultimo = mensajes.last;
      if (ultimo.esImagen) return '📷 Foto';
      if (ultimo.esArchivo) return '📎 ${ultimo.nombreArchivo ?? 'Archivo'}';
      return ultimo.texto;
    }
    return ultimoMensaje;
  }

  // Hora del último mensaje en formato corto: "10:24", "ayer" o "dd/MM"
  String get horaCorta {
    DateTime? fecha;
    if (esGuardados) {
      fecha = mensajes.isEmpty ? null : mensajes.last.creadoEn;
    } else if (ultimoMensaje.isNotEmpty) {
      fecha = ultimoMensajeEn ?? actualizadoEn;
    }
    if (fecha == null) return '';

    final ahora = DateTime.now();
    if (fecha.year == ahora.year &&
        fecha.month == ahora.month &&
        fecha.day == ahora.day) {
      final mm = fecha.minute.toString().padLeft(2, '0');
      return '${fecha.hour}:$mm';
    }
    final ayer = ahora.subtract(const Duration(days: 1));
    if (fecha.year == ayer.year &&
        fecha.month == ayer.month &&
        fecha.day == ayer.day) {
      return 'ayer';
    }
    final dd = fecha.day.toString().padLeft(2, '0');
    final mo = fecha.month.toString().padLeft(2, '0');
    return '$dd/$mo';
  }

  factory Chat.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc, {
    Usuario? contacto,
  }) {
    final data = doc.data() ?? const <String, dynamic>{};
    final participantes = (data['participantes'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList();
    final tipo = data['tipo'] as String? ?? 'directo';
    final nombreGrupo = (data['nombre'] as String? ?? '').trim();
    final ultimoMensaje = data['ultimoMensaje'] as String? ?? '';
    final ultimoMensajeTs = data['ultimoMensajeEn'];
    final creadoTs = data['creadoEn'];
    final actualizadoTs = data['actualizadoEn'];

    final Usuario contactoResuelto;
    if (contacto != null) {
      contactoResuelto = contacto;
    } else if (tipo == 'grupo') {
      contactoResuelto = Usuario.desdeNombre(
        nombreGrupo.isNotEmpty ? nombreGrupo : 'Grupo',
        '',
      );
    } else {
      contactoResuelto = const Usuario(
        nombre: 'Cargando...',
        telefono: '',
        iniciales: '?',
      );
    }

    return Chat(
      id: doc.id,
      participantes: participantes,
      tipo: tipo,
      nombreGrupo: nombreGrupo,
      ultimoMensaje: ultimoMensaje,
      ultimoMensajeEn: ultimoMensajeTs is Timestamp
          ? ultimoMensajeTs.toDate()
          : null,
      ultimoRemitenteId: data['ultimoRemitenteId'] as String? ?? '',
      creadoEn: creadoTs is Timestamp ? creadoTs.toDate() : null,
      actualizadoEn: actualizadoTs is Timestamp
          ? actualizadoTs.toDate()
          : DateTime.now(),
      contacto: contactoResuelto,
    );
  }

  Chat conContacto(Usuario nuevoContacto) {
    return Chat(
      id: id,
      participantes: participantes,
      tipo: tipo,
      nombreGrupo: nombreGrupo,
      ultimoMensaje: ultimoMensaje,
      ultimoMensajeEn: ultimoMensajeEn,
      ultimoRemitenteId: ultimoRemitenteId,
      creadoEn: creadoEn,
      actualizadoEn: actualizadoEn,
      contacto: nuevoContacto,
      mensajes: mensajes,
      fijado: fijado,
      silenciado: silenciado,
      esGuardados: esGuardados,
      sinLeer: sinLeer,
    );
  }
}
