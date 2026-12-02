import 'package:shared_preferences/shared_preferences.dart';
import 'package:tarogram/models/estado.dart';

// Estados locales: los de ejemplo + los que publica el usuario.
// Los propios se guardan en SharedPreferences como JSON.
class EstadosLocal {
  EstadosLocal._();

  static const String _clave = 'mis_estados';

  // Estados de ejemplo de otros contactos
  static List<Estado> get ejemplos {
    final ahora = DateTime.now();
    return [
      Estado(
        id: 'e1',
        autor: 'Ana Pérez',
        texto: '¡Por fin terminé el proyecto! 🎉',
        fecha: ahora.subtract(const Duration(minutes: 25)),
      ),
      Estado(
        id: 'e2',
        autor: 'Luis Tec',
        texto: 'Alguien para estudiar en la biblioteca?',
        fecha: ahora.subtract(const Duration(hours: 2)),
      ),
      Estado(
        id: 'e3',
        autor: 'Profe Carlos',
        texto: 'Recuerden entregar el viernes 📚',
        fecha: ahora.subtract(const Duration(hours: 5)),
      ),
      Estado(
        id: 'e4',
        autor: 'Mamá',
        texto: 'Ya hice tamales, vengan a comer ❤️',
        fecha: ahora.subtract(const Duration(hours: 8)),
      ),
    ];
  }

  static Future<List<Estado>> cargarMios() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_clave);
    if (raw == null || raw.isEmpty) return [];
    try {
      return Estado.listaFromJson(raw);
    } catch (_) {
      return [];
    }
  }

  static Future<void> guardarMios(List<Estado> estados) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_clave, Estado.listaToJson(estados));
  }
}
