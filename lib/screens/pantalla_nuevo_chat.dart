import 'package:flutter/material.dart';
import 'package:tarogram/data/datos_ejemplo.dart';
import 'package:tarogram/models/chat.dart';
import 'package:tarogram/models/usuario.dart';
import 'package:tarogram/widgets/logo_tecgram.dart';

// Elegir un contacto para abrir o crear un chat con él.
// Devuelve el Chat con Navigator.pop: si ya existe, el existente;
// si no, uno nuevo vacío.
class PantallaNuevoChat extends StatefulWidget {
  final List<Chat> chatsExistentes;

  const PantallaNuevoChat({super.key, required this.chatsExistentes});

  @override
  State<PantallaNuevoChat> createState() => _PantallaNuevoChatState();
}

class _PantallaNuevoChatState extends State<PantallaNuevoChat> {
  String _filtro = '';

  List<Usuario> get _contactos {
    final q = _filtro.toLowerCase();
    final lista = DatosEjemplo.contactos;
    if (q.isEmpty) return lista;
    return lista.where((c) => c.nombre.toLowerCase().contains(q)).toList();
  }

  void _elegir(Usuario contacto) {
    final existente = widget.chatsExistentes
        .where((c) => c.contacto.telefono == contacto.telefono)
        .firstOrNull;
    if (existente != null) {
      Navigator.pop(context, existente);
      return;
    }
    Navigator.pop(
      context,
      Chat(
        id: 'nuevo_${contacto.telefono}',
        contacto: contacto,
        mensajes: [],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nuevo chat')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Buscar contacto',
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
          Expanded(
            child: ListView.builder(
              itemCount: _contactos.length,
              itemBuilder: (context, index) {
                final contacto = _contactos[index];
                return ListTile(
                  leading: AvatarIniciales(
                    iniciales: contacto.iniciales,
                    nombre: contacto.nombre,
                  ),
                  title: Text(contacto.nombre),
                  subtitle: Text(contacto.telefono),
                  onTap: () => _elegir(contacto),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
