import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../providers/app_state.dart';
import '../services/ai_service.dart';
import '../widgets/common.dart';
import 'add_flows.dart';
import 'digitize_screen.dart';
import 'search_items_screen.dart';

class CreateLookScreen extends StatefulWidget {
  final List<String> preselected;
  final String? initialName;

  final List<IdeaItem> ideaItems;
  const CreateLookScreen({super.key, this.preselected = const [], this.initialName, this.ideaItems = const []});
  @override
  State<CreateLookScreen> createState() => _CreateLookScreenState();
}

class _CreateLookScreenState extends State<CreateLookScreen> {
  late final Set<String> _sel = {...widget.preselected};
  late final TextEditingController _name = TextEditingController(text: widget.initialName ?? '');
  GeneratedImage? _result;
  String? _note;
  bool _busy = false;
  String _status = '';
  String _cat = 'Todos';
  List<String> _missing = [];

  @override
  void initState() {
    super.initState();
    if (widget.ideaItems.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _resolveIdeas());
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _resolveIdeas() async {
    final app = context.read<AppState>();
    setState(() => _busy = true);
    final missing = <String>[];
    for (final i in widget.ideaItems) {
      if (!mounted) return;
      setState(() => _status = 'Buscando en tiendas: ${i.name}');
      try {
        final it = await app.resolveIdeaItem(i);
        if (it == null) {
          missing.add(i.name);
        } else {
          _sel.add(it.id);
        }
      } catch (_) {
        missing.add(i.name);
      }
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _status = '';
      _missing = missing;
    });
    if (missing.isNotEmpty) snack(context, 'No encontré foto para: ${missing.join(', ')}');
  }

  Future<void> _addFromPhoto() async {
    final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1280, maxHeight: 1280, imageQuality: 80);
    if (x == null || !mounted) return;
    final Uint8List bytes = await x.readAsBytes();
    if (!mounted) return;
    final ids = await Navigator.of(context).push<List<String>>(MaterialPageRoute<List<String>>(
      fullscreenDialog: true,
      builder: (_) => DigitizeScreen(photo: bytes),
    ));
    if (ids != null && mounted) setState(() => _sel.addAll(ids));
  }

  Future<void> _addFromStores() async {
    final ids = await Navigator.of(context).push<List<String>>(MaterialPageRoute<List<String>>(
      builder: (_) => const SearchItemsScreen(pickForLook: true),
    ));
    if (ids != null && mounted) setState(() => _sel.addAll(ids));
  }

  List<ClosetItem> _chosen(AppState app) => _sel.map(app.itemById).whereType<ClosetItem>().toList();

  Future<void> _generate() async {
    final app = context.read<AppState>();
    final p = app.profile!;
    final chosen = _chosen(app);
    if (chosen.isEmpty) {
      snack(context, 'Elige al menos una prenda');
      return;
    }

    if (!app.ai.hasKey || !app.ai.imageAvailable) {
      await _makeFreeLook(
        note: app.ai.hasKey
            ? 'Tu plan de Google no incluye IA de imágenes (cuota 0).'
            : 'Sin API key de Gemini.',
      );
      return;
    }
    if (chosen.length > 6) {
      snack(context, 'Para la IA elige máximo 6 prendas (o crea el tablero)');
      return;
    }
    setState(() {
      _busy = true;
      _status = 'Creando tu look con IA...';
    });
    try {
      final face = await app.storage.readImage(p.faceFile);
      final body = await app.storage.readImage(p.bodyFile);
      if (face == null || body == null) throw AiException('No encuentro tus fotos de perfil. Súbelas en Editar perfil.');
      final garments = <GarmentRef>[];
      for (final it in chosen) {
        garments.add(GarmentRef(name: it.name, description: it.description, bytes: await app.storage.readImage(it.imageFile)));
      }
      final r = await app.ai.generateLook(face: face, body: body, appearance: p.appearance, garments: garments);
      if (mounted) {
        setState(() {
          _result = r;
          _note = null;
        });
      }
    } on AiException catch (e) {
      if (!mounted) return;
      if (e.kind == AiErrorKind.invalidKey || (e.message.contains('perfil') && e.kind == AiErrorKind.generic)) {
        snack(context, e.message);
      } else {

        await _makeFreeLook(note: e.message);
      }
    } catch (e) {
      if (mounted) snack(context, aiErrorText(e));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _status = '';
        });
      }
    }
  }

  Future<void> _makeFreeLook({String? note}) async {
    final app = context.read<AppState>();
    final chosen = _chosen(app);
    if (chosen.isEmpty) {
      snack(context, 'Elige al menos una prenda');
      return;
    }
    setState(() {
      _busy = true;
      _status = 'Creando ilustración gratis...';
    });
    GeneratedImage? r;
    try {
      r = await app.ai.renderLookFree(
        appearance: app.profile?.appearance ?? '',
        garments: chosen.map((it) => GarmentRef(name: it.name, description: it.description)).toList(),
      );
    } catch (_) {}
    if (!mounted) return;
    if (r == null) {
      setState(() {
        _busy = false;
        _status = '';
      });
      await _makeBoard(note: '${note ?? ''} La ilustración gratuita no respondió, así que armé el tablero con tus prendas.'.trim());
      return;
    }
    setState(() {
      _result = r;
      _note = '${note ?? ''} Es una ilustración gratuita con un modelo genérico (no usa tu rostro ni las fotos exactas). '
              'Para ver las prendas reales usa el tablero.'
          .trim();
      _busy = false;
      _status = '';
    });
  }

  Future<void> _makeBoard({String? note}) async {
    final app = context.read<AppState>();
    final chosen = _chosen(app);
    if (chosen.isEmpty) {
      snack(context, 'Elige al menos una prenda');
      return;
    }
    setState(() {
      _busy = true;
      _status = 'Armando el tablero...';
    });
    try {
      final imgs = <Uint8List>[];
      for (final it in chosen) {
        final b = await app.storage.readImage(it.imageFile);
        if (b != null) imgs.add(b);
      }
      if (imgs.isEmpty) {
        if (mounted) snack(context, 'Las prendas elegidas no tienen foto. Agrégalas con foto o desde tiendas.');
        return;
      }
      final r = await app.ai.composeLookBoard(imgs);
      if (mounted) {
        setState(() {
          _result = r;
          _note = note;
        });
      }
    } catch (e) {
      if (mounted) snack(context, 'No pude armar el tablero: $e');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _status = '';
        });
      }
    }
  }

  Future<void> _save() async {
    final app = context.read<AppState>();
    final r = _result;
    if (r == null) return;
    final name = _name.text.trim().isEmpty ? 'Look ${app.data.looks.length + 1}' : _name.text.trim();
    await app.addLook(
      name: name,
      image: r.bytes,
      ext: r.ext,
      aiGenerated: r.method == 'ia',
      itemIds: _sel.toList(),
    );
    if (!mounted) return;
    snack(context, 'Look guardado en tu perfil');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (_result != null) return _preview();
    final pool = <ClosetItem>[...app.closet, ...app.wishlist];
    final items = pool.where((i) {
      if (_cat == 'Todos') return true;
      if (_cat == 'Deseos') return i.isWishlist;
      return i.category == _cat;
    }).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Crear look')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TextField(controller: _name, decoration: const InputDecoration(hintText: 'Nombre del look (opcional)')),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            Expanded(child: _addBtn(Icons.photo_camera_outlined, 'Con foto', _addFromPhoto)),
            const SizedBox(width: 10),
            Expanded(child: _addBtn(Icons.storefront_outlined, 'En tiendas', _addFromStores)),
          ]),
        ),
        if (_busy && _status.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Row(children: [
              const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(width: 10),
              Expanded(child: Text(_status, style: const TextStyle(color: AppTheme.muted))),
            ]),
          ),
        if (_missing.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Wrap(spacing: 6, children: _missing.map((g) => Chip(label: Text('Sin foto: $g'), visualDensity: VisualDensity.compact)).toList()),
          ),
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            children: ['Todos', 'Deseos', 'Tops', 'Trajes', 'Pantalones Y Faldas', 'Abrigos', 'Zapatos', 'Accesorios']
                .map((c) => Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(c),
                        selected: _cat == c,
                        showCheckmark: false,
                        selectedColor: AppTheme.ink,
                        labelStyle: TextStyle(color: _cat == c ? Colors.white : AppTheme.ink),
                        onSelected: (_) => setState(() => _cat = c),
                      ),
                    ))
                .toList(),
          ),
        ),
        Expanded(
          child: pool.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(28),
                    child: Text('Agrega prendas con una foto o búscalas en tiendas con los botones de arriba.',
                        textAlign: TextAlign.center, style: TextStyle(color: AppTheme.muted)),
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.all(2),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, childAspectRatio: 0.7, mainAxisSpacing: 2, crossAxisSpacing: 2),
                  itemCount: items.length,
                  itemBuilder: (_, i) => ItemTile(
                    item: items[i],
                    selectMode: true,
                    selected: _sel.contains(items[i].id),
                    onTap: () => setState(() => _sel.contains(items[i].id) ? _sel.remove(items[i].id) : _sel.add(items[i].id)),
                  ),
                ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              FilledButton.icon(
                onPressed: _busy ? null : _generate,
                icon: _busy
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Icon(Icons.auto_awesome),
                label: Text(_busy ? 'Un momento...' : 'Generar con IA (${_sel.length})'),
              ),
              TextButton(
                onPressed: _busy ? null : () => _makeBoard(),
                child: const Text('Crear tablero sin IA', style: TextStyle(color: AppTheme.ink)),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _addBtn(IconData icon, String label, VoidCallback onTap) {
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
      onPressed: _busy ? null : onTap,
      icon: Icon(icon, size: 20),
      label: Text(label),
    );
  }

  Widget _preview() {
    final r = _result!;
    return Scaffold(
      appBar: AppBar(title: const Text('Tu look')),
      body: Column(children: [
        Expanded(
          child: Container(
            width: double.infinity,
            color: AppTheme.tile,
            child: Image.memory(r.bytes, fit: BoxFit.contain),
          ),
        ),
        if (_note != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Text(_note!, textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
          ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              Expanded(child: OutlinedButton(onPressed: _busy ? null : () => setState(() => _result = null), child: const Text('Volver'))),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: _busy
                      ? null
                      : () async {
                          setState(() => _result = null);
                          await _generate();
                        },
                  child: FittedBox(fit: BoxFit.scaleDown, child: Text(r.method == 'tablero' ? 'Probar con IA' : 'Regenerar', maxLines: 1)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: FilledButton(onPressed: _save, child: const Text('Guardar'))),
            ]),
          ),
        ),
      ]),
    );
  }
}
