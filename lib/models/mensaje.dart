// Un mensaje dentro de una sala de chat.
// Puede ser solo texto, una foto o un archivo (rutas locales en el celular).
class Mensaje {
  final String texto;
  final DateTime hora;
  final bool esMio; // true = lo mandé yo, false = lo mandó el otro
  final bool leido;
  final String? rutaImagen; // foto tomada o elegida de la galería
  final String? nombreArchivo; // nombre del archivo adjunto
  final String? rutaArchivo; // ruta local del archivo adjunto

  const Mensaje({
    required this.texto,
    required this.hora,
    required this.esMio,
    this.leido = false,
    this.rutaImagen,
    this.nombreArchivo,
    this.rutaArchivo,
  });

  bool get esImagen => rutaImagen != null && rutaImagen!.isNotEmpty;
  bool get esArchivo => nombreArchivo != null && nombreArchivo!.isNotEmpty;

  Mensaje copiadoComoLeido() {
    return Mensaje(
      texto: texto,
      hora: hora,
      esMio: esMio,
      leido: true,
      rutaImagen: rutaImagen,
      nombreArchivo: nombreArchivo,
      rutaArchivo: rutaArchivo,
    );
  }
}
