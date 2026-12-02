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
import 'package:tarogram/theme/app_theme.dart';
import 'package:tarogram/widgets/logo_tecgram.dart';
import 'package:tarogram/widgets/menu_opciones.dart';
import 'package:tarogram/widgets/tarjeta_chat.dart';

// Bandeja de entrada: lista de conversaciones.
// Se usa ListView.builder para que solo se dibujen los renglones visibles
// (así no gasta memoria aunque haya muchos chats).
class PantallaChats extends StatefulWidget {
  final Usuario usuario;

  const PantallaChats({super.key, required this.usuario});

  @override
  State<PantallaChats> createState() => _PantallaChatsState();
}

class _PantallaChatsState extends State<PantallaChats> {
  final _busquedaController = TextEditingController();
  List<Chat> _chats = [];
  String _filtro = '';

  @override
  void initState() {
    super.initState();
    _chats = DatosEjemplo.chats;
  }

  @override
  void dispose() {
    _busquedaController.dispose();
    super.dispose();
  }

  // Chats que coinciden con lo que se escribió en el buscador
  List<Chat> get _chatsFiltrados {
    if (_filtro.isEmpty) return _chats;
    final q = _filtro.toLowerCase();
    return _chats
        .where((c) => c.contacto.nombre.toLowerCase().contains(q))
        .toList();
  }

  // Abre la sala de chat y al regresar marca sus mensajes como leídos.
  // Se marcan en la misma lista para no romper la referencia del chat
  // compartido de "Mensajes guardados".
  Future<void> _abrirChat(Chat chat) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PantallaChat(
          chat: chat,
          usuarioActual: widget.usuario,
          chatsExistentes: _chats,
        ),
      ),
    );
    if (!mounted) return;
    setState(() {
      for (var i = 0; i < chat.mensajes.length; i++) {
        final m = chat.mensajes[i];
        if (!m.esMio && !m.leido) {
          chat.mensajes[i] = m.copiadoComoLeido();
        }
      }
    });
  }

  // Agrega un chat nuevo a la lista (después de los fijados) y lo abre
  Future<void> _agregarYAbrir(Chat chat) async {
    setState(() {
      final existe = _chats.any((c) => c.id == chat.id);
      if (!existe) {
        final idx = _chats.indexWhere((c) => !c.fijado);
        if (idx < 0) {
          _chats.add(chat);
        } else {
          _chats.insert(idx, chat);
        }
      }
    });
    await _abrirChat(chat);
  }

  // Acciones del menú de 3 puntos (y del menú lateral)
  Future<void> _accionMenu(OpcionMenu opcion) async {
    switch (opcion) {
      case OpcionMenu.nuevoGrupo:
        final grupo = await Navigator.push<Chat>(
          context,
          MaterialPageRoute(builder: (_) => const PantallaNuevoGrupo()),
        );
        if (grupo != null && mounted) await _agregarYAbrir(grupo);
      case OpcionMenu.nuevoChat:
        await _irNuevoChat();
      case OpcionMenu.guardados:
        final guardados =
            _chats.where((c) => c.esGuardados).firstOrNull ??
            DatosEjemplo.chats.firstWhere((c) => c.esGuardados);
        if (mounted) await _abrirChat(guardados);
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
      MaterialPageRoute(
        builder: (_) => PantallaNuevoChat(chatsExistentes: _chats),
      ),
    );
    if (chat != null && mounted) await _agregarYAbrir(chat);
  }

  @override
  Widget build(BuildContext context) {
    final filtrados = _chatsFiltrados;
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
          Expanded(
            child: filtrados.isEmpty
                ? const Center(child: Text('No hay chats con ese nombre'))
                : ListView.builder(
                    itemCount: filtrados.length,
                    itemBuilder: (context, index) {
                      final chat = filtrados[index];
                      return TarjetaChat(
                        chat: chat,
                        alTocar: () => _abrirChat(chat),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _irNuevoChat,
        child: const Icon(Icons.edit),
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

  // Menú lateral estilo Telegram con los datos del usuario
  Widget _menuLateral() {
    final datos = TemaActual.datos;
    return Drawer(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              color: datos.primario,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ValueListenableBuilder<String?>(
                    valueListenable: PerfilLocal.fotoPerfil,
                    builder: (context, ruta, _) {
                      return AvatarIniciales(
                        iniciales: widget.usuario.iniciales,
                        nombre: widget.usuario.nombre,
                        radio: 32,
                        rutaFoto: ruta,
                      );
                    },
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
