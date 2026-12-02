import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Foto de perfil y portada del usuario, guardadas en local.
// Se copian al directorio de documentos de la app para que no se borren
// con la caché, y solo se guarda la ruta en SharedPreferences.
class PerfilLocal {
  PerfilLocal._();

  static const String _claveFoto = 'foto_perfil_ruta';
  static const String _clavePortada = 'foto_portada_ruta';

  static final ValueNotifier<String?> fotoPerfil =
      ValueNotifier<String?>(null);
  static final ValueNotifier<String?> fotoPortada =
      ValueNotifier<String?>(null);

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

  // Copia la imagen elegida a documentos y guarda su ruta.
  static Future<String?> guardarFoto(XFile imagen, String nombre) async {
    final dir = await getApplicationDocumentsDirectory();
    final destino = File(
      '${dir.path}/$nombre${DateTime.now().millisecondsSinceEpoch}.jpg',
    );
    await File(imagen.path).copy(destino.path);
    return destino.path;
  }

  static Future<void> ponerFotoPerfil(String ruta) async {
    fotoPerfil.value = ruta;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_claveFoto, ruta);
  }

  static Future<void> ponerFotoPortada(String ruta) async {
    fotoPortada.value = ruta;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_clavePortada, ruta);
  }

  static Future<void> quitarFotoPerfil() async {
    fotoPerfil.value = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_claveFoto);
  }

  static Future<void> quitarFotoPortada() async {
    fotoPortada.value = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_clavePortada);
  }
}
