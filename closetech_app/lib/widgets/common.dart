import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../providers/app_state.dart';
import '../services/link_service.dart';

void snack(BuildContext c, String msg) {
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating));
}

Future<void> openUrl(BuildContext c, Uri uri) async {
  final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok && c.mounted) snack(c, 'No pude abrir el enlace');
}

Future<void> openShopping(BuildContext c, String query) =>
    openUrl(c, Uri.https('www.google.com', '/search', {'q': query, 'tbm': 'shop'}));

class FileImg extends StatelessWidget {
  final String? file;
  final BoxFit fit;
  final Widget? placeholder;
  const FileImg(this.file, {super.key, this.fit = BoxFit.cover, this.placeholder});

  @override
  Widget build(BuildContext context) {
    final ph = placeholder ?? const Center(child: Icon(Icons.checkroom, color: Colors.black26, size: 32));
    if (file == null) return ph;
    final p = context.read<AppState>().path(file);
    return Image.file(File(p!), fit: fit, gaplessPlayback: true, errorBuilder: (_, __, ___) => ph);
  }
}

class NetImg extends StatelessWidget {
  final String url;
  final BoxFit fit;
  const NetImg(this.url, {super.key, this.fit = BoxFit.contain});

  @override
  Widget build(BuildContext context) {
    return Image.network(
      url,
      fit: fit,
      headers: LinkService.headers,
      gaplessPlayback: true,
      errorBuilder: (_, __, ___) => const Center(child: Icon(Icons.broken_image_outlined, color: Colors.black26, size: 28)),
      loadingBuilder: (_, child, progress) => progress == null
          ? child
          : const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))),
    );
  }
}

class ItemTile extends StatelessWidget {
  final ClosetItem item;
  final bool selected;
  final bool selectMode;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  const ItemTile({super.key, required this.item, this.selected = false, this.selectMode = false, this.onTap, this.onLongPress});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Stack(children: [
            Positioned.fill(
              child: Container(
                color: AppTheme.tile,
                padding: const EdgeInsets.all(8),
                child: FileImg(item.imageFile, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: selectMode
                  ? Icon(selected ? Icons.check_circle : Icons.circle_outlined,
                      color: selected ? AppTheme.ink : Colors.black38)
                  : CircleAvatar(
                      radius: 11,
                      backgroundColor: const Color(0xFF8A7F78),
                      child: Text('${item.usedCount > 0 ? item.usedCount : 1}',
                          style: const TextStyle(color: Colors.white, fontSize: 11)),
                    ),
            ),
            if (selected)
              Positioned.fill(child: Container(decoration: BoxDecoration(border: Border.all(color: AppTheme.ink, width: 2)))),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: Text(item.brand.isEmpty ? 'Marca desconocida' : item.brand,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 2, 8, 8),
          child: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppTheme.muted)),
        ),
      ]),
    );
  }
}

class LookThumb extends StatelessWidget {
  final Look look;
  const LookThumb(this.look, {super.key});

  @override
  Widget build(BuildContext context) {
    if (look.imageFile != null) {
      return Container(color: AppTheme.tile, child: FileImg(look.imageFile, fit: BoxFit.cover));
    }
    final app = context.read<AppState>();
    final items = look.itemIds.map(app.itemById).whereType<ClosetItem>().take(4).toList();
    return Container(
      color: AppTheme.tile,
      padding: const EdgeInsets.all(10),
      child: items.isEmpty
          ? const Center(child: Icon(Icons.checkroom, color: Colors.black26, size: 36))
          : GridView.count(
              crossAxisCount: 2,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              children: items.map((i) => FileImg(i.imageFile, fit: BoxFit.contain)).toList(),
            ),
    );
  }
}

class OutfitGrid extends StatelessWidget {
  final List<ClosetItem> items;
  const OutfitGrid(this.items, {super.key});
  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 2,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      children: items.take(4).map((i) => FileImg(i.imageFile, fit: BoxFit.contain)).toList(),
    );
  }
}

Future<T?> showDarkSheet<T>(BuildContext context, Widget child) {
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: AppTheme.darkSheet,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (_) => SafeArea(child: child),
  );
}

class DarkButton extends StatelessWidget {
  final String label;
  final String? sub;
  final bool primary;
  final VoidCallback onTap;
  const DarkButton({super.key, required this.label, this.sub, this.primary = false, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: primary ? Colors.white : const Color(0xFF4A4A4A),
        borderRadius: BorderRadius.circular(32),
        child: InkWell(
          borderRadius: BorderRadius.circular(32),
          onTap: onTap,
          child: Container(
            height: 56,
            alignment: Alignment.center,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(label,
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: primary ? Colors.black : Colors.white)),
              if (sub != null) Text(sub!, style: const TextStyle(fontSize: 12, color: Colors.black45)),
            ]),
          ),
        ),
      ),
    );
  }
}

Future<void> showLoading(BuildContext c, String msg) {
  return showDialog(
    context: c,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(children: [
          const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3)),
          const SizedBox(width: 20),
          Expanded(child: Text(msg)),
        ]),
      ),
    ),
  );
}

Widget sectionTitle(String t, {Widget? trailing}) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text(t, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
        if (trailing != null) trailing,
      ]),
    );
