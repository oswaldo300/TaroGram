import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:tarogram/models/chat.dart';
import 'package:tarogram/models/usuario.dart';
import 'package:tarogram/services/chat_service.dart';
import 'package:tarogram/widgets/logo_tecgram.dart';

// Crear un grupo en Firestore: nombre + elegir miembros reales.
// Devuelve el Chat del grupo con Navigator.pop.
class PantallaNuevoGrupo extends StatefulWidget {
  const PantallaNuevoGrupo({super.key});

  @override
  State<PantallaNuevoGrupo> createState() => _PantallaNuevoGrupoState();
}

class _PantallaNuevoGrupoState extends State<PantallaNuevoGrupo> {
  final _chatService = ChatService();
  final _nombreController = TextEditingController();
  final _elegidos = <String>{};

  List<Usuario> _usuarios = [];
  bool _cargando = true;
  bool _creando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargarUsuarios();
  }

  @override
  void dispose() {
    _nombreController.dispose();
    super.dispose();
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

  Future<void> _crear() async {
    final nombre = _nombreController.text.trim();
    if (nombre.isEmpty || _elegidos.isEmpty || _creando) return;

    final miUid = FirebaseAuth.instance.currentUser?.uid ?? '';
    if (miUid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Debes iniciar sesión primero.')),
      );
      return;
    }

    setState(() => _creando = true);
    try {
      final chatId = await _chatService.crearGrupo(
        miUid,
        nombre,
        _elegidos.toList(),
      );
      if (!mounted) return;
      final grupo = Chat(
        id: chatId,
        participantes: [miUid, ..._elegidos],
        tipo: 'grupo',
        nombreGrupo: nombre,
        contacto: Usuario.desdeNombre(nombre, ''),
      );
      Navigator.pop(context, grupo);
    } catch (e) {
      if (!mounted) return;
      setState(() => _creando = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('No se pudo crear el grupo: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final nombreOk = _nombreController.text.trim().isNotEmpty;
    final puedeCrear = nombreOk && _elegidos.isNotEmpty && !_creando;

    return Scaffold(
      appBar: AppBar(title: const Text('Nuevo grupo')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              controller: _nombreController,
              decoration: const InputDecoration(
                hintText: 'Nombre del grupo',
                border: OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() {}),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                Text(
                  'Miembros (${_elegidos.length})',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                Text(
                  _elegidos.isEmpty
                      ? 'Elige al menos uno'
                      : 'Listo para crear',
                  style: const TextStyle(color: Colors.grey),
                ),
              ],
            ),
          ),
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
                : _usuarios.isEmpty
                ? const Center(
                    child: Text('No hay otros usuarios registrados todavía.'),
                  )
                : ListView.builder(
                    itemCount: _usuarios.length,
                    itemBuilder: (context, index) {
                      final contacto = _usuarios[index];
                      final elegido = _elegidos.contains(contacto.uid);
                      return CheckboxListTile(
                        value: elegido,
                        onChanged: _creando
                            ? null
                            : (valor) {
                                setState(() {
                                  if (valor == true) {
                                    _elegidos.add(contacto.uid);
                                  } else {
                                    _elegidos.remove(contacto.uid);
                                  }
                                });
                              },
                        secondary: AvatarIniciales(
                          iniciales: contacto.iniciales,
                          nombre: contacto.nombre,
                          fotoBase64: contacto.fotoPerfilBase64,
                        ),
                        title: Text(contacto.nombre),
                        subtitle: Text(contacto.telefono),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                icon: _creando
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.group_add),
                label: Text(_creando ? 'Creando...' : 'Crear grupo'),
                onPressed: puedeCrear ? _crear : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
