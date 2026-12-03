import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:tarogram/data/perfil_local.dart';
import 'package:tarogram/models/usuario.dart';
import 'package:tarogram/theme/app_theme.dart';
import 'package:tarogram/widgets/logo_tecgram.dart';

// Ajustes: foto de perfil, foto de portada (sincronizadas en tiempo real con
// Firestore) y cambio de tema.
class PantallaAjustes extends StatefulWidget {
  final Usuario usuario;

  const PantallaAjustes({super.key, required this.usuario});

  @override
  State<PantallaAjustes> createState() => _PantallaAjustesState();
}

class _PantallaAjustesState extends State<PantallaAjustes> {
  final _picker = ImagePicker();
  bool _guardandoFoto = false;

  Uint8List? _decodificarBase64(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return base64Decode(raw);
    } catch (_) {
      return null;
    }
  }

  // Hoja para elegir de dónde sale la foto: cámara, galería o quitarla.
  Future<void> _elegirFoto({required bool esPortada}) async {
    if (_guardandoFoto) return;

    final accion = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Tomar foto'),
              onTap: () => Navigator.pop(sheetContext, 'camara'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Elegir de la galería'),
              onTap: () => Navigator.pop(sheetContext, 'galeria'),
            ),
            ListTile(
              leading: Icon(Icons.delete_outline, color: Colors.red.shade700),
              title: Text(
                esPortada ? 'Quitar portada' : 'Quitar foto de perfil',
                style: TextStyle(color: Colors.red.shade700),
              ),
              onTap: () => Navigator.pop(sheetContext, 'quitar'),
            ),
          ],
        ),
      ),
    );

    if (accion == null) return;

    if (accion == 'quitar') {
      setState(() => _guardandoFoto = true);
      try {
        if (esPortada) {
          await PerfilLocal.quitarFotoPortada();
        } else {
          await PerfilLocal.quitarFotoPerfil();
        }
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                esPortada
                    ? 'Foto de portada eliminada'
                    : 'Foto de perfil eliminada',
              ),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('No se pudo quitar la foto: $e')),
          );
        }
      } finally {
        if (mounted) setState(() => _guardandoFoto = false);
      }
      return;
    }

    final origen = accion == 'camara'
        ? ImageSource.camera
        : ImageSource.gallery;
    final imagen = await _picker.pickImage(
      source: origen,
      maxWidth: esPortada ? 720 : 400,
      maxHeight: esPortada ? 480 : 400,
      imageQuality: 60,
    );
    if (imagen == null) return;

    setState(() => _guardandoFoto = true);
    try {
      final bytes = await imagen.readAsBytes();
      final ruta = await PerfilLocal.guardarFoto(
        imagen,
        esPortada ? 'portada_' : 'perfil_',
      );
      if (ruta == null) return;
      if (esPortada) {
        await PerfilLocal.ponerFotoPortada(ruta, bytes: bytes);
      } else {
        await PerfilLocal.ponerFotoPerfil(ruta, bytes: bytes);
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              esPortada
                  ? 'Foto de portada actualizada'
                  : 'Foto de perfil actualizada',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo actualizar la foto: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _guardandoFoto = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final datos = TemaActual.datos;
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: Column(
        children: [
          if (_guardandoFoto) const LinearProgressIndicator(),
          Expanded(
            child: ListView(
              children: [
                _portada(datos),
                _perfil(datos),
                const SizedBox(height: 8),
                _seccion('Tema'),
                ...TemaApp.values.map((tema) => _opcionTema(tema)),
                const SizedBox(height: 8),
                _seccion('Cuenta'),
                ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: Text(widget.usuario.nombre),
                  subtitle: const Text('Nombre'),
                ),
                ListTile(
                  leading: const Icon(Icons.phone_outlined),
                  title: Text(
                    widget.usuario.telefono.isEmpty
                        ? 'Sin teléfono'
                        : widget.usuario.telefono,
                  ),
                  subtitle: const Text('Teléfono'),
                ),
                const SizedBox(height: 8),
                _seccion('Acerca de'),
                const ListTile(
                  leading: Icon(Icons.info_outline),
                  title: Text('TaroGram v1.0.0'),
                  subtitle: Text(
                    'Proyecto final, Instituto Tecnológico de Mérida',
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Portada: foto ancha arriba; tocarla la cambia
  Widget _portada(DatosTema datos) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        PerfilLocal.fotoPortadaBase64,
        PerfilLocal.fotoPortada,
      ]),
      builder: (context, _) {
        final bytes = _decodificarBase64(PerfilLocal.fotoPortadaBase64.value);
        final ruta = PerfilLocal.fotoPortada.value;
        final ImageProvider? imagenPortada = bytes != null
            ? MemoryImage(bytes)
            : (ruta != null && ruta.isNotEmpty ? FileImage(File(ruta)) : null);

        return GestureDetector(
          onTap: () => _elegirFoto(esPortada: true),
          child: Container(
            height: 150,
            width: double.infinity,
            decoration: BoxDecoration(
              color: datos.primarioOscuro,
              image: imagenPortada != null
                  ? DecorationImage(image: imagenPortada, fit: BoxFit.cover)
                  : null,
            ),
            child: imagenPortada == null
                ? const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.add_a_photo,
                          color: Colors.white70,
                          size: 30,
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Toca para agregar una portada',
                          style: TextStyle(color: Colors.white70),
                        ),
                      ],
                    ),
                  )
                : Align(
                    alignment: Alignment.bottomRight,
                    child: Container(
                      margin: const EdgeInsets.all(8),
                      padding: const EdgeInsets.all(6),
                      decoration: const BoxDecoration(
                        color: Colors.black54,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.edit,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                  ),
          ),
        );
      },
    );
  }

  // Foto de perfil + nombre + teléfono; tocar el avatar la cambia
  Widget _perfil(DatosTema datos) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(
        children: [
          ListenableBuilder(
            listenable: Listenable.merge([
              PerfilLocal.fotoPerfilBase64,
              PerfilLocal.fotoPerfil,
            ]),
            builder: (context, _) {
              return GestureDetector(
                onTap: () => _elegirFoto(esPortada: false),
                child: Stack(
                  children: [
                    AvatarIniciales(
                      iniciales: widget.usuario.iniciales,
                      nombre: widget.usuario.nombre,
                      radio: 34,
                      fotoBase64: PerfilLocal.fotoPerfilBase64.value,
                      rutaFoto: PerfilLocal.fotoPerfil.value,
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: datos.primario,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(
                          Icons.camera_alt,
                          color: Colors.white,
                          size: 14,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.usuario.nombre,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  widget.usuario.telefono.isEmpty
                      ? 'Sin teléfono'
                      : widget.usuario.telefono,
                  style: const TextStyle(color: AppTheme.textoGris),
                ),
                const Text(
                  'Toca la foto para cambiarla',
                  style: TextStyle(color: AppTheme.textoGris, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _seccion(String titulo) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      child: Text(
        titulo,
        style: TextStyle(
          color: TemaActual.datos.primario,
          fontWeight: FontWeight.bold,
          fontSize: 14,
        ),
      ),
    );
  }

  // Una opción de tema con su color y su descripción
  Widget _opcionTema(TemaApp tema) {
    final datosTema = AppTheme.de(tema);
    return ValueListenableBuilder<TemaApp>(
      valueListenable: TemaActual.notifier,
      builder: (context, _, __) {
        final seleccionado = TemaActual.tema == tema;
        return ListTile(
          leading: CircleAvatar(
            backgroundColor: datosTema.primario,
            radius: 18,
            child: seleccionado
                ? const Icon(Icons.check, color: Colors.white, size: 18)
                : null,
          ),
          title: Text(tema.nombre),
          subtitle: Text(tema.descripcion),
          trailing: seleccionado
              ? Icon(Icons.check_circle, color: datosTema.primario)
              : null,
          onTap: () => TemaActual.cambiar(tema),
        );
      },
    );
  }
}
