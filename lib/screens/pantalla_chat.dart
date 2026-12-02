import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:file_picker/file_picker.dart';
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
import 'package:tarogram/theme/app_theme.dart';
import 'package:tarogram/widgets/burbuja_mensaje.dart';
import 'package:tarogram/widgets/logo_tecgram.dart';
import 'package:tarogram/widgets/menu_opciones.dart';

// Sala de chat individual: burbujas de mensajes, campo de texto y botón
// de enviar. Al mandar un mensaje se agrega con setState y el contacto
// contesta solo después de un momento (respuesta simulada).
// El clip adjunta foto (cámara/galería) o archivo, y el botón de emojis
// abre el selector. En "Mensajes guardados" no hay respuestas simuladas.
class PantallaChat extends StatefulWidget {
  final Chat chat;
  final Usuario? usuarioActual;
  final List<Chat> chatsExistentes;

  const PantallaChat({
    super.key,
    required this.chat,
    this.usuarioActual,
    this.chatsExistentes = const [],
  });

  @override
  State<PantallaChat> createState() => _PantallaChatState();
}

class _PantallaChatState extends State<PantallaChat> {
  final _mensajeController = TextEditingController();
  final _scrollController = ScrollController();
  final _focoMensaje = FocusNode();
  final _random = Random();
  final _picker = ImagePicker();

  late List<Mensaje> _mensajes;
  bool _escribiendo = false; // muestra el "escribiendo..." del contacto
  bool _mostrarEmojis = false;
  Timer? _timerRespuesta;

  @override
  void initState() {
    super.initState();
    // Se usa la lista original del chat (no una copia): así los mensajes
    // que se mandan aquí aparecen también en la bandeja al regresar.
    _mensajes = widget.chat.mensajes;
    // Baja hasta el último mensaje cuando se abre la sala
    WidgetsBinding.instance.addPostFrameCallback((_) => _bajarAlFinal());
  }

  @override
  void dispose() {
    _mensajeController.dispose();
    _scrollController.dispose();
    _focoMensaje.dispose();
    _timerRespuesta?.cancel();
    super.dispose();
  }

  void _bajarAlFinal() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  // La respuesta simulada del contacto (1.5 s después). No aplica en
  // "Mensajes guardados": ahí solo se guardan notas.
  void _responderSimulado() {
    if (widget.chat.esGuardados) return;
    setState(() => _escribiendo = true);
    _timerRespuesta?.cancel();
    _timerRespuesta = Timer(const Duration(milliseconds: 1500), () {
      if (!mounted) return;
      final respuesta = DatosEjemplo
          .respuestas[_random.nextInt(DatosEjemplo.respuestas.length)];
      setState(() {
        _escribiendo = false;
        _mensajes.add(
          Mensaje(texto: respuesta, hora: DateTime.now(), esMio: false),
        );
      });
      _bajarAlFinal();
    });
  }

  void _enviarMensaje() {
    final texto = _mensajeController.text.trim();
    if (texto.isEmpty) return;

    setState(() {
      _mostrarEmojis = false;
      _mensajes.add(
        Mensaje(texto: texto, hora: DateTime.now(), esMio: true),
      );
    });
    _mensajeController.clear();
    _bajarAlFinal();
    _responderSimulado();
  }

  // Copia un archivo a documentos de la app para que no se borre
  Future<String?> _copiarADocumentos(String rutaOrigen, String prefijo) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final nombre = rutaOrigen.split('/').last;
      final destino = File(
        '${dir.path}/${prefijo}_${DateTime.now().millisecondsSinceEpoch}_$nombre',
      );
      await File(rutaOrigen).copy(destino.path);
      return destino.path;
    } catch (_) {
      return null;
    }
  }

  // Agrega una foto (de cámara o galería) como mensaje con imagen
  Future<void> _agregarFoto(ImageSource origen) async {
    final imagen = await _picker.pickImage(
      source: origen,
      maxWidth: 1024,
      imageQuality: 85,
    );
    if (imagen == null) return;
    final ruta = await PerfilLocal.guardarFoto(imagen, 'chat_');
    if (ruta == null) return;
    if (!mounted) return;
    setState(() {
      _mensajes.add(
        Mensaje(texto: '', hora: DateTime.now(), esMio: true, rutaImagen: ruta),
      );
    });
    _bajarAlFinal();
    _responderSimulado();
  }

  // Agrega un documento como mensaje con archivo (solo documentos)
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
    final rutaOrigen = archivo.path;
    if (rutaOrigen == null) return;
    final ruta = await _copiarADocumentos(rutaOrigen, 'archivo');
    if (ruta == null) return;
    if (!mounted) return;
    setState(() {
      _mensajes.add(
        Mensaje(
          texto: '',
          hora: DateTime.now(),
          esMio: true,
          nombreArchivo: archivo.name,
          rutaArchivo: ruta,
        ),
      );
    });
    _bajarAlFinal();
    _responderSimulado();
  }

  // Menú del clip: cámara, galería (solo fotos) o archivos (solo docs)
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
              chatsExistentes: widget.chatsExistentes,
            ),
          ),
        );
      case OpcionMenu.nuevoChat:
        final chat = await Navigator.push<Chat>(
          context,
          MaterialPageRoute(
            builder: (_) =>
                PantallaNuevoChat(chatsExistentes: widget.chatsExistentes),
          ),
        );
        if (chat != null && mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => PantallaChat(
                chat: chat,
                usuarioActual: widget.usuarioActual,
                chatsExistentes: widget.chatsExistentes,
              ),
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
                chatsExistentes: widget.chatsExistentes,
              ),
            ),
          );
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final datos = TemaActual.datos;
    return Scaffold(
      backgroundColor: datos.fondoChat,
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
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
                        iniciales: widget.chat.contacto.iniciales,
                        nombre: widget.chat.contacto.nombre,
                        radio: 20,
                      ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.chat.contacto.nombre,
                    style: const TextStyle(fontSize: 17),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    widget.chat.esGuardados
                        ? 'Tus notas'
                        : _escribiendo
                            ? 'escribiendo...'
                            : 'en línea',
                    style: const TextStyle(
                      fontSize: 12,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.call),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Las llamadas no están en este MVP'),
                ),
              );
            },
          ),
          MenuOpciones(onSeleccion: _accionMenu, mostrarVolver: true),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.symmetric(vertical: 10),
                itemCount: _mensajes.length,
                itemBuilder: (context, index) {
                  final mensaje = _mensajes[index];
                  return BurbujaMensaje(
                    mensaje: mensaje,
                    onGuardar: widget.chat.esGuardados
                        ? null
                        : () => _guardarMensaje(mensaje),
                  );
                },
              ),
            ),
            if (_escribiendo)
              const Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: EdgeInsets.only(left: 16, bottom: 4),
                  child: Text(
                    'escribiendo...',
                    style: TextStyle(color: AppTheme.textoGris, fontSize: 13),
                  ),
                ),
              ),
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
              _mostrarEmojis
                  ? Icons.keyboard
                  : Icons.emoji_emotions_outlined,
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
