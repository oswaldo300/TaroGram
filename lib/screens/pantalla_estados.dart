import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:tarogram/data/estados_local.dart';
import 'package:tarogram/data/perfil_local.dart';
import 'package:tarogram/models/estado.dart';
import 'package:tarogram/theme/app_theme.dart';
import 'package:tarogram/widgets/logo_tecgram.dart';

// Estados: ver los de ejemplo y publicar uno propio (texto y/o foto).
// Todo es local, los propios se guardan en SharedPreferences.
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
  List<Estado> _mios = [];
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    final mios = await EstadosLocal.cargarMios();
    if (!mounted) return;
    setState(() {
      _mios = mios;
      _cargando = false;
    });
  }

  Future<void> _publicar(String texto, String? rutaFoto) async {
    final nuevo = Estado(
      id: 'mio_${DateTime.now().millisecondsSinceEpoch}',
      autor: widget.miNombre,
      texto: texto,
      rutaFoto: rutaFoto,
      fecha: DateTime.now(),
      esMio: true,
    );
    final actualizados = [nuevo, ..._mios];
    await EstadosLocal.guardarMios(actualizados);
    setState(() => _mios = actualizados);
  }

  // Hoja para escribir un estado nuevo, con texto y foto opcional
  Future<void> _hojaNuevoEstado() async {
    final textoController = TextEditingController();
    String? rutaFoto;
    final picker = ImagePicker();

    final publicar = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16,
        ),
        child: StatefulBuilder(
          builder: (context, setHoja) {
            final foto = rutaFoto;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Nuevo estado',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: textoController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    hintText: '¿Qué estás pensando?',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                if (foto != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.file(
                      File(foto),
                      height: 140,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
              Row(
                children: [
                  TextButton.icon(
                    icon: const Icon(Icons.photo_camera),
                    label: const Text('Cámara'),
                    onPressed: () async {
                      final img = await picker.pickImage(
                        source: ImageSource.camera,
                        maxWidth: 1024,
                        imageQuality: 85,
                      );
                      if (img == null) return;
                      final ruta = await PerfilLocal.guardarFoto(
                        img,
                        'estado_',
                      );
                      if (ruta != null) setHoja(() => rutaFoto = ruta);
                    },
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.photo_library),
                    label: const Text('Galería'),
                    onPressed: () async {
                      final img = await picker.pickImage(
                        source: ImageSource.gallery,
                        maxWidth: 1024,
                        imageQuality: 85,
                      );
                      if (img == null) return;
                      final ruta = await PerfilLocal.guardarFoto(
                        img,
                        'estado_',
                      );
                      if (ruta != null) setHoja(() => rutaFoto = ruta);
                    },
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('Publicar'),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    ),
  );

    if (publicar != true) return;
    final texto = textoController.text.trim();
    if (texto.isEmpty && rutaFoto == null) return;
    await _publicar(texto, rutaFoto);
  }

  void _verEstado(Estado estado) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => _VisorEstado(estado: estado)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final datos = TemaActual.datos;
    return Scaffold(
      appBar: AppBar(title: const Text('Estados')),
      body: _cargando
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                _miEstado(datos),
                const Divider(),
                const Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Text(
                    'Recientes',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
                ...EstadosLocal.ejemplos.map((e) => _renglonEstado(e)),
                if (_mios.isNotEmpty) ...[
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Text(
                      'Mis estados',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                  ),
                  ..._mios.map((e) => _renglonEstado(e)),
                ],
              ],
            ),
    );
  }

  // Mi estado: avatar + botón para publicar uno nuevo
  Widget _miEstado(DatosTema datos) {
    return ListTile(
      leading: ValueListenableBuilder<String?>(
        valueListenable: PerfilLocal.fotoPerfil,
        builder: (context, ruta, _) {
          return Stack(
            children: [
              AvatarIniciales(
                iniciales: widget.misIniciales,
                nombre: widget.miNombre,
                radio: 26,
                rutaFoto: ruta,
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
        _mios.isEmpty
            ? 'Toca para agregar un estado'
            : '${_mios.length} ${_mios.length == 1 ? 'estado' : 'estados'} publicados',
      ),
      onTap: _hojaNuevoEstado,
    );
  }

  Widget _renglonEstado(Estado estado) {
    return ListTile(
      leading: AvatarIniciales(
        iniciales: estado.autor.isNotEmpty
            ? estado.autor.trim().split(RegExp(r'\s+')).map((p) => p[0].toUpperCase()).take(2).join()
            : '?',
        nombre: estado.autor,
      ),
      title: Text(
        estado.autor,
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        estado.texto.isEmpty ? '📷 Foto' : estado.texto,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Text(
        estado.hace,
        style: const TextStyle(color: AppTheme.textoGris, fontSize: 12),
      ),
      onTap: () => _verEstado(estado),
    );
  }
}

// Visor de un estado a pantalla completa: foto y/o texto, toca para cerrar.
class _VisorEstado extends StatelessWidget {
  final Estado estado;

  const _VisorEstado({required this.estado});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Row(
          children: [
            AvatarIniciales(
              iniciales: estado.autor.isNotEmpty
                  ? estado.autor.trim().split(RegExp(r'\s+')).map((p) => p[0].toUpperCase()).take(2).join()
                  : '?',
              nombre: estado.autor,
              radio: 18,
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
      ),
      body: GestureDetector(
        onTap: () => Navigator.pop(context),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (estado.rutaFoto != null)
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.file(
                        File(estado.rutaFoto!),
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const Icon(
                          Icons.broken_image,
                          color: Colors.white54,
                          size: 60,
                        ),
                      ),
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
