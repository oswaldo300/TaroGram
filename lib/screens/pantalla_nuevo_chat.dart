import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:tarogram/models/chat.dart';
import 'package:tarogram/models/usuario.dart';
import 'package:tarogram/services/chat_service.dart';
import 'package:tarogram/widgets/logo_tecgram.dart';

// Elegir un usuario registrado en Firestore para abrir o crear un chat directo.
// Devuelve el Chat creado/encontrado mediante Navigator.pop.
class PantallaNuevoChat extends StatefulWidget {
  const PantallaNuevoChat({super.key});

  @override
  State<PantallaNuevoChat> createState() => _PantallaNuevoChatState();
}

class _PantallaNuevoChatState extends State<PantallaNuevoChat> {
  final _chatService = ChatService();
  List<Usuario> _usuarios = [];
  bool _cargando = true;
  bool _abriendo = false;
  String? _error;
  String _filtro = '';

  @override
  void initState() {
    super.initState();
    _cargarUsuarios();
  }

  Future<void> _cargarUsuarios() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final lista = await _chatService.buscarUsuarios();
      if (!mounted) return;
      setState(() {
        _usuarios = lista;
        _cargando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudieron cargar los usuarios: $e';
        _cargando = false;
      });
    }
  }

  List<Usuario> get _usuariosFiltrados {
    final q = _filtro.trim().toLowerCase();
    if (q.isEmpty) return _usuarios;
    return _usuarios
        .where(
          (u) =>
              u.nombre.toLowerCase().contains(q) ||
              u.telefono.toLowerCase().contains(q),
        )
        .toList();
  }

  Future<void> _elegir(Usuario contacto) async {
    if (_abriendo) return;
    final miUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (miUid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Debes iniciar sesión primero.')),
      );
      return;
    }

    setState(() => _abriendo = true);
    try {
      final chatId = await _chatService.crearChatDirecto(miUid, contacto.uid);
      if (!mounted) return;
      Navigator.pop(
        context,
        Chat(
          id: chatId,
          participantes: [miUid, contacto.uid],
          tipo: 'directo',
          contacto: contacto,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _abriendo = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error al abrir el chat: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtrados = _usuariosFiltrados;

    return Scaffold(
      appBar: AppBar(title: const Text('Nuevo chat')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Buscar por nombre o teléfono',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.black.withValues(alpha: 0.05),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (texto) => setState(() => _filtro = texto),
            ),
          ),
          if (_abriendo) const LinearProgressIndicator(),
          Expanded(
            child: _cargando
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: _cargarUsuarios,
                            child: const Text('Reintentar'),
                          ),
                        ],
                      ),
                    ),
                  )
                : filtrados.isEmpty
                ? Center(
                    child: Text(
                      _filtro.trim().isEmpty
                          ? 'No hay otros usuarios registrados todavía.'
                          : 'No se encontraron usuarios.',
                    ),
                  )
                : ListView.builder(
                    itemCount: filtrados.length,
                    itemBuilder: (context, index) {
                      final contacto = filtrados[index];
                      return ListTile(
                        leading: AvatarIniciales(
                          iniciales: contacto.iniciales,
                          nombre: contacto.nombre,
                          fotoBase64: contacto.fotoPerfilBase64,
                        ),
                        title: Text(contacto.nombre),
                        subtitle: Text(contacto.telefono),
                        onTap: _abriendo ? null : () => _elegir(contacto),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
