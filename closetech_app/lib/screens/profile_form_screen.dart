import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../providers/app_state.dart';
import '../services/ai_service.dart';
import '../widgets/common.dart';

class ProfileFormScreen extends StatefulWidget {
  final bool editing;
  const ProfileFormScreen({super.key, this.editing = false});
  @override
  State<ProfileFormScreen> createState() => _ProfileFormScreenState();
}

class _ProfileFormScreenState extends State<ProfileFormScreen> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name, _age, _height, _weight, _style;
  String _gender = 'Masculino';
  Uint8List? _face, _body;
  bool _busy = false;
  final _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    final app = context.read<AppState>();
    final p = app.profile;
    _name = TextEditingController(text: p?.name ?? app.user?.name ?? '');
    _age = TextEditingController(text: p?.age?.toString() ?? '');
    _height = TextEditingController(text: p?.heightCm?.toStringAsFixed(0) ?? '');
    _weight = TextEditingController(text: p?.weightKg?.toStringAsFixed(0) ?? '');
    _style = TextEditingController(text: p?.stylePrefs ?? '');
    if (p != null && p.gender.isNotEmpty) _gender = p.gender;
    if (p != null) {
      app.storage.readImage(p.faceFile).then((b) => mounted ? setState(() => _face = b) : null);
      app.storage.readImage(p.bodyFile).then((b) => mounted ? setState(() => _body = b) : null);
    }
  }

  Future<void> _pick(bool face) async {
    final src = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.photo_camera), title: const Text('Tomar foto'), onTap: () => Navigator.pop(context, ImageSource.camera)),
          ListTile(leading: const Icon(Icons.photo_library), title: const Text('Elegir de la galería'), onTap: () => Navigator.pop(context, ImageSource.gallery)),
        ]),
      ),
    );
    if (src == null) return;
    final x = await _picker.pickImage(source: src, maxWidth: 1400, maxHeight: 1800, imageQuality: 88);
    if (x == null) return;
    final b = await x.readAsBytes();
    setState(() => face ? _face = b : _body = b);
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_face == null || _body == null) {
      snack(context, 'Sube tu foto de rostro y tu foto de cuerpo completo');
      return;
    }
    setState(() => _busy = true);
    final app = context.read<AppState>();
    final old = app.profile;
    final photosChanged = old == null || (_face != null && old.faceFile == null) || _faceChanged || _bodyChanged;
    String appearance = old?.appearance ?? '';
    String? warn;
    if (photosChanged || appearance.isEmpty) {
      try {
        appearance = await app.ai.describeAppearance(_face!, _body!);
      } on AiException catch (e) {
        warn = 'Perfil guardado, pero la IA no pudo analizar las fotos: ${e.message}';
      }
    }
    final p = old ??
        UserProfile(name: _name.text.trim());
    p
      ..name = _name.text.trim()
      ..gender = _gender
      ..age = int.tryParse(_age.text)
      ..heightCm = double.tryParse(_height.text.replaceAll(',', '.'))
      ..weightKg = double.tryParse(_weight.text.replaceAll(',', '.'))
      ..stylePrefs = _style.text.trim()
      ..appearance = appearance;
    await app.saveProfile(p, face: (old == null || _faceChanged) ? _face : null, body: (old == null || _bodyChanged) ? _body : null);
    if (!mounted) return;
    setState(() => _busy = false);
    if (warn != null) snack(context, warn);
    if (widget.editing) Navigator.of(context).pop();
  }

  bool _faceChanged = false, _bodyChanged = false;

  Widget _photoBox(String label, Uint8List? bytes, bool face) {
    return Expanded(
      child: GestureDetector(
        onTap: () async {
          await _pick(face);
          if (face) {
            _faceChanged = true;
          } else {
            _bodyChanged = true;
          }
        },
        child: AspectRatio(
          aspectRatio: 0.75,
          child: Container(
            decoration: BoxDecoration(color: AppTheme.tile, borderRadius: BorderRadius.circular(18)),
            clipBehavior: Clip.antiAlias,
            child: bytes == null
                ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(face ? Icons.face : Icons.accessibility_new, size: 44, color: Colors.black38),
                    const SizedBox(height: 8),
                    Text(label, textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54)),
                  ])
                : Image.memory(bytes, fit: BoxFit.cover),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.editing ? 'Editar perfil' : 'Cuéntanos de ti')),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.all(20), children: [
            if (!widget.editing)
              const Padding(
                padding: EdgeInsets.only(bottom: 16),
                child: Text('Usaremos tus datos y fotos para recomendarte outfits y crear looks con tu rostro y cuerpo.',
                    style: TextStyle(color: Colors.black54)),
              ),
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(hintText: 'Nombre'),
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Requerido' : null,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _gender,
              decoration: const InputDecoration(hintText: 'Género'),
              items: const ['Masculino', 'Femenino', 'No binario', 'Prefiero no decir']
                  .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                  .toList(),
              onChanged: (v) => setState(() => _gender = v ?? _gender),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: TextFormField(controller: _age, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'Edad'))),
              const SizedBox(width: 10),
              Expanded(child: TextFormField(controller: _height, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'Estatura cm'))),
              const SizedBox(width: 10),
              Expanded(child: TextFormField(controller: _weight, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'Peso kg'))),
            ]),
            const SizedBox(height: 12),
            TextFormField(
              controller: _style,
              maxLines: 2,
              decoration: const InputDecoration(hintText: 'Tu estilo (ej: casual, minimalista, formal...)'),
            ),
            const SizedBox(height: 20),
            const Text('Fotos', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            const Text('Foto de rostro (de frente) y de cuerpo completo (de pie, ropa ajustada, buena luz).',
                style: TextStyle(color: Colors.black54, fontSize: 13)),
            const SizedBox(height: 12),
            Row(children: [
              _photoBox('Toca para subir\nrostro', _face, true),
              const SizedBox(width: 12),
              _photoBox('Toca para subir\ncuerpo completo', _body, false),
            ]),
            const SizedBox(height: 28),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: _busy
                  ? Row(mainAxisAlignment: MainAxisAlignment.center, children: const [
                      SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                      SizedBox(width: 12),
                      Text('Analizando tus fotos...'),
                    ])
                  : Text(widget.editing ? 'Guardar cambios' : 'Continuar'),
            ),
            if (!widget.editing)
              TextButton(
                onPressed: () => context.read<AppState>().logout(),
                child: const Text('Cerrar sesión', style: TextStyle(color: Colors.black54)),
              ),
          ]),
        ),
      ),
    );
  }
}
