import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/config.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../providers/app_state.dart';
import '../widgets/common.dart';
import 'add_flows.dart';
import 'digitize_screen.dart';

class ClosetScreen extends StatefulWidget {
  const ClosetScreen({super.key});
  @override
  State<ClosetScreen> createState() => _ClosetScreenState();
}

class _ClosetScreenState extends State<ClosetScreen> {
  bool _wish = false;
  String _cat = 'Todos';
  String _sort = 'Más recientes';
  String _query = '';
  bool _search = false;
  bool _select = false;
  final Set<String> _sel = {};

  List<ClosetItem> _filtered(AppState app) {
    var l = _wish ? app.wishlist : app.closet;
    if (_cat != 'Todos') l = l.where((i) => i.category == _cat).toList();
    if (_query.isNotEmpty) {
      final q = _query.toLowerCase();
      l = l.where((i) => i.name.toLowerCase().contains(q) || i.brand.toLowerCase().contains(q)).toList();
    }
    l = List.of(l);
    if (_sort == 'Más antiguos') l.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    if (_sort == 'Más usados') l.sort((a, b) => b.usedCount.compareTo(a.usedCount));
    return l;
  }

  void _openItem(AppState app, ClosetItem it) {
    final name = TextEditingController(text: it.name);
    final brand = TextEditingController(text: it.brand);
    String cat = it.category;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(height: 200, color: AppTheme.tile, padding: const EdgeInsets.all(10), width: double.infinity, child: FileImg(it.imageFile, fit: BoxFit.contain)),
              const SizedBox(height: 12),
              TextField(controller: name, decoration: const InputDecoration(hintText: 'Nombre')),
              const SizedBox(height: 8),
              TextField(controller: brand, decoration: const InputDecoration(hintText: 'Marca')),
              const SizedBox(height: 8),
              Align(alignment: Alignment.centerLeft, child: categoryDropdown(cat, (v) => setS(() => cat = v))),
              Text('Usada ${it.usedCount} ${it.usedCount == 1 ? 'vez' : 'veces'}', style: const TextStyle(color: AppTheme.muted)),
              const SizedBox(height: 12),
              Row(children: [
                if (it.sourceUrl != null)
                  Expanded(child: OutlinedButton(onPressed: () => openUrl(context, Uri.parse(it.sourceUrl!)), child: const Text('Ver tienda'))),
                if (it.sourceUrl != null) const SizedBox(width: 8),
                if (it.isWishlist)
                  Expanded(
                      child: OutlinedButton(
                          onPressed: () async {
                            await app.moveWishlistToCloset(it);
                            if (ctx.mounted) Navigator.pop(ctx);
                          },
                          child: const Text('Ya lo tengo'))),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                    onPressed: () async {
                      await app.deleteItems([it.id]);
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Text('Eliminar'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: () async {
                      it.name = name.text.trim().isEmpty ? it.name : name.text.trim();
                      it.brand = brand.text.trim();
                      it.category = cat;
                      await app.updateItem(it);
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Text('Guardar'),
                  ),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final items = _filtered(app);
    final drafts = app.drafts.length;
    return SafeArea(
      bottom: false,
      child: Stack(children: [
        Column(children: [
          Row(children: [
            Expanded(child: _tab('Clóset', !_wish, () => setState(() => _wish = false))),
            Expanded(child: _tab('Deseos', _wish, () => setState(() => _wish = true))),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
            child: Row(children: [
              PopupMenuButton<String>(
                onSelected: (v) => setState(() => _sort = v),
                itemBuilder: (_) => ['Más recientes', 'Más antiguos', 'Más usados'].map((e) => PopupMenuItem(value: e, child: Text(e))).toList(),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [Text(_sort, style: const TextStyle(fontSize: 17)), const Icon(Icons.keyboard_arrow_down)]),
                  Text('${items.length} artículos', style: const TextStyle(color: AppTheme.muted)),
                ]),
              ),
              const Spacer(),
              IconButton(icon: const Icon(Icons.search), onPressed: () => setState(() { _search = !_search; if (!_search) _query = ''; })),
              TextButton(
                onPressed: () async {
                  if (_select && _sel.isNotEmpty) {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (_) => AlertDialog(
                        title: Text('¿Eliminar ${_sel.length} artículos?'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
                          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Eliminar')),
                        ],
                      ),
                    );
                    if (ok == true) await app.deleteItems(_sel);
                  }
                  setState(() {
                    _select = !_select;
                    _sel.clear();
                  });
                },
                child: Text(_select ? (_sel.isEmpty ? 'Cancelar' : 'Eliminar') : 'Seleccionar', style: const TextStyle(color: AppTheme.ink, fontSize: 16)),
              ),
            ]),
          ),
          if (_search)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: TextField(autofocus: true, decoration: const InputDecoration(hintText: 'Buscar prenda o marca'), onChanged: (v) => setState(() => _query = v)),
            ),
          SizedBox(
            height: 56,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              children: ['Todos', ...AppConfig.categories]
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
            child: items.isEmpty
                ? Center(child: Text(_wish ? 'Tu lista de deseos está vacía' : 'Tu clóset está vacío.\nUsa el botón + para agregar prendas.', textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.muted)))
                : GridView.builder(
                    padding: const EdgeInsets.only(bottom: 170, top: 4),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, childAspectRatio: 0.62, mainAxisSpacing: 2, crossAxisSpacing: 2),
                    itemCount: items.length,
                    itemBuilder: (_, i) {
                      final it = items[i];
                      return ItemTile(
                        item: it,
                        selectMode: _select,
                        selected: _sel.contains(it.id),
                        onTap: () {
                          if (_select) {
                            setState(() => _sel.contains(it.id) ? _sel.remove(it.id) : _sel.add(it.id));
                          } else {
                            _openItem(app, it);
                          }
                        },
                        onLongPress: () => setState(() {
                          _select = true;
                          _sel.add(it.id);
                        }),
                      );
                    },
                  ),
          ),
        ]),
        if (drafts > 0 && !_wish)
          Positioned(
            left: 16,
            right: 16,
            bottom: 100,
            child: Material(
              color: const Color(0xFF5F5F5F),
              borderRadius: BorderRadius.circular(30),
              child: InkWell(
                borderRadius: BorderRadius.circular(30),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(fullscreenDialog: true, builder: (_) => const DigitizeScreen())),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
                  child: Row(children: [
                    Text('$drafts artículos en borrador', style: const TextStyle(color: Colors.white, fontSize: 18)),
                    const Spacer(),
                    const Icon(Icons.chevron_right, color: Colors.white),
                  ]),
                ),
              ),
            ),
          ),
      ]),
    );
  }

  Widget _tab(String t, bool sel, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: Container(
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: sel ? AppTheme.ink : Colors.transparent, width: 2))),
          child: Text(t, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: sel ? AppTheme.ink : AppTheme.muted)),
        ),
      );
}
