import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:tarogram/data/datos_ejemplo.dart';
import 'package:tarogram/data/perfil_local.dart';
import 'package:tarogram/models/chat.dart';
import 'package:tarogram/models/usuario.dart';
import 'package:tarogram/screens/pantalla_ajustes.dart';
import 'package:tarogram/screens/pantalla_chat.dart';
import 'package:tarogram/screens/pantalla_estados.dart';
import 'package:tarogram/screens/pantalla_login.dart';
import 'package:tarogram/screens/pantalla_nuevo_chat.dart';
import 'package:tarogram/screens/pantalla_nuevo_grupo.dart';
import 'package:tarogram/services/chat_service.dart';
import 'package:tarogram/theme/app_theme.dart';
import 'package:tarogram/widgets/logo_tecgram.dart';
import 'package:tarogram/widgets/menu_opciones.dart';
import 'package:tarogram/widgets/tarjeta_chat.dart';

// Bandeja de entrada: lista de conversaciones en tiempo real desde Firestore,
// manteniendo el chat local de "Mensajes guardados" fijado arriba.
class PantallaChats extends StatefulWidget {
  final Usuario usuario;

  const PantallaChats({super.key, required this.usuario});

  @override
  State<PantallaChats> createState() => _PantallaChatsState();
}

class _PantallaChatsState extends State<PantallaChats> {
  final _chatService = ChatService();
  final _busquedaController = TextEditingController();
  final Map<String, Stream<int>> _streamsNoLeidos = {};
  final Map<String, Stream<Usuario?>> _streamsUsuarios = {};

  late final Stream<List<Chat>> _chatsStream;
  String _filtro = '';

  String get _miUid =>
      FirebaseAuth.instance.currentUser?.uid ?? widget.usuario.uid;

  @override
  void initState() {
    super.initState();
    _chatsStream = _chatService.chatsDe(_miUid);
    PerfilLocal.escucharUsuario(_miUid);
  }

  @override
  void dispose() {
    _busquedaController.dispose();
    super.dispose();
  }

  String _otroUidDe(Chat chat) {
    final uidActual = _miUid;
    return chat.participantes.firstWhere(
      (u) => u != uidActual,
      orElse: () => '',
    );
  }

  Stream<Usuario?> _streamUsuario(String uid) {
    return _streamsUsuarios.putIfAbsent(
      uid,
      () => _chatService.usuarioStream(uid),
    );
  }

  Chat _conCacheUsuario(Chat chat) {
    if (chat.esGrupo || chat.esGuardados) return chat;
    final otroUid = _otroUidDe(chat);
    if (otroUid.isEmpty) return chat;
    final enCache = _chatService.usuarioEnCache(otroUid);
    return enCache != null ? chat.conContacto(enCache) : chat;
  }

  bool _coincideFiltro(Chat chat) {
    final q = _filtro.trim().toLowerCase();
    if (q.isEmpty) return true;
    return chat.contacto.nombre.toLowerCase().contains(q) ||
        chat.contacto.telefono.toLowerCase().contains(q);
  }

  Future<void> _abrirChat(Chat chat) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PantallaChat(chat: chat, usuarioActual: widget.usuario),
      ),
    );
    if (!mounted) return;
    if (chat.esGuardados) {
      setState(() {});
    }
  }

  // Acciones del menú de 3 puntos (y del menú lateral)
  Future<void> _accionMenu(OpcionMenu opcion) async {
    switch (opcion) {
      case OpcionMenu.nuevoGrupo:
        final grupo = await Navigator.push<Chat>(
          context,
          MaterialPageRoute(builder: (_) => const PantallaNuevoGrupo()),
        );
        if (grupo != null && mounted) await _abrirChat(grupo);
      case OpcionMenu.nuevoChat:
        await _irNuevoChat();
      case OpcionMenu.guardados:
        if (mounted) await _abrirChat(DatosEjemplo.mensajesGuardados);
      case OpcionMenu.estados:
        if (!mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PantallaEstados(
              miNombre: widget.usuario.nombre,
              misIniciales: widget.usuario.iniciales,
            ),
          ),
        );
      case OpcionMenu.ajustes:
        if (!mounted) return;
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PantallaAjustes(usuario: widget.usuario),
          ),
        );
      case OpcionMenu.volver:
        break;
    }
  }

  Future<void> _irNuevoChat() async {
    final chat = await Navigator.push<Chat>(
      context,
      MaterialPageRoute(builder: (_) => const PantallaNuevoChat()),
    );
    if (chat != null && mounted) await _abrirChat(chat);
  }

  Stream<int> _streamNoLeidos(String chatId) {
    return _streamsNoLeidos.putIfAbsent(
      chatId,
      () => _chatService.contarNoLeidos(chatId, _miUid),
    );
  }

  Widget _construirTarjeta(Chat chat) {
    if (chat.esGuardados) {
      return TarjetaChat(
        chat: chat,
        miUid: _miUid,
        alTocar: () => _abrirChat(chat),
      );
    }

    Widget tarjetaConNoLeidos(Chat chatActual) {
      return StreamBuilder<int>(
        stream: _streamNoLeidos(chatActual.id),
        builder: (context, snapshot) {
          return TarjetaChat(
            chat: chatActual,
            miUid: _miUid,
            sinLeerOverride: snapshot.data ?? 0,
            alTocar: () => _abrirChat(chatActual),
          );
        },
      );
    }

    if (chat.esGrupo) {
      return tarjetaConNoLeidos(chat);
    }

    final otroUid = _otroUidDe(chat);
    if (otroUid.isEmpty) {
      return tarjetaConNoLeidos(chat);
    }

    // Escucha en vivo al otro participante para actualizar su nombre y foto de perfil.
    return StreamBuilder<Usuario?>(
      stream: _streamUsuario(otroUid),
      initialData: _chatService.usuarioEnCache(otroUid),
      builder: (context, userSnap) {
        final contactoVivo = userSnap.data;
        final chatActualizado = contactoVivo != null
            ? chat.conContacto(contactoVivo)
            : chat;
        return tarjetaConNoLeidos(chatActualizado);
      },
    );
  }

  Widget _listaChats() {
    return StreamBuilder<List<Chat>>(
      stream: _chatsStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Error al cargar chats: ${snapshot.error}',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final chatsFirestore = (snapshot.data ?? const <Chat>[])
            .map(_conCacheUsuario)
            .toList();
        final guardados = DatosEjemplo.mensajesGuardados;
        final sinFiltro = _filtro.trim().isEmpty;

        // Cuando el usuario todavía no tiene chats en Firestore, se muestra
        // Mensajes guardados fijado arriba y el aviso vacío debajo.
        if (sinFiltro && chatsFirestore.isEmpty) {
          return Column(
            children: [
              _construirTarjeta(guardados),
              const Divider(height: 1),
              const Expanded(
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'No tienes chats todavía. Toca + para empezar uno.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.textoGris, fontSize: 15),
                    ),
                  ),
                ),
              ),
            ],
          );
        }

        final todos = [guardados, ...chatsFirestore];
        final filtrados = todos.where(_coincideFiltro).toList();

        if (filtrados.isEmpty) {
          return const Center(child: Text('No hay chats con ese nombre'));
        }

        return ListView.builder(
          itemCount: filtrados.length,
          itemBuilder: (context, index) => _construirTarjeta(filtrados[index]),
        );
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

  @override
  Widget build(BuildContext context) {
    final datos = TemaActual.datos;
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'TaroGram',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 22),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Usa el buscador de abajo para filtrar chats'),
                ),
              );
            },
          ),
          MenuOpciones(onSeleccion: _accionMenu),
        ],
      ),
      drawer: _menuLateral(),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: TextField(
              controller: _busquedaController,
              decoration: InputDecoration(
                hintText: 'Buscar chats',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: datos.primario.withValues(alpha: 0.08),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (texto) => setState(() => _filtro = texto),
            ),
          ),
          Expanded(child: _listaChats()),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _irNuevoChat,
        child: const Icon(Icons.add),
      ),
    );
  }

  // Cierra la sesión en Firebase y regresa a la pantalla de inicio de sesión
  Future<void> _cerrarSesion() async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cerrar sesión'),
        content: const Text('¿Seguro que deseas cerrar tu sesión?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red.shade700),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );

    if (confirmar != true) return;

    try {
      await PerfilLocal.limpiarSesion();
      await FirebaseAuth.instance.signOut();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo cerrar sesión: $e')),
      );
      return;
    }

    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const PantallaLogin()),
      (route) => false,
    );
  }

  // Menú lateral estilo Telegram con portada y foto de perfil en vivo
  Widget _menuLateral() {
    final datos = TemaActual.datos;
    return Drawer(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListenableBuilder(
              listenable: Listenable.merge([
                PerfilLocal.fotoPortadaBase64,
                PerfilLocal.fotoPortada,
                PerfilLocal.fotoPerfilBase64,
                PerfilLocal.fotoPerfil,
              ]),
              builder: (context, _) {
                final bytesPortada = _decodificarBase64(
                  PerfilLocal.fotoPortadaBase64.value,
                );
                final rutaPortada = PerfilLocal.fotoPortada.value;
                final ImageProvider? imagenPortada = bytesPortada != null
                    ? MemoryImage(bytesPortada)
                    : (rutaPortada != null && rutaPortada.isNotEmpty
                          ? FileImage(File(rutaPortada))
                          : null);

                return Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: datos.primario,
                    image: imagenPortada != null
                        ? DecorationImage(
                            image: imagenPortada,
                            fit: BoxFit.cover,
                          )
                        : null,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: imagenPortada != null
                        ? BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withValues(alpha: 0.25),
                                Colors.black.withValues(alpha: 0.65),
                              ],
                            ),
                          )
                        : null,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AvatarIniciales(
                          iniciales: widget.usuario.iniciales,
                          nombre: widget.usuario.nombre,
                          radio: 32,
                          fotoBase64: PerfilLocal.fotoPerfilBase64.value,
                          rutaFoto: PerfilLocal.fotoPerfil.value,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          widget.usuario.nombre,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          widget.usuario.correo.isNotEmpty
                              ? widget.usuario.correo
                              : widget.usuario.telefono,
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.group_add),
              title: const Text('Nuevo grupo'),
              onTap: () {
                Navigator.pop(context);
                _accionMenu(OpcionMenu.nuevoGrupo);
              },
            ),
            ListTile(
              leading: const Icon(Icons.person_add),
              title: const Text('Nuevo chat'),
              onTap: () {
                Navigator.pop(context);
                _irNuevoChat();
              },
            ),
            ListTile(
              leading: const Icon(Icons.bookmark),
              title: const Text('Mensajes guardados'),
              onTap: () {
                Navigator.pop(context);
                _accionMenu(OpcionMenu.guardados);
              },
            ),
            ListTile(
              leading: const Icon(Icons.circle_outlined),
              title: const Text('Estados'),
              onTap: () {
                Navigator.pop(context);
                _accionMenu(OpcionMenu.estados);
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.settings),
              title: const Text('Ajustes'),
              onTap: () {
                Navigator.pop(context);
                _accionMenu(OpcionMenu.ajustes);
              },
            ),
            const Spacer(),
            const Divider(),
            ListTile(
              leading: Icon(Icons.logout, color: Colors.red.shade700),
              title: Text(
                'Cerrar sesión',
                style: TextStyle(
                  color: Colors.red.shade700,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onTap: () {
                Navigator.pop(context);
                _cerrarSesion();
              },
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'TaroGram v1.0.0',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
