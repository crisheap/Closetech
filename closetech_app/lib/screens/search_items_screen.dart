import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/config.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../providers/app_state.dart';
import '../services/link_service.dart';
import '../services/store_service.dart';
import '../widgets/common.dart';
import 'add_flows.dart';

class SearchItemsScreen extends StatefulWidget {
  final String? initialQuery;
  final bool pickForLook;
  const SearchItemsScreen({super.key, this.initialQuery, this.pickForLook = false});
  @override
  State<SearchItemsScreen> createState() => _SearchItemsScreenState();
}

class _SearchItemsScreenState extends State<SearchItemsScreen> {
  late final TextEditingController _q = TextEditingController(text: widget.initialQuery ?? '');
  final _url = TextEditingController();
  final _name = TextEditingController();
  final _brand = TextEditingController();
  String _cat = 'Tops';
  bool _toWishlist = true;
  Uint8List? _img;
  String _price = '';
  bool _loadingLink = false;

  StoreSearchResult? _res;
  bool _searching = false;
  bool _saving = false;
  final Set<int> _picked = {};
  final List<String> _savedIds = [];

  @override
  void initState() {
    super.initState();
    if ((widget.initialQuery ?? '').trim().isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _search());
    }
  }

  @override
  void dispose() {
    _q.dispose();
    _url.dispose();
    _name.dispose();
    _brand.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _q.text.trim();
    if (q.isEmpty) return;
    FocusScope.of(context).unfocus();
    final app = context.read<AppState>();
    setState(() {
      _searching = true;
      _res = null;
      _picked.clear();
      _cat = AppConfig.guessCategory(q);
    });
    final r = await app.stores.search(q);
    if (!mounted) return;
    setState(() {
      _res = r;
      _searching = false;
    });
  }

  Future<ClosetItem?> _saveProduct(StoreProduct p, {required bool wishlist}) async {
    final app = context.read<AppState>();
    return app.addItemFromProduct(p, category: _cat, wishlist: wishlist);
  }

  void _openProduct(StoreProduct p) {
    var cat = _cat;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                height: 260,
                width: double.infinity,
                color: AppTheme.tile,
                padding: const EdgeInsets.all(10),
                child: NetImg(p.imageUrl),
              ),
              const SizedBox(height: 12),
              Text(p.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text([p.store, if (p.price.isNotEmpty) p.price].join('  ·  '), style: const TextStyle(color: AppTheme.muted)),
              const SizedBox(height: 10),
              Row(children: [
                const Text('Categoría: '),
                categoryDropdown(cat, (v) => setSheet(() => cat = v)),
              ]),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: () async {
                  Navigator.pop(ctx);
                  await _saveFromSheet(p, cat, wishlist: true);
                },
                icon: const Icon(Icons.favorite_border),
                label: const Text('Guardar en Deseos'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  Navigator.pop(ctx);
                  await _saveFromSheet(p, cat, wishlist: false);
                },
                icon: const Icon(Icons.checkroom),
                label: const Text('Agregar a mi clóset'),
              ),
              if (p.url.isNotEmpty)
                TextButton.icon(
                  onPressed: () => openUrl(context, Uri.parse(p.url)),
                  icon: const Icon(Icons.open_in_new, size: 18),
                  label: const Text('Ver en la tienda'),
                ),
            ]),
          ),
        ),
      ),
    );
  }

  Future<void> _saveFromSheet(StoreProduct p, String cat, {required bool wishlist}) async {
    setState(() => _saving = true);
    _cat = cat;
    final it = await _saveProduct(p, wishlist: wishlist);
    if (!mounted) return;
    setState(() => _saving = false);
    if (it != null) _savedIds.add(it.id);
    snack(context, wishlist ? 'Guardado en Deseos' : 'Agregado a tu clóset');
    if (widget.pickForLook && it != null) Navigator.pop(context, List<String>.of(_savedIds));
  }

  Future<void> _usePicked() async {
    final res = _res;
    if (res == null || _picked.isEmpty) return;
    setState(() => _saving = true);
    final ids = <String>[..._savedIds];
    for (final i in _picked) {
      final it = await _saveProduct(res.products[i], wishlist: true);
      if (it != null) ids.add(it.id);
    }
    if (!mounted) return;
    setState(() => _saving = false);
    Navigator.pop(context, ids);
  }

  Future<void> _import() async {
    if (_url.text.trim().isEmpty) return;
    setState(() => _loadingLink = true);
    final app = context.read<AppState>();
    final p = await app.links.preview(_url.text.trim());
    Uint8List? b;
    if (p?.imageUrl != null) b = await app.links.downloadImage(p!.imageUrl!);
    if (!mounted) return;
    setState(() {
      _loadingLink = false;
      if (p?.title != null && _name.text.isEmpty) _name.text = p!.title!;
      if (p?.site != null && _brand.text.isEmpty) _brand.text = p!.site!;
      if (p?.title != null) _cat = AppConfig.guessCategory(p!.title!);
      _price = p?.price ?? '';
      _img = b;
    });
    if (p == null) snack(context, 'No pude leer el enlace. Escribe el nombre manualmente.');
  }

  Future<void> _saveLink() async {
    if (_name.text.trim().isEmpty) {
      snack(context, 'Ponle un nombre al artículo');
      return;
    }
    final app = context.read<AppState>();
    final wishlist = widget.pickForLook ? true : _toWishlist;
    final it = await app.addItem(
      name: _name.text.trim(),
      brand: _brand.text.trim(),
      category: _cat,
      price: _price,
      image: _img,
      ext: _img == null ? 'jpg' : LinkService.extOf(_img!),
      sourceUrl: _url.text.trim().isEmpty ? null : _url.text.trim(),
      wishlist: wishlist,
    );
    if (!mounted) return;
    snack(context, wishlist ? 'Guardado en Deseos' : 'Agregado a tu clóset');
    Navigator.pop(context, widget.pickForLook ? <String>[..._savedIds, it.id] : null);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final res = _res;
    return Scaffold(
      appBar: AppBar(title: Text(widget.pickForLook ? 'Prendas de tiendas' : 'Buscar artículos')),
      body: Stack(children: [
        ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 100), children: [
          TextField(
            controller: _q,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _search(),
            decoration: InputDecoration(
              hintText: 'Ej: camisa de lino blanca',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(icon: const Icon(Icons.arrow_forward), onPressed: _search),
            ),
          ),
          if (app.ai.serperKey.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'Buscando en tiendas colombianas. Para ver TODO Google Shopping agrega una API key de Serper en Perfil > ajustes.',
                style: TextStyle(color: AppTheme.muted, fontSize: 12),
              ),
            ),
          if (_searching)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
          else if (res != null) ...[
            const SizedBox(height: 10),
            if (res.products.isEmpty) ...[
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: Text('Ninguna tienda devolvió resultados. Prueba con otras palabras (ej. "camisa blanca").',
                    style: TextStyle(color: AppTheme.muted)),
              ),
              OutlinedButton.icon(
                onPressed: () => openShopping(context, _q.text.trim()),
                icon: const Icon(Icons.shopping_bag_outlined),
                label: const Text('Buscar en Google Shopping'),
              ),
            ] else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2, childAspectRatio: 0.62, mainAxisSpacing: 12, crossAxisSpacing: 12),
                itemCount: res.products.length,
                itemBuilder: (_, i) => _productCard(res.products[i], i),
              ),
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final e in res.status.entries)
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text('${e.key}: ${e.value}', style: const TextStyle(fontSize: 11)),
                ),
            ]),
          ],
          const SizedBox(height: 18),
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('¿Tienes el enlace del producto?', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              subtitle: const Text('Pégalo y lo guardamos con su foto.', style: TextStyle(color: AppTheme.muted)),
              children: [
                const SizedBox(height: 8),
                TextField(
                  controller: _url,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(
                    hintText: 'https://tienda.com/producto',
                    suffixIcon: _loadingLink
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)))
                        : IconButton(icon: const Icon(Icons.download), onPressed: _import),
                  ),
                  onSubmitted: (_) => _import(),
                ),
                if (_img != null)
                  Container(
                      height: 180,
                      margin: const EdgeInsets.only(top: 12),
                      color: AppTheme.tile,
                      padding: const EdgeInsets.all(8),
                      child: Image.memory(_img!, fit: BoxFit.contain)),
                const SizedBox(height: 12),
                TextField(controller: _name, decoration: const InputDecoration(hintText: 'Nombre')),
                const SizedBox(height: 10),
                TextField(controller: _brand, decoration: const InputDecoration(hintText: 'Marca / tienda')),
                const SizedBox(height: 10),
                Row(children: [
                  const Text('Categoría: '),
                  categoryDropdown(_cat, (v) => setState(() => _cat = v)),
                ]),
                if (!widget.pickForLook)
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: true, label: Text('A Deseos'), icon: Icon(Icons.favorite_border)),
                      ButtonSegment(value: false, label: Text('A mi clóset'), icon: Icon(Icons.checkroom)),
                    ],
                    selected: {_toWishlist},
                    onSelectionChanged: (s) => setState(() => _toWishlist = s.first),
                  ),
                const SizedBox(height: 14),
                FilledButton(onPressed: _saveLink, child: const Text('Guardar artículo')),
              ],
            ),
          ),
        ]),
        if (_saving)
          Positioned.fill(
            child: Container(
              color: Colors.black26,
              child: const Center(child: CircularProgressIndicator()),
            ),
          ),
        if (widget.pickForLook && _picked.isNotEmpty)
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: SafeArea(
              child: FilledButton(
                onPressed: _saving ? null : _usePicked,
                child: Text('Usar ${_picked.length} en mi look'),
              ),
            ),
          ),
      ]),
    );
  }

  Widget _productCard(StoreProduct p, int i) {
    final picked = _picked.contains(i);
    return GestureDetector(
      onTap: () {
        if (widget.pickForLook) {
          setState(() => picked ? _picked.remove(i) : _picked.add(i));
        } else {
          _openProduct(p);
        }
      },
      onLongPress: widget.pickForLook ? () => _openProduct(p) : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Stack(children: [
            Positioned.fill(
              child: Container(color: AppTheme.tile, padding: const EdgeInsets.all(8), child: NetImg(p.imageUrl)),
            ),
            if (widget.pickForLook)
              Positioned(
                top: 8,
                right: 8,
                child: Icon(picked ? Icons.check_circle : Icons.circle_outlined, color: picked ? AppTheme.ink : Colors.black38),
              ),
            if (picked) Positioned.fill(child: Container(decoration: BoxDecoration(border: Border.all(color: AppTheme.ink, width: 2)))),
          ]),
        ),
        const SizedBox(height: 6),
        Text(p.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
        Text([p.store, if (p.price.isNotEmpty) p.price].join(' · '),
            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
      ]),
    );
  }
}
