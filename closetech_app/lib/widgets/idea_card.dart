import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../providers/app_state.dart';
import '../screens/create_look_screen.dart';
import '../services/store_service.dart';
import 'common.dart';

class IdeaCard extends StatelessWidget {
  final OutfitIdea idea;
  const IdeaCard(this.idea, {super.key});

  IconData _icon(String c) {
    switch (c) {
      case 'Zapatos':
        return Icons.ice_skating;
      case 'Abrigos':
        return Icons.dry_cleaning;
      case 'Pantalones Y Faldas':
        return Icons.straighten;
      case 'Accesorios':
        return Icons.watch;
      default:
        return Icons.checkroom;
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 0, 20, 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppTheme.tile, borderRadius: BorderRadius.circular(20)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(idea.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
            child: Text(idea.occasion, style: const TextStyle(fontSize: 12)),
          ),
        ]),
        const SizedBox(height: 10),
        ...idea.items.map((i) => FutureBuilder<StoreProduct?>(
              future: app.stores.firstProduct(i.query.isEmpty ? i.name : i.query),
              builder: (context, snap) {
                final p = snap.data;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                      clipBehavior: Clip.antiAlias,
                      padding: const EdgeInsets.all(3),
                      child: p != null
                          ? NetImg(p.imageUrl)
                          : snap.connectionState == ConnectionState.waiting
                              ? const Center(child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)))
                              : Icon(_icon(i.category), size: 22, color: AppTheme.muted),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(i.name),
                        if (p != null)
                          Text([p.store, if (p.price.isNotEmpty) p.price].join(' · '),
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
                      ]),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(visualDensity: VisualDensity.compact, foregroundColor: AppTheme.ink),
                      onPressed: () => p != null && p.url.isNotEmpty ? openUrl(context, Uri.parse(p.url)) : openShopping(context, i.query),
                      icon: const Icon(Icons.shopping_bag_outlined, size: 18),
                      label: const Text('Comprar'),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Guardar en deseos',
                      icon: const Icon(Icons.favorite_border, size: 20),
                      onPressed: () async {
                        if (p != null) {
                          await app.addItemFromProduct(p, category: i.category, wishlist: true);
                        } else {
                          await app.addItem(
                              name: i.name,
                              category: i.category,
                              wishlist: true,
                              sourceUrl: Uri.https('www.google.com', '/search', {'q': i.query, 'tbm': 'shop'}).toString());
                        }
                        if (context.mounted) snack(context, 'Guardado en Deseos');
                      },
                    ),
                  ]),
                );
              },
            )),
        const SizedBox(height: 8),
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(44)),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => CreateLookScreen(initialName: idea.title, ideaItems: idea.items),
          )),
          icon: const Icon(Icons.auto_awesome, size: 18),
          label: const Text('Probar en mí'),
        ),
      ]),
    );
  }
}
