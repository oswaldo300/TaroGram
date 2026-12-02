import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:tarogram/data/perfil_local.dart';
import 'package:tarogram/models/usuario.dart';
import 'package:tarogram/theme/app_theme.dart';
import 'package:tarogram/widgets/logo_tecgram.dart';

// Ajustes: foto de perfil, foto de portada y cambio de tema.
// Todo es local y se guarda en SharedPreferences.
class PantallaAjustes extends StatefulWidget {
  final Usuario usuario;

  const PantallaAjustes({super.key, required this.usuario});

  @override
  State<PantallaAjustes> createState() => _PantallaAjustesState();
}

class _PantallaAjustesState extends State<PantallaAjustes> {
  final _picker = ImagePicker();

  // Hoja para elegir de dónde sale la foto: cámara, galería o quitarla.
  Future<void> _elegirFoto({required bool esPortada}) async {
    final accion = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Tomar foto'),
              onTap: () => Navigator.pop(context, 'camara'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Elegir de la galería'),
              onTap: () => Navigator.pop(context, 'galeria'),
            ),
            if (!esPortada)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text('Quitar foto'),
                onTap: () => Navigator.pop(context, 'quitar'),
              ),
          ],
        ),
      ),
    );

    if (accion == null) return;

    if (accion == 'quitar') {
      await PerfilLocal.quitarFotoPerfil();
      return;
    }

    final origen =
        accion == 'camara' ? ImageSource.camera : ImageSource.gallery;
    final imagen = await _picker.pickImage(
      source: origen,
      maxWidth: 1024,
      imageQuality: 85,
    );
    if (imagen == null) return;

    final ruta = await PerfilLocal.guardarFoto(
      imagen,
      esPortada ? 'portada_' : 'perfil_',
    );
    if (ruta == null) return;
    if (esPortada) {
      await PerfilLocal.ponerFotoPortada(ruta);
    } else {
      await PerfilLocal.ponerFotoPerfil(ruta);
    }
  }

  @override
  Widget build(BuildContext context) {
    final datos = TemaActual.datos;
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: ListView(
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
            subtitle: Text('Proyecto final, Instituto Tecnológico de Mérida'),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  // Portada: foto ancha arriba; tocarla la cambia
  Widget _portada(DatosTema datos) {
    return ValueListenableBuilder<String?>(
      valueListenable: PerfilLocal.fotoPortada,
      builder: (context, ruta, _) {
        return GestureDetector(
          onTap: () => _elegirFoto(esPortada: true),
          child: Container(
            height: 150,
            width: double.infinity,
            decoration: BoxDecoration(
              color: datos.primarioOscuro,
              image: ruta != null
                  ? DecorationImage(
                      image: FileImage(File(ruta)),
                      fit: BoxFit.cover,
                    )
                  : null,
            ),
            child: ruta == null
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
          ValueListenableBuilder<String?>(
            valueListenable: PerfilLocal.fotoPerfil,
            builder: (context, ruta, _) {
              return GestureDetector(
                onTap: () => _elegirFoto(esPortada: false),
                child: Stack(
                  children: [
                    AvatarIniciales(
                      iniciales: widget.usuario.iniciales,
                      nombre: widget.usuario.nombre,
                      radio: 34,
                      rutaFoto: ruta,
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
