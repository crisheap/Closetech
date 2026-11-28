import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/theme.dart';
import '../providers/app_state.dart';
import '../widgets/common.dart';
import '../widgets/idea_card.dart';
import 'search_items_screen.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});
  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  int _tab = 0;
  final _q = TextEditingController();

  void _search(String q) {
    if (q.trim().isEmpty) return;
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => SearchItemsScreen(initialQuery: q.trim())));
  }

  static const _brands = {
    'Zara': 'https://www.zara.com',
    'H&M': 'https://www.hm.com',
    'Nike': 'https://www.nike.com',
    'Adidas': 'https://www.adidas.com',
    'Gap': 'https://www.gap.com',
    'Mango': 'https://shop.mango.com',
    'Uniqlo': 'https://www.uniqlo.com',
    'Levi\'s': 'https://www.levi.com',
    'Pull&Bear': 'https://www.pullandbear.com',
    'Bershka': 'https://www.bershka.com',
    'Arturo Calle': 'https://www.arturocalle.com',
    'Studio F': 'https://www.studiof.com.co',
  };

  static const _banners = [
    ['Tendencias de temporada', 'chaquetas de temporada', Color(0xFFB7C0D8)],
    ['Básicos que combinan con todo', 'basicos ropa hombre mujer', Color(0xFFE5DCCB)],
    ['Zapatillas del momento', 'zapatillas tendencia', Color(0xFFD7E3D4)],
  ];

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return SafeArea(
      bottom: false,
      child: ListView(padding: const EdgeInsets.only(bottom: 130), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            controller: _q,
            textInputAction: TextInputAction.search,
            onSubmitted: _search,
            decoration: InputDecoration(
              hintText: 'Buscar prendas, looks, marcas...',
              prefixIcon: const Icon(Icons.search),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
            ),
          ),
        ),
        Row(children: [
          for (final e in ['Para ti', 'Top', 'Marcas'].asMap().entries)
            Expanded(
              child: InkWell(
                onTap: () => setState(() => _tab = e.key),
                child: Container(
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: _tab == e.key ? AppTheme.ink : Colors.black12, width: 2))),
                  child: Text(e.value, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: _tab == e.key ? AppTheme.ink : AppTheme.muted)),
                ),
              ),
            ),
        ]),
        if (_tab == 0) ...[
          sectionTitle('Exclusivo en Closetech'),
          SizedBox(
            height: 176,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: _banners
                  .map((b) => GestureDetector(
                        onTap: () => _search(b[1] as String),
                        child: Container(
                          width: 220,
                          margin: const EdgeInsets.only(right: 12),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(color: b[2] as Color, borderRadius: BorderRadius.circular(4)),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                            Text(b[0] as String, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                              decoration: BoxDecoration(color: AppTheme.ink, borderRadius: BorderRadius.circular(20)),
                              child: const Text('VER EN TIENDA', style: TextStyle(color: Colors.white, fontSize: 12)),
                            ),
                          ]),
                        ),
                      ))
                  .toList(),
            ),
          ),
          sectionTitle('Outfits para ti', trailing: app.ideasLoading
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
              : TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: AppTheme.ink),
                  onPressed: () async {
                    final err = await app.refreshIdeas();
                    if (err != null && context.mounted) snack(context, err);
                  },
                  icon: const Icon(Icons.auto_awesome, size: 18),
                  label: const Text('Generar con IA'),
                )),
          ...app.ideas.map((i) => IdeaCard(i)),
        ],
        if (_tab == 1) ...[
          sectionTitle('Lo más popular'),
          ...(List.of(app.ideas)..sort((a, b) => a.title.compareTo(b.title))).map((i) => IdeaCard(i)),
        ],
        if (_tab == 2) ...[
          sectionTitle('Tiendas y marcas'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _brands.entries
                  .map((b) => ActionChip(
                        label: Text(b.key, style: const TextStyle(fontSize: 15)),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        onPressed: () => openUrl(context, Uri.parse(b.value)),
                      ))
                  .toList(),
            ),
          ),
        ],
      ]),
    );
  }
}
