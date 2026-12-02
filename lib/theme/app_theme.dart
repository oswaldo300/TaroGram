import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Temas disponibles en la app.
enum TemaApp {
  tarogram('TaroGram', 'Morado taro'),
  telegram('Telegram', 'Azul clásico'),
  whatsapp('WhatsApp', 'Verde');

  final String nombre;
  final String descripcion;

  const TemaApp(this.nombre, this.descripcion);
}

// Colores de un tema.
class DatosTema {
  final Color primario;
  final Color primarioClaro;
  final Color primarioOscuro;
  final Color fondoApp;
  final Color fondoChat;
  final Color burbujaMia;
  final Color burbujaOtro;

  const DatosTema({
    required this.primario,
    required this.primarioClaro,
    required this.primarioOscuro,
    required this.fondoApp,
    required this.fondoChat,
    required this.burbujaMia,
    required this.burbujaOtro,
  });

  ThemeData get themeData {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primario,
        primary: primario,
        surface: fondoApp,
      ),
      scaffoldBackgroundColor: fondoApp,
      drawerTheme: const DrawerThemeData(backgroundColor: Colors.white),
      appBarTheme: AppBarTheme(
        backgroundColor: primario,
        foregroundColor: Colors.white,
        centerTitle: false,
        elevation: 2,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primario,
        foregroundColor: Colors.white,
      ),
    );
  }
}

// Definición de los 3 temas.
class AppTheme {
  AppTheme._();

  // Azul genuino del ITM (se deja intacto, no es color de tema).
  static const Color azulTec = Color(0xFF003B71);

  // Gris neutro para textos secundarios (igual en los 3 temas).
  static const Color textoGris = Color(0xFF707579);

  static const Map<TemaApp, DatosTema> temas = {
    TemaApp.tarogram: DatosTema(
      primario: Color.fromARGB(255, 142, 34, 209),
      primarioClaro: Color(0xFFB56CE6),
      primarioOscuro: Color(0xFF5A1187),
      fondoApp: Color(0xFFF6F0FA),
      fondoChat: Color(0xFFEDE4F5),
      burbujaMia: Color(0xFFE3CCF5),
      burbujaOtro: Color(0xFFFFFFFF),
    ),
    TemaApp.telegram: DatosTema(
      primario: Color(0xFF229ED9),
      primarioClaro: Color(0xFF64B5EF),
      primarioOscuro: Color(0xFF0077B5),
      fondoApp: Color(0xFFFFFFFF),
      fondoChat: Color(0xFFE6EBEE),
      burbujaMia: Color(0xFFEFFDDE),
      burbujaOtro: Color(0xFFFFFFFF),
    ),
    TemaApp.whatsapp: DatosTema(
      primario: Color(0xFF128C7E),
      primarioClaro: Color(0xFF25D366),
      primarioOscuro: Color(0xFF075E54),
      fondoApp: Color(0xFFF0F2F5),
      fondoChat: Color(0xFFEFEAE2),
      burbujaMia: Color(0xFFD9FDD3),
      burbujaOtro: Color(0xFFFFFFFF),
    ),
  };

  static DatosTema de(TemaApp tema) => temas[tema]!;
}

// Tema activo de la app: se guarda en SharedPreferences para que
// sobreviva al reiniciar. Cualquier cambio notifica y reconstruye el
// MaterialApp completo.
class TemaActual {
  TemaActual._();

  static const String _clave = 'tema_app';

  static final ValueNotifier<TemaApp> notifier =
      ValueNotifier<TemaApp>(TemaApp.tarogram);

  static TemaApp get tema => notifier.value;

  static DatosTema get datos => AppTheme.de(notifier.value);

  static Future<void> cargar() async {
    final prefs = await SharedPreferences.getInstance();
    final nombre = prefs.getString(_clave);
    if (nombre == null) return;
    for (final t in TemaApp.values) {
      if (t.name == nombre) {
        notifier.value = t;
        return;
      }
    }
  }

  static Future<void> cambiar(TemaApp tema) async {
    if (notifier.value == tema) return;
    notifier.value = tema;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_clave, tema.name);
  }
}
