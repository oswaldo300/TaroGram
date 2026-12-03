import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

// Logo oficial de TaroGram: el taro morado con avión de papel
// (assets/images/logo_tarogram.png), con bordes redondeados.
// El logo oficial del ITM no se incluye: ver assets/images/README.md
class LogoTecGram extends StatelessWidget {
  final double tamano;

  const LogoTecGram({super.key, this.tamano = 72});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(tamano * 0.28),
      child: Image.asset(
        'assets/images/logo_tarogram.png',
        width: tamano,
        height: tamano,
        fit: BoxFit.cover,
      ),
    );
  }
}

// Avatar redondo con las iniciales del contacto, color según su nombre
// (así cada chat tiene su color sin necesidad de fotos).
// Soporta foto en base64 (Firestore) o rutaFoto local; si falla, caen las iniciales.
class AvatarIniciales extends StatelessWidget {
  final String iniciales;
  final String nombre;
  final double radio;
  final String? rutaFoto;
  final String? fotoBase64;

  const AvatarIniciales({
    super.key,
    required this.iniciales,
    required this.nombre,
    this.radio = 26,
    this.rutaFoto,
    this.fotoBase64,
  });

  // Color fijo a partir del nombre, para que no cambie entre pantallas
  Color get _color {
    const colores = [
      Color(0xFF5B8DEF),
      Color(0xFF8E44AD),
      Color(0xFF27AE60),
      Color(0xFFE67E22),
      Color(0xFF16A085),
      Color(0xFFC0392B),
    ];
    var suma = 0;
    for (final c in nombre.codeUnits) {
      suma += c;
    }
    return colores[suma % colores.length];
  }

  Uint8List? _decodificarBase64() {
    if (fotoBase64 == null || fotoBase64!.isEmpty) return null;
    try {
      return base64Decode(fotoBase64!);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _decodificarBase64();
    if (bytes != null) {
      return ClipOval(
        child: Image.memory(
          bytes,
          width: radio * 2,
          height: radio * 2,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => _avatarIniciales(),
        ),
      );
    }

    if (rutaFoto != null && rutaFoto!.isNotEmpty) {
      return ClipOval(
        child: Image.file(
          File(rutaFoto!),
          width: radio * 2,
          height: radio * 2,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _avatarIniciales(),
        ),
      );
    }

    return _avatarIniciales();
  }

  Widget _avatarIniciales() {
    return CircleAvatar(
      radius: radio,
      backgroundColor: _color,
      child: Text(
        iniciales,
        style: TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
          fontSize: radio * 0.7,
        ),
      ),
    );
  }
}
