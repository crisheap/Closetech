import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../providers/app_state.dart';
import '../widgets/common.dart';

class LookDetailScreen extends StatelessWidget {
  final String lookId;
  const LookDetailScreen({super.key, required this.lookId});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final look = app.lookById(lookId);
    if (look == null) return const Scaffold(body: SizedBox.shrink());
    final items = look.itemIds.map(app.itemById).whereType<ClosetItem>().toList();
    return Scaffold(
      appBar: AppBar(title: Text(look.name, overflow: TextOverflow.ellipsis)),
      body: ListView(children: [
        AspectRatio(aspectRatio: 0.8, child: LookThumb(look)),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            Text('Usado ${look.usedCount} ${look.usedCount == 1 ? 'vez' : 'veces'}', style: const TextStyle(color: AppTheme.muted)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            Expanded(
              child: FilledButton(
                onPressed: () async {
                  await app.markLookUsed(look);
                  if (context.mounted) snack(context, 'Marcado como usado');
                },
                child: const Text('Lo usé hoy'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                onPressed: () async {
                  final d = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime.now().subtract(const Duration(days: 1)), lastDate: DateTime.now().add(const Duration(days: 365)));
                  if (d != null) {
                    await app.planLook(d, look.id);
                    if (context.mounted) snack(context, 'Look planificado');
                  }
                },
                child: const Text('Planificar'),
              ),
            ),
          ]),
        ),
        if (items.isNotEmpty) sectionTitle('Prendas'),
        SizedBox(
          height: 130,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: items
                .map((i) => Container(
                      width: 100,
                      margin: const EdgeInsets.only(right: 8),
                      color: AppTheme.tile,
                      padding: const EdgeInsets.all(6),
                      child: FileImg(i.imageFile, fit: BoxFit.contain),
                    ))
                .toList(),
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextButton(
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (_) => AlertDialog(
                  title: const Text('¿Eliminar este look?'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
                    TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Eliminar')),
                  ],
                ),
              );
              if (ok == true) {
                await app.deleteLook(look);
                if (context.mounted) Navigator.pop(context);
              }
            },
            child: const Text('Eliminar look', style: TextStyle(color: Colors.red)),
          ),
        ),
      ]),
    );
  }
}
