import 'package:flutter/material.dart';
import 'package:tarogram/data/datos_ejemplo.dart';
import 'package:tarogram/models/chat.dart';
import 'package:tarogram/models/usuario.dart';
import 'package:tarogram/widgets/logo_tecgram.dart';

// Crear un grupo: nombre + elegir varios contactos.
// Devuelve el Chat del grupo con Navigator.pop.
class PantallaNuevoGrupo extends StatefulWidget {
  const PantallaNuevoGrupo({super.key});

  @override
  State<PantallaNuevoGrupo> createState() => _PantallaNuevoGrupoState();
}

class _PantallaNuevoGrupoState extends State<PantallaNuevoGrupo> {
  final _nombreController = TextEditingController();
  final _elegidos = <String>{};

  @override
  void dispose() {
    _nombreController.dispose();
    super.dispose();
  }

  void _crear() {
    final nombre = _nombreController.text.trim();
    if (nombre.isEmpty || _elegidos.isEmpty) return;
    final grupo = Chat(
      id: 'grupo_${DateTime.now().millisecondsSinceEpoch}',
      esGrupo: true,
      contacto: Usuario.desdeNombre(nombre, ''),
      mensajes: [],
    );
    Navigator.pop(context, grupo);
  }

  @override
  Widget build(BuildContext context) {
    final contactos = DatosEjemplo.contactos;
    final nombreOk = _nombreController.text.trim().isNotEmpty;
    final puedeCrear = nombreOk && _elegidos.isNotEmpty;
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
            child: ListView.builder(
              itemCount: contactos.length,
              itemBuilder: (context, index) {
                final contacto = contactos[index];
                final elegido = _elegidos.contains(contacto.telefono);
                return CheckboxListTile(
                  value: elegido,
                  onChanged: (valor) {
                    setState(() {
                      if (valor == true) {
                        _elegidos.add(contacto.telefono);
                      } else {
                        _elegidos.remove(contacto.telefono);
                      }
                    });
                  },
                  secondary: AvatarIniciales(
                    iniciales: contacto.iniciales,
                    nombre: contacto.nombre,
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
                icon: const Icon(Icons.group_add),
                label: const Text('Crear grupo'),
                onPressed: puedeCrear ? _crear : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
