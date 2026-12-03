import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:tarogram/data/perfil_local.dart';
import 'package:tarogram/models/estado.dart';
import 'package:tarogram/models/usuario.dart';
import 'package:tarogram/services/chat_service.dart';
import 'package:tarogram/services/estado_service.dart';
import 'package:tarogram/theme/app_theme.dart';
import 'package:tarogram/widgets/logo_tecgram.dart';

// Estados en tiempo real con Cloud Firestore: publicar texto/foto,
// ver los estados de otros usuarios y eliminar los propios.
class PantallaEstados extends StatefulWidget {
  final String miNombre;
  final String misIniciales;

  const PantallaEstados({
    super.key,
    required this.miNombre,
    required this.misIniciales,
  });

  @override
  State<PantallaEstados> createState() => _PantallaEstadosState();
}

class _PantallaEstadosState extends State<PantallaEstados> {
  final _estadoService = EstadoService();
  final _chatService = ChatService();
  final Map<String, Stream<Usuario?>> _streamsUsuarios = {};
  late final Stream<List<Estado>> _estadosStream;
  bool _publicando = false;

  @override
  void initState() {
    super.initState();
    _estadosStream = _estadoService.estadosStream();
  }

  Stream<Usuario?> _streamUsuario(String uid) {
    return _streamsUsuarios.putIfAbsent(
      uid,
      () => _chatService.usuarioStream(uid),
    );
  }

  String _inicialesDe(String nombre) {
    final partes = nombre
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (partes.isEmpty) return '?';
    return partes.map((p) => p[0].toUpperCase()).take(2).join();
  }

  Future<void> _publicar(String texto, Uint8List? bytesImagen) async {
    setState(() => _publicando = true);
    try {
      await _estadoService.publicarEstado(
        autor: widget.miNombre,
        texto: texto,
        bytesImagen: bytesImagen,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo publicar el estado: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _publicando = false);
      }
    }
  }

  Future<bool> _confirmarYEliminar(Estado estado) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminar estado'),
        content: const Text(
          '¿Seguro que quieres eliminar este estado? También dejará de verse en otros dispositivos.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red.shade700),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmar != true) return false;

    try {
      await _estadoService.eliminarEstado(estado.id);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Estado eliminado')));
      }
      return true;
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo eliminar el estado: $e')),
        );
      }
      return false;
    }
  }

  // Hoja para escribir un estado nuevo, con texto y foto opcional
  Future<void> _hojaNuevoEstado() async {
    final resultado = await showModalBottomSheet<({String texto, Uint8List? bytes})>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) => const _HojaNuevoEstado(),
    );

    if (resultado == null) return;
    if (resultado.texto.isEmpty && resultado.bytes == null) return;
    await _publicar(resultado.texto, resultado.bytes);
  }

  void _verEstado(Estado estado, {String? fotoAutorBase64}) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _VisorEstado(
          estado: estado,
          fotoAutorBase64: fotoAutorBase64,
          onEliminar: estado.esMio ? () => _confirmarYEliminar(estado) : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final datos = TemaActual.datos;
    return Scaffold(
      appBar: AppBar(title: const Text('Estados')),
      body: Column(
        children: [
          if (_publicando) const LinearProgressIndicator(),
          Expanded(
            child: StreamBuilder<List<Estado>>(
              stream: _estadosStream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Error al cargar estados: ${snapshot.error}',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }

                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final todos = snapshot.data ?? const <Estado>[];
                final mios = todos.where((e) => e.esMio).toList();
                final otros = todos.where((e) => !e.esMio).toList();

                return ListView(
                  children: [
                    _miEstado(datos, mios.length),
                    const Divider(),
                    if (mios.isNotEmpty) ...[
                      const Padding(
                        padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                        child: Text(
                          'Mis estados',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      ...mios.map((e) => _renglonEstado(e)),
                      const Divider(),
                    ],
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                      child: Text(
                        'Recientes',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    if (otros.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(
                          child: Text(
                            'No hay estados de otros usuarios todavía.',
                            style: TextStyle(color: AppTheme.textoGris),
                          ),
                        ),
                      )
                    else
                      ...otros.map((e) => _renglonEstado(e)),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // Mi estado: avatar + botón para publicar uno nuevo
  Widget _miEstado(DatosTema datos, int cantidadMios) {
    return ListTile(
      leading: ListenableBuilder(
        listenable: Listenable.merge([
          PerfilLocal.fotoPerfilBase64,
          PerfilLocal.fotoPerfil,
        ]),
        builder: (context, _) {
          return Stack(
            children: [
              AvatarIniciales(
                iniciales: widget.misIniciales,
                nombre: widget.miNombre,
                radio: 26,
                fotoBase64: PerfilLocal.fotoPerfilBase64.value,
                rutaFoto: PerfilLocal.fotoPerfil.value,
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: datos.primario,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  child: const Icon(Icons.add, color: Colors.white, size: 14),
                ),
              ),
            ],
          );
        },
      ),
      title: const Text(
        'Mi estado',
        style: TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        cantidadMios == 0
            ? 'Toca para agregar un estado'
            : '$cantidadMios ${cantidadMios == 1 ? 'estado' : 'estados'} publicados',
      ),
      onTap: _publicando ? null : _hojaNuevoEstado,
    );
  }

  Widget _renglonEstado(Estado estado) {
    final subtitulo = estado.texto.isNotEmpty
        ? (estado.tieneFoto ? '📷 ${estado.texto}' : estado.texto)
        : '📷 Foto';

    Widget construirTile(String? fotoBase64) {
      return ListTile(
        leading: AvatarIniciales(
          iniciales: _inicialesDe(estado.autor),
          nombre: estado.autor,
          fotoBase64: fotoBase64,
          rutaFoto: estado.esMio ? PerfilLocal.fotoPerfil.value : null,
        ),
        title: Text(
          estado.autor,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(subtitulo, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              estado.hace,
              style: const TextStyle(color: AppTheme.textoGris, fontSize: 12),
            ),
            if (estado.esMio)
              IconButton(
                icon: Icon(Icons.delete_outline, color: Colors.red.shade700),
                tooltip: 'Eliminar estado',
                onPressed: () => _confirmarYEliminar(estado),
              ),
          ],
        ),
        onTap: () => _verEstado(estado, fotoAutorBase64: fotoBase64),
      );
    }

    if (estado.autorUid.isEmpty) {
      return construirTile(null);
    }

    return StreamBuilder<Usuario?>(
      stream: _streamUsuario(estado.autorUid),
      initialData: _chatService.usuarioEnCache(estado.autorUid),
      builder: (context, snapshot) {
        return construirTile(snapshot.data?.fotoPerfilBase64);
      },
    );
  }
}

// Hoja inferior con su propio ciclo de vida para el TextEditingController,
// evitando disponerlo antes de que termine la animación de cierre del modal.
class _HojaNuevoEstado extends StatefulWidget {
  const _HojaNuevoEstado();

  @override
  State<_HojaNuevoEstado> createState() => _HojaNuevoEstadoState();
}

class _HojaNuevoEstadoState extends State<_HojaNuevoEstado> {
  final _textoController = TextEditingController();
  final _picker = ImagePicker();
  Uint8List? _bytesImagen;

  @override
  void dispose() {
    _textoController.dispose();
    super.dispose();
  }

  Future<void> _elegirFoto(ImageSource origen) async {
    final img = await _picker.pickImage(
      source: origen,
      maxWidth: 720,
      maxHeight: 720,
      imageQuality: 60,
    );
    if (img == null) return;
    final bytes = await img.readAsBytes();
    if (!mounted) return;
    setState(() => _bytesImagen = bytes);
  }

  void _confirmar() {
    FocusScope.of(context).unfocus();
    Navigator.pop(
      context,
      (texto: _textoController.text.trim(), bytes: _bytesImagen),
    );
  }

  @override
  Widget build(BuildContext context) {
    final foto = _bytesImagen;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Nuevo estado',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _textoController,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: '¿Qué estás pensando?',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            if (foto != null)
              Stack(
                alignment: Alignment.topRight,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.memory(
                      foto,
                      height: 150,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    style: IconButton.styleFrom(backgroundColor: Colors.black54),
                    onPressed: () => setState(() => _bytesImagen = null),
                  ),
                ],
              ),
            Row(
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.photo_camera),
                  label: const Text('Cámara'),
                  onPressed: () => _elegirFoto(ImageSource.camera),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.photo_library),
                  label: const Text('Galería'),
                  onPressed: () => _elegirFoto(ImageSource.gallery),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: _confirmar,
                  child: const Text('Publicar'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// Visor de un estado a pantalla completa: foto y/o texto, con botón para eliminar si es mío.
class _VisorEstado extends StatelessWidget {
  final Estado estado;
  final String? fotoAutorBase64;
  final Future<bool> Function()? onEliminar;

  const _VisorEstado({
    required this.estado,
    this.fotoAutorBase64,
    this.onEliminar,
  });

  String _inicialesDe(String nombre) {
    final partes = nombre
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (partes.isEmpty) return '?';
    return partes.map((p) => p[0].toUpperCase()).take(2).join();
  }

  Widget? _construirFoto() {
    if (estado.imagenBase64 != null && estado.imagenBase64!.isNotEmpty) {
      try {
        final bytes = base64Decode(estado.imagenBase64!);
        return Image.memory(
          bytes,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => const Icon(
            Icons.broken_image,
            color: Colors.white54,
            size: 60,
          ),
        );
      } catch (_) {
        return const Icon(Icons.broken_image, color: Colors.white54, size: 60);
      }
    }

    if (estado.rutaFoto != null && estado.rutaFoto!.isNotEmpty) {
      return Image.file(
        File(estado.rutaFoto!),
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => const Icon(
          Icons.broken_image,
          color: Colors.white54,
          size: 60,
        ),
      );
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    final fotoWidget = _construirFoto();
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Row(
          children: [
            AvatarIniciales(
              iniciales: _inicialesDe(estado.autor),
              nombre: estado.autor,
              radio: 18,
              fotoBase64: fotoAutorBase64,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(estado.autor, style: const TextStyle(fontSize: 15)),
                  Text(
                    estado.hace,
                    style: const TextStyle(fontSize: 12, color: Colors.white70),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (onEliminar != null)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
              tooltip: 'Eliminar estado',
              onPressed: () async {
                final eliminado = await onEliminar!();
                if (eliminado && context.mounted) {
                  Navigator.pop(context);
                }
              },
            ),
        ],
      ),
      body: GestureDetector(
        onTap: () => Navigator.pop(context),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (fotoWidget != null)
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: fotoWidget,
                    ),
                  ),
                ),
              if (estado.texto.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    estado.texto,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              Text(
                'Toca para cerrar',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.6)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
