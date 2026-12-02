import 'package:flutter/material.dart';
import 'package:tarogram/theme/app_theme.dart';

// Opciones del menú de 3 puntos, igual en la lista de chats y en la sala.
enum OpcionMenu {
  nuevoGrupo('Nuevo grupo', Icons.group_add),
  nuevoChat('Nuevo chat', Icons.person_add),
  guardados('Mensajes guardados', Icons.bookmark),
  estados('Estados', Icons.circle_outlined),
  ajustes('Ajustes', Icons.settings),
  volver('Volver a la lista de chats', Icons.arrow_back);

  final String etiqueta;
  final IconData icono;

  const OpcionMenu(this.etiqueta, this.icono);
}

// Menú desplegable estilo Telegram/WhatsApp: renglones con icono + texto.
// En la sala de chat se usa el mismo menú con la opción extra de volver.
class MenuOpciones extends StatelessWidget {
  final void Function(OpcionMenu opcion) onSeleccion;
  final bool mostrarVolver;

  const MenuOpciones({
    super.key,
    required this.onSeleccion,
    this.mostrarVolver = false,
  });

  @override
  Widget build(BuildContext context) {
    final opciones = <OpcionMenu>[
      OpcionMenu.nuevoGrupo,
      OpcionMenu.nuevoChat,
      OpcionMenu.guardados,
      OpcionMenu.estados,
      OpcionMenu.ajustes,
      if (mostrarVolver) OpcionMenu.volver,
    ];
    return PopupMenuButton<OpcionMenu>(
      icon: const Icon(Icons.more_vert),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      onSelected: onSeleccion,
      itemBuilder: (_) => opciones
          .map(
            (opcion) => PopupMenuItem<OpcionMenu>(
              value: opcion,
              child: Row(
                children: [
                  Icon(
                    opcion.icono,
                    size: 22,
                    color: TemaActual.datos.primario,
                  ),
                  const SizedBox(width: 12),
                  Text(opcion.etiqueta, style: const TextStyle(fontSize: 15)),
                ],
              ),
            ),
          )
          .toList(),
    );
  }
}
