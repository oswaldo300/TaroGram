import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:tarogram/data/datos_ejemplo.dart';
import 'package:tarogram/data/perfil_local.dart';
import 'package:tarogram/models/chat.dart';
import 'package:tarogram/models/mensaje.dart';
import 'package:tarogram/models/usuario.dart';
import 'package:tarogram/screens/pantalla_ajustes.dart';
import 'package:tarogram/screens/pantalla_estados.dart';
import 'package:tarogram/screens/pantalla_nuevo_chat.dart';
import 'package:tarogram/screens/pantalla_nuevo_grupo.dart';
import 'package:tarogram/services/chat_service.dart';
import 'package:tarogram/theme/app_theme.dart';
import 'package:tarogram/widgets/burbuja_mensaje.dart';
import 'package:tarogram/widgets/logo_tecgram.dart';
import 'package:tarogram/widgets/menu_opciones.dart';
import 'package:url_launcher/url_launcher.dart';

// Sala de chat en tiempo real con Cloud Firestore (y modo local para
// "Mensajes guardados"). Incluye campo de texto, emojis y clip.
class PantallaChat extends StatefulWidget {
  final Chat chat;
  final Usuario? usuarioActual;

  const PantallaChat({super.key, required this.chat, this.usuarioActual});

  @override
  State<PantallaChat> createState() => _PantallaChatState();
}

class _PantallaChatState extends State<PantallaChat> {
  final _chatService = ChatService();
  final _mensajeController = TextEditingController();
  final _scrollController = ScrollController();
  final _focoMensaje = FocusNode();
  final _picker = ImagePicker();

  Stream<List<Mensaje>>? _mensajesStream;
  Stream<Usuario?>? _contactoStream;
  bool _mostrarEmojis = false;
  bool _marcandoLeidos = false;
  int _ultimoConteoMensajes = 0;

  String get _miUid =>
      FirebaseAuth.instance.currentUser?.uid ?? widget.usuarioActual?.uid ?? '';

  @override
  void initState() {
    super.initState();
    if (!widget.chat.esGuardados) {
      _mensajesStream = _chatService.mensajesDe(widget.chat.id);
      _marcarLeidos();
      if (!widget.chat.esGrupo) {
        final otroUid = widget.chat.contacto.uid.isNotEmpty
            ? widget.chat.contacto.uid
            : widget.chat.participantes.firstWhere(
                (u) => u != _miUid,
                orElse: () => '',
              );
        if (otroUid.isNotEmpty) {
          _contactoStream = _chatService.usuarioStream(otroUid);
        }
      }
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => _bajarAlFinal());
    }
  }

  @override
  void dispose() {
    _mensajeController.dispose();
    _scrollController.dispose();
    _focoMensaje.dispose();
    super.dispose();
  }

  void _bajarAlFinal() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _marcarLeidos() async {
    if (widget.chat.esGuardados || _marcandoLeidos) return;
    final uid = _miUid;
    if (uid.isEmpty) return;

    _marcandoLeidos = true;
    try {
      await _chatService.marcarLeidos(widget.chat.id, uid);
    } catch (_) {
      // Si falla temporalmente (red/reglas), se reintentará al llegar otro mensaje.
    } finally {
      _marcandoLeidos = false;
    }
  }

  Future<void> _enviarTexto(String texto) async {
    final limpio = texto.trim();
    if (limpio.isEmpty) return;

    if (widget.chat.esGuardados) {
      setState(() {
        _mostrarEmojis = false;
        widget.chat.mensajes.add(
          Mensaje(
            remitenteId: _miUid,
            texto: limpio,
            creadoEn: DateTime.now(),
            esMioLocal: true,
            leidoLocal: true,
          ),
        );
      });
      _mensajeController.clear();
      WidgetsBinding.instance.addPostFrameCallback((_) => _bajarAlFinal());
      return;
    }

    setState(() => _mostrarEmojis = false);
    _mensajeController.clear();

    try {
      await _chatService.enviarMensaje(widget.chat.id, _miUid, limpio);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('No se pudo enviar: $e')));
    }
  }

  Future<void> _enviarMensaje() async {
    await _enviarTexto(_mensajeController.text);
  }

  // Copia un archivo a documentos de la app (solo para Mensajes guardados locales)
  Future<String?> _copiarADocumentos(String rutaOrigen, String prefijo) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final nombre = rutaOrigen.split(RegExp(r'[\\/]')).last;
      final destino = File(
        '${dir.path}/${prefijo}_${DateTime.now().millisecondsSinceEpoch}_$nombre',
      );
      await File(rutaOrigen).copy(destino.path);
      return destino.path;
    } catch (_) {
      return null;
    }
  }

  // Envía una foto (cámara o galería) visible en tiempo real en ambos dispositivos.
  // En Mensajes guardados locales conserva el guardado local de foto.
  Future<void> _agregarFoto(ImageSource origen) async {
    final imagen = await _picker.pickImage(
      source: origen,
      maxWidth: 720,
      maxHeight: 720,
      imageQuality: 60,
    );
    if (imagen == null) return;

    if (!widget.chat.esGuardados) {
      try {
        final bytes = await imagen.readAsBytes();
        await _chatService.enviarImagen(widget.chat.id, _miUid, bytes);
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('No se pudo enviar la foto: $e')));
      }
      return;
    }

    final ruta = await PerfilLocal.guardarFoto(imagen, 'chat_');
    if (ruta == null || !mounted) return;
    setState(() {
      widget.chat.mensajes.add(
        Mensaje(
          remitenteId: _miUid,
          texto: '',
          creadoEn: DateTime.now(),
          tipo: 'imagen',
          rutaImagen: ruta,
          esMioLocal: true,
          leidoLocal: true,
        ),
      );
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _bajarAlFinal());
  }

  // En chats de Firestore (Fase 2A), el clip manda texto con el nombre del archivo.
  // En Mensajes guardados locales, conserva el archivo local.
  Future<void> _agregarArchivo() async {
    final archivos = await FilePickerPlatform.instance.pickFiles(
      type: FileType.custom,
      allowedExtensions: const [
        'pdf',
        'doc',
        'docx',
        'xls',
        'xlsx',
        'ppt',
        'pptx',
        'txt',
        'zip',
        'rar',
      ],
    );
    if (archivos.isEmpty) return;
    final archivo = archivos.first;

    if (!widget.chat.esGuardados) {
      await _enviarTexto('📎 Archivo: ${archivo.name}');
      return;
    }

    final rutaOrigen = archivo.path;
    if (rutaOrigen == null) return;
    final ruta = await _copiarADocumentos(rutaOrigen, 'archivo');
    if (ruta == null || !mounted) return;
    setState(() {
      widget.chat.mensajes.add(
        Mensaje(
          remitenteId: _miUid,
          texto: '',
          creadoEn: DateTime.now(),
          tipo: 'archivo',
          nombreArchivo: archivo.name,
          rutaArchivo: ruta,
          esMioLocal: true,
          leidoLocal: true,
        ),
      );
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _bajarAlFinal());
  }

  // Menú del clip: cámara, galería o archivos
  Future<void> _mostrarAdjuntos() async {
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
              title: const Text('Cámara'),
              subtitle: const Text('Tomar una foto'),
              onTap: () => Navigator.pop(context, 'camara'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Galería'),
              subtitle: const Text('Solo imágenes'),
              onTap: () => Navigator.pop(context, 'galeria'),
            ),
            ListTile(
              leading: const Icon(Icons.insert_drive_file),
              title: const Text('Archivos'),
              subtitle: const Text('Documentos: PDF, Word, Excel, ZIP…'),
              onTap: () => Navigator.pop(context, 'archivos'),
            ),
          ],
        ),
      ),
    );

    if (accion == null) return;
    if (accion == 'camara') {
      await _agregarFoto(ImageSource.camera);
    } else if (accion == 'galeria') {
      await _agregarFoto(ImageSource.gallery);
    } else {
      await _agregarArchivo();
    }
  }

  // Guarda una copia del mensaje en "Mensajes guardados"
  void _guardarMensaje(Mensaje mensaje) {
    DatosEjemplo.guardarMensaje(mensaje);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Guardado en Mensajes guardados')),
    );
  }

  // Elimina un mensaje (local en Mensajes guardados o en Firestore para todos)
  Future<void> _confirmarYEliminarMensaje(Mensaje mensaje) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminar mensaje'),
        content: Text(
          widget.chat.esGuardados
              ? '¿Seguro que quieres eliminar esta nota?'
              : '¿Seguro que quieres eliminar este mensaje? Se eliminará para todos en el chat.',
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

    if (confirmar != true) return;

    if (widget.chat.esGuardados) {
      setState(() {
        widget.chat.mensajes.remove(mensaje);
      });
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Mensaje eliminado')));
      return;
    }

    if (mensaje.id.isEmpty) return;

    try {
      await _chatService.eliminarMensaje(widget.chat.id, mensaje.id);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Mensaje eliminado')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('No se pudo eliminar: $e')));
    }
  }

  // Menú contextual al mantener presionado un mensaje
  Future<void> _mostrarOpcionesMensaje(Mensaje mensaje) async {
    final puedeGuardar = !widget.chat.esGuardados;
    final puedeEliminar = widget.chat.esGuardados || mensaje.esMio;
    if (!puedeGuardar && !puedeEliminar) return;

    final accion = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (puedeGuardar)
              ListTile(
                leading: const Icon(Icons.bookmark_add_outlined),
                title: const Text('Guardar en Mensajes guardados'),
                onTap: () => Navigator.pop(sheetContext, 'guardar'),
              ),
            if (puedeEliminar)
              ListTile(
                leading: Icon(Icons.delete_outline, color: Colors.red.shade700),
                title: Text(
                  'Eliminar mensaje',
                  style: TextStyle(color: Colors.red.shade700),
                ),
                onTap: () => Navigator.pop(sheetContext, 'eliminar'),
              ),
          ],
        ),
      ),
    );

    if (accion == 'guardar') {
      _guardarMensaje(mensaje);
    } else if (accion == 'eliminar') {
      await _confirmarYEliminarMensaje(mensaje);
    }
  }

  // Acciones del menú de 3 puntos (mismo menú que la pantalla principal)
  Future<void> _accionMenu(OpcionMenu opcion) async {
    switch (opcion) {
      case OpcionMenu.volver:
        Navigator.pop(context);
      case OpcionMenu.ajustes:
        final usuario = widget.usuarioActual;
        if (usuario == null) return;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PantallaAjustes(usuario: usuario),
          ),
        );
      case OpcionMenu.estados:
        final usuario = widget.usuarioActual;
        if (usuario == null) return;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PantallaEstados(
              miNombre: usuario.nombre,
              misIniciales: usuario.iniciales,
            ),
          ),
        );
      case OpcionMenu.guardados:
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PantallaChat(
              chat: DatosEjemplo.mensajesGuardados,
              usuarioActual: widget.usuarioActual,
            ),
          ),
        );
      case OpcionMenu.nuevoChat:
        final chat = await Navigator.push<Chat>(
          context,
          MaterialPageRoute(builder: (_) => const PantallaNuevoChat()),
        );
        if (chat != null && mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  PantallaChat(chat: chat, usuarioActual: widget.usuarioActual),
            ),
          );
        }
      case OpcionMenu.nuevoGrupo:
        final grupo = await Navigator.push<Chat>(
          context,
          MaterialPageRoute(builder: (_) => const PantallaNuevoGrupo()),
        );
        if (grupo != null && mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => PantallaChat(
                chat: grupo,
                usuarioActual: widget.usuarioActual,
              ),
            ),
          );
        }
    }
  }

  Widget _listaMensajes(List<Mensaje> mensajes) {
    if (mensajes.isEmpty) {
      return const Center(
        child: Text(
          'No hay mensajes todavía. ¡Di hola!',
          style: TextStyle(color: AppTheme.textoGris),
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(vertical: 10),
      itemCount: mensajes.length,
      itemBuilder: (context, index) {
        final mensaje = mensajes[index];
        return BurbujaMensaje(
          mensaje: mensaje,
          onMantenerPresionado: () => _mostrarOpcionesMensaje(mensaje),
        );
      },
    );
  }

  Widget _cuerpoMensajes() {
    if (widget.chat.esGuardados) {
      return _listaMensajes(widget.chat.mensajes);
    }

    return StreamBuilder<List<Mensaje>>(
      stream: _mensajesStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Error al cargar mensajes: ${snapshot.error}',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final mensajes = snapshot.data ?? const <Mensaje>[];

        if (mensajes.length != _ultimoConteoMensajes) {
          _ultimoConteoMensajes = mensajes.length;
          WidgetsBinding.instance.addPostFrameCallback((_) => _bajarAlFinal());
        }

        final uid = _miUid;
        final haySinLeer =
            uid.isNotEmpty &&
            mensajes.any(
              (m) =>
                  m.remitenteId.isNotEmpty &&
                  m.remitenteId != uid &&
                  !m.leidoPor.contains(uid),
            );
        if (haySinLeer) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _marcarLeidos());
        }

        return _listaMensajes(mensajes);
      },
    );
  }

  Uint8List? _decodificarBase64(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return base64Decode(raw);
    } catch (_) {
      return null;
    }
  }

  // Muestra el perfil completo del contacto (portada + foto de perfil + datos)
  void _verPerfilContacto(Usuario contactoInicial) {
    final datos = TemaActual.datos;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => StreamBuilder<Usuario?>(
        stream: _contactoStream,
        initialData: contactoInicial,
        builder: (context, snapshot) {
          final contacto = snapshot.data ?? contactoInicial;
          final bytesPortada = _decodificarBase64(contacto.fotoPortadaBase64);
          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(20),
                  ),
                  child: Container(
                    height: 150,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: datos.primarioOscuro,
                      image: bytesPortada != null
                          ? DecorationImage(
                              image: MemoryImage(bytesPortada),
                              fit: BoxFit.cover,
                            )
                          : null,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  child: Row(
                    children: [
                      AvatarIniciales(
                        iniciales: contacto.iniciales,
                        nombre: contacto.nombre,
                        radio: 34,
                        fotoBase64: contacto.fotoPerfilBase64,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              contacto.nombre,
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (contacto.telefono.isNotEmpty)
                              Text(
                                contacto.telefono,
                                style: const TextStyle(
                                  color: AppTheme.textoGris,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // Abre el marcador del teléfono con el número del contacto.
  Future<void> _llamarContacto(Usuario contacto) async {
    final telefono = contacto.telefono.trim();
    if (telefono.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Este contacto no tiene número de teléfono'),
        ),
      );
      return;
    }
    final limpio = telefono.replaceAll(RegExp(r'[\s\-\(\)]'), '');
    final uri = Uri(scheme: 'tel', path: limpio);
    try {
      final ok = await launchUrl(uri);
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo abrir la app de teléfono')),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo abrir la app de teléfono')),
      );
    }
  }

  Widget _tituloAppBar() {
    Widget construirFila(Usuario contacto) {
      final fila = Row(
        children: [
          widget.chat.esGuardados
              ? const CircleAvatar(
                  radius: 20,
                  backgroundColor: Colors.white24,
                  child: Icon(Icons.bookmark, color: Colors.white),
                )
              : widget.chat.esGrupo
              ? const CircleAvatar(
                  radius: 20,
                  backgroundColor: Colors.white24,
                  child: Icon(Icons.group, color: Colors.white),
                )
              : AvatarIniciales(
                  iniciales: contacto.iniciales,
                  nombre: contacto.nombre,
                  radio: 20,
                  fotoBase64: contacto.fotoPerfilBase64,
                ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  contacto.nombre,
                  style: const TextStyle(fontSize: 17),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  widget.chat.esGuardados ? 'Tus notas' : 'en línea',
                  style: const TextStyle(fontSize: 12, color: Colors.white70),
                ),
              ],
            ),
          ),
        ],
      );

      if (widget.chat.esGuardados || widget.chat.esGrupo) return fila;
      return GestureDetector(
        onTap: () => _verPerfilContacto(contacto),
        child: fila,
      );
    }

    if (_contactoStream == null) {
      return construirFila(widget.chat.contacto);
    }

    return StreamBuilder<Usuario?>(
      stream: _contactoStream,
      initialData: widget.chat.contacto,
      builder: (context, snapshot) {
        return construirFila(snapshot.data ?? widget.chat.contacto);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final datos = TemaActual.datos;
    return Scaffold(
      backgroundColor: datos.fondoChat,
      appBar: AppBar(
        titleSpacing: 0,
        title: _tituloAppBar(),
        actions: [
          if (!widget.chat.esGuardados && !widget.chat.esGrupo)
            StreamBuilder<Usuario?>(
              stream: _contactoStream,
              initialData: widget.chat.contacto,
              builder: (context, snapshot) {
                final contacto = snapshot.data ?? widget.chat.contacto;
                return IconButton(
                  icon: const Icon(Icons.call),
                  onPressed: () => _llamarContacto(contacto),
                );
              },
            ),
          MenuOpciones(onSeleccion: _accionMenu, mostrarVolver: true),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(child: _cuerpoMensajes()),
            _campoMensaje(),
            if (_mostrarEmojis)
              SizedBox(
                height: 256,
                child: EmojiPicker(
                  textEditingController: _mensajeController,
                  config: const Config(height: 256),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // Campo para escribir + emojis + clip + botón de enviar
  Widget _campoMensaje() {
    final datos = TemaActual.datos;
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Row(
        children: [
          IconButton(
            icon: Icon(
              _mostrarEmojis ? Icons.keyboard : Icons.emoji_emotions_outlined,
            ),
            color: AppTheme.textoGris,
            onPressed: () {
              setState(() => _mostrarEmojis = !_mostrarEmojis);
              if (_mostrarEmojis) {
                _focoMensaje.unfocus();
              } else {
                _focoMensaje.requestFocus();
              }
            },
          ),
          Expanded(
            child: TextField(
              controller: _mensajeController,
              focusNode: _focoMensaje,
              decoration: const InputDecoration(
                hintText: 'Mensaje',
                border: InputBorder.none,
              ),
              textCapitalization: TextCapitalization.sentences,
              onTap: () {
                if (_mostrarEmojis) {
                  setState(() => _mostrarEmojis = false);
                }
              },
              onSubmitted: (_) => _enviarMensaje(),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.attach_file),
            color: AppTheme.textoGris,
            onPressed: _mostrarAdjuntos,
          ),
          Container(
            decoration: BoxDecoration(
              color: datos.primario,
              shape: BoxShape.circle,
            ),
            child: IconButton(
              icon: const Icon(Icons.send),
              color: Colors.white,
              onPressed: _enviarMensaje,
            ),
          ),
        ],
      ),
    );
  }
}
