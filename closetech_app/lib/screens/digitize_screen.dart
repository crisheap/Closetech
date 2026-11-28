import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/app_state.dart';
import '../services/ai_service.dart';
import '../widgets/common.dart';
import 'add_flows.dart';

enum _St { loading, ready, error, added }

class _Card {
  String? existingId;
  String name;
  String brand;
  String category;
  String color;
  String description;
  Uint8List? bytes;
  String? imageFile;
  String ext = 'png';
  String? method;
  _St status;
  String? error;
  DetectedGarment? det;
  _Card({
    this.existingId,
    required this.name,
    this.brand = '',
    required this.category,
    this.color = '',
    this.description = '',
    this.bytes,
    this.imageFile,
    this.status = _St.loading,
    this.det,
  });
}

class DigitizeScreen extends StatefulWidget {
  final Uint8List? photo;
  final bool saveOriginalAsLook;
  const DigitizeScreen({super.key, this.photo, this.saveOriginalAsLook = false});
  @override
  State<DigitizeScreen> createState() => _DigitizeScreenState();
}

class _DigitizeScreenState extends State<DigitizeScreen> {
  final List<_Card> _cards = [];
  String? _fatal;
  bool _detecting = false;
  late final AppState _app;
  final List<String> _addedIds = [];

  @override
  void initState() {
    super.initState();
    _app = context.read<AppState>();
    if (widget.photo == null) {
      for (final d in _app.drafts) {
        _cards.add(_Card(
            existingId: d.id,
            name: d.name,
            brand: d.brand,
            category: d.category,
            color: d.color,
            description: d.description,
            imageFile: d.imageFile,
            status: _St.ready));
      }
    } else {
      _run();
    }
  }

  Future<void> _run() async {
    setState(() {
      _detecting = true;
      _fatal = null;
    });
    try {
      final found = await _app.ai.detectGarments(widget.photo!);
      if (!mounted) return;
      if (found.isEmpty) {
        setState(() {
          _detecting = false;
          _fatal = 'No encontré prendas visibles en la foto. Prueba con otra donde se vea mejor la ropa.';
        });
        return;
      }
      setState(() {
        _detecting = false;
        for (final g in found) {
          _cards.add(_Card(name: g.name, category: g.category, color: g.color, description: g.description, det: g));
        }
      });
      for (final c in List.of(_cards)) {
        await _digitize(c);
        if (!mounted) return;
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _detecting = false;
        _fatal = aiErrorText(e);
      });
    }
  }

  Future<void> _digitize(_Card c) async {
    if (c.det == null || widget.photo == null) return;
    setState(() {
      c.status = _St.loading;
      c.error = null;
    });
    try {
      final img = await _app.ai.digitizeGarment(widget.photo!, c.det!);
      c.bytes = img.bytes;
      c.ext = img.ext;
      c.method = img.method;
      c.status = _St.ready;
    } catch (e) {
      c.status = _St.error;
      c.error = aiErrorText(e);
    }
    if (mounted) setState(() {});
  }

  Future<void> _add(_Card c) async {
    if (c.status != _St.ready) return;
    if (c.existingId != null) {
      final it = _app.itemById(c.existingId!);
      if (it != null) await _app.confirmDraft(it, name: c.name, brand: c.brand, category: c.category);
      _addedIds.add(c.existingId!);
    } else {
      final it = await _app.addItem(
          name: c.name, brand: c.brand, category: c.category, color: c.color, description: c.description, image: c.bytes, ext: c.ext);
      _addedIds.add(it.id);
    }
    if (mounted) setState(() => c.status = _St.added);
  }

  Future<void> _addAll() async {
    for (final c in _cards.where((c) => c.status == _St.ready).toList()) {
      await _add(c);
    }
    if (mounted) {
      snack(context, 'Prendas agregadas a tu clóset');
      await _finish();
    }
  }

  Future<void> _remove(_Card c) async {
    if (c.existingId != null) await _app.deleteItems([c.existingId!]);
    setState(() => _cards.remove(c));
  }

  Future<void> _finish() async {
    final pending = _cards.where((c) => c.status == _St.ready && c.existingId == null).toList();
    for (final c in pending) {
      await _app.addItem(
          name: c.name, brand: c.brand, category: c.category, color: c.color, description: c.description, image: c.bytes, ext: c.ext, draft: true);
    }
    for (final c in _cards.where((c) => c.existingId != null && c.status == _St.ready)) {
      final it = _app.itemById(c.existingId!);
      if (it != null) {
        it.name = c.name;
        it.brand = c.brand;
        it.category = c.category;
      }
    }
    if (widget.saveOriginalAsLook && widget.photo != null && _cards.any((c) => c.status == _St.added)) {
      await _app.addLook(name: 'Look ${_app.data.looks.length + 1}', image: widget.photo, ext: 'jpg', itemIds: _addedIds);
    }
    await _app.save();

    if (mounted) Navigator.of(context).pop(List<String>.of(_addedIds));
  }

  @override
  Widget build(BuildContext context) {
    final readyCount = _cards.where((c) => c.status == _St.ready).length;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _finish();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF161616),
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(children: [
                CircleAvatar(
                  backgroundColor: Colors.white12,
                  child: IconButton(icon: const Icon(Icons.close, color: Colors.white), onPressed: _finish),
                ),
                const Spacer(),
                if (readyCount > 0)
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                        backgroundColor: Colors.white, foregroundColor: Colors.black, minimumSize: const Size(0, 48)),
                    onPressed: _addAll,
                    icon: const Icon(Icons.check),
                    label: const Text('Agregar Todo'),
                  ),
              ]),
            ),
            Expanded(
              child: _detecting
                  ? const Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        CircularProgressIndicator(color: Colors.white),
                        SizedBox(height: 18),
                        Text('Analizando tu foto...', style: TextStyle(color: Colors.white70)),
                      ]),
                    )
                  : _fatal != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(28),
                            child: Column(mainAxisSize: MainAxisSize.min, children: [
                              Text(_fatal!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
                              const SizedBox(height: 16),
                              if (widget.photo != null)
                                OutlinedButton(
                                  style: OutlinedButton.styleFrom(foregroundColor: Colors.white, minimumSize: const Size(140, 46)),
                                  onPressed: _run,
                                  child: const Text('Reintentar'),
                                ),
                            ]),
                          ),
                        )
                      : _cards.isEmpty
                          ? const Center(child: Text('No hay prendas en borrador', style: TextStyle(color: Colors.white54)))
                          : ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: _cards.length,
                              itemBuilder: (_, i) => _cardView(_cards[i]),
                            ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _cardView(_Card c) {
    final added = c.status == _St.added;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: TextFormField(
              key: ValueKey('n${c.hashCode}'),
              initialValue: c.name,
              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600),
              decoration: const InputDecoration(
                  filled: false, border: InputBorder.none, suffixIcon: Icon(Icons.edit, color: Colors.white54, size: 18)),
              onChanged: (v) => c.name = v,
            ),
          ),
          IconButton(
            style: IconButton.styleFrom(backgroundColor: Colors.white12),
            icon: const Icon(Icons.delete_outline, color: Colors.white),
            onPressed: () => _remove(c),
          ),
        ]),
        Container(
          color: const Color(0xFF3A3A3A),
          padding: const EdgeInsets.all(12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(
              width: 120,
              height: 140,
              child: Container(
                color: const Color(0xFF555555),
                alignment: Alignment.center,
                child: c.status == _St.loading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : c.bytes != null
                        ? Image.memory(c.bytes!, fit: BoxFit.contain)
                        : FileImg(c.imageFile, fit: BoxFit.contain),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                TextFormField(
                  key: ValueKey('b${c.hashCode}'),
                  initialValue: c.brand,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(
                      filled: false, hintText: 'Agregar marca', hintStyle: TextStyle(color: Colors.white38), border: UnderlineInputBorder()),
                  onChanged: (v) => c.brand = v,
                ),
                const SizedBox(height: 10),
                categoryDropdown(c.category, (v) => setState(() => c.category = v), dark: true),
                const SizedBox(height: 10),
                if (c.status == _St.error)
                  Text(c.error ?? 'Error', maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
                if (c.status == _St.ready && c.method != null && c.existingId == null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      c.method == 'recorte' ? 'Recortada de tu foto' : 'Imagen creada con IA',
                      style: const TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                  ),
                Row(children: [
                  if (c.det != null && widget.photo != null)
                    Expanded(
                      child: _pill(Icons.refresh, 'Retry', c.status == _St.loading ? null : () => _digitize(c)),
                    ),
                  if (c.det != null && widget.photo != null) const SizedBox(width: 8),
                  Expanded(
                    child: _pill(added ? Icons.check_circle : Icons.check, added ? 'Agregado' : 'Agregar',
                        c.status == _St.ready ? () => _add(c) : null),
                  ),
                ]),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _pill(IconData i, String t, VoidCallback? onTap) {
    return Material(
      color: const Color(0xFF2A2A2A),
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(i, size: 16, color: onTap == null ? Colors.white30 : Colors.white),
            const SizedBox(width: 4),
            Flexible(child: Text(t, style: TextStyle(color: onTap == null ? Colors.white30 : Colors.white, fontSize: 13))),
          ]),
        ),
      ),
    );
  }
}
