import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../providers/app_state.dart';
import '../widgets/common.dart';
import 'look_detail_screen.dart';
import 'profile_form_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _trips = false;
  bool _usedOnly = false;
  bool _newest = true;
  bool _search = false;
  String _q = '';

  static const _months = ['Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun', 'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic'];

  void _settings(AppState app) {
    final key = TextEditingController(text: app.ai.apiKey);
    final serper = TextEditingController(text: app.ai.serperKey);
    final textModel = TextEditingController(text: app.ai.textModelPref);
    final imageModel = TextEditingController(text: app.ai.imageModelPref);
    final stores = TextEditingController(text: app.ai.extraStoresRaw);
    String diag = '';
    bool testing = false;

    Widget label(String t) => Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 6),
          child: Text(t, style: const TextStyle(fontWeight: FontWeight.w600)),
        );
    Widget hint(String t) => Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(t, style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
        );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Ajustes', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              label('API key de IA (Google Gemini)'),
              TextField(controller: key, obscureText: true, decoration: const InputDecoration(hintText: 'AIza...')),
              hint('Consíguela gratis en aistudio.google.com/apikey'),
              label('API key de Serper (opcional)'),
              TextField(controller: serper, obscureText: true, decoration: const InputDecoration(hintText: 'Para buscar en todo Google Shopping')),
              hint('serper.dev: 2.500 consultas de prueba sin tarjeta. Sin esta clave solo se buscan las tiendas de abajo.'),
              label('Modelo de texto (opcional)'),
              TextField(controller: textModel, decoration: const InputDecoration(hintText: 'gemini-3.8-flash')),
              label('Modelo de imágenes (opcional)'),
              TextField(controller: imageModel, decoration: const InputDecoration(hintText: 'gemini-3.1-flash-image')),
              hint('Si deja de funcionar un modelo, la app prueba otros sola. Aquí puedes forzar uno.'),
              label('Tiendas extra (una por línea)'),
              TextField(
                controller: stores,
                minLines: 2,
                maxLines: 5,
                decoration: const InputDecoration(hintText: 'www.mitienda.com\nZara|www.zara.com'),
              ),
              hint('Funcionan las tiendas hechas con VTEX o Shopify. Las demás se omiten solas.'),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () async {
                  await app.ai.saveKey(key.text);
                  await app.ai.saveSerperKey(serper.text);
                  await app.ai.saveModels(text: textModel.text, image: imageModel.text);
                  await app.ai.saveExtraStores(stores.text);
                  app.stores.clearCache();
                  if (ctx.mounted) Navigator.pop(ctx);
                  if (mounted) snack(context, 'Ajustes guardados');
                },
                child: const Text('Guardar ajustes'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: testing
                    ? null
                    : () async {
                        setSheet(() {
                          testing = true;
                          diag = 'Probando...';
                        });
                        await app.ai.saveKey(key.text);
                        await app.ai.saveModels(text: textModel.text, image: imageModel.text);
                        final r = await app.ai.diagnose();
                        setSheet(() {
                          testing = false;
                          diag = r;
                        });
                      },
                child: const Text('Probar la IA'),
              ),
              if (diag.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(diag, style: const TextStyle(fontSize: 12)),
                ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  app.logout();
                },
                child: const Text('Cerrar sesión'),
              ),
              TextButton(
                onPressed: () async {
                  final ok = await showDialog<bool>(
                    context: ctx,
                    builder: (dctx) => AlertDialog(
                      title: const Text('¿Eliminar tu cuenta y todos tus datos?'),
                      content: const Text('Esta acción no se puede deshacer.'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(dctx, false), child: const Text('Cancelar')),
                        TextButton(onPressed: () => Navigator.pop(dctx, true), child: const Text('Eliminar')),
                      ],
                    ),
                  );
                  if (ok == true) {
                    if (ctx.mounted) Navigator.pop(ctx);
                    await app.deleteAccount();
                  }
                },
                child: const Text('Eliminar cuenta', style: TextStyle(color: Colors.red)),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  void _newTrip(AppState app) {
    final name = TextEditingController();
    final sel = <String>{};
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Nuevo viaje', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            TextField(controller: name, decoration: const InputDecoration(hintText: 'Destino o nombre del viaje')),
            const SizedBox(height: 10),
            const Text('Looks para la maleta'),
            SizedBox(
              height: 180,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: app.data.looks
                    .map((l) => GestureDetector(
                          onTap: () => setS(() => sel.contains(l.id) ? sel.remove(l.id) : sel.add(l.id)),
                          child: Container(
                            width: 110,
                            margin: const EdgeInsets.all(4),
                            decoration: BoxDecoration(border: Border.all(color: sel.contains(l.id) ? AppTheme.ink : Colors.transparent, width: 3)),
                            child: LookThumb(l),
                          ),
                        ))
                    .toList(),
              ),
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: () async {
                if (name.text.trim().isEmpty) return;
                await app.addTrip(name.text.trim(), sel.toList());
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Guardar viaje'),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final p = app.profile!;
    var looks = List<Look>.of(app.data.looks);
    if (_usedOnly) looks = looks.where((l) => l.usedCount > 0).toList();
    if (_q.isNotEmpty) looks = looks.where((l) => l.name.toLowerCase().contains(_q.toLowerCase())).toList();
    if (!_newest) looks = looks.reversed.toList();
    final avatars = app.data.looks.where((l) => l.aiGenerated).length;
    return SafeArea(
      bottom: false,
      child: ListView(padding: const EdgeInsets.only(bottom: 130), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 12, 0),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            const Text('Perfil', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600)),
            IconButton(icon: const Icon(Icons.settings_outlined, size: 30), onPressed: () => _settings(app)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Row(children: [
            Stack(clipBehavior: Clip.none, children: [
              ClipOval(child: SizedBox(width: 96, height: 96, child: FileImg(p.faceFile))),
              Positioned(
                right: -4,
                bottom: -4,
                child: Container(
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3)),
                  child: ClipOval(child: SizedBox(width: 38, height: 38, child: FileImg(p.bodyFile, fit: BoxFit.cover))),
                ),
              ),
            ]),
            const SizedBox(width: 20),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.name, style: const TextStyle(fontSize: 20)),
                const SizedBox(height: 8),
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  _stat('${app.data.looks.length}', 'looks'),
                  _stat('$avatars', 'avatares'),
                  _stat('${app.closet.length}', 'artículos'),
                ]),
              ]),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('0 seguidores   0 siguiendo', style: TextStyle(fontSize: 16)),
            Text('Miembro desde ${_months[p.createdAt.month - 1]} \'${p.createdAt.year % 100}', style: const TextStyle(color: AppTheme.muted)),
            if (p.heightCm != null || p.weightKg != null)
              Text([if (p.heightCm != null) '${p.heightCm!.round()} cm', if (p.weightKg != null) '${p.weightKg!.round()} kg', if (p.gender.isNotEmpty) p.gender].join(' · '),
                  style: const TextStyle(color: AppTheme.muted)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Row(children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4))),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProfileFormScreen(editing: true))),
                child: const Text('Editar perfil'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4))),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: '${p.name} en Closetech: ${app.data.looks.length} looks, ${app.closet.length} prendas'));
                  if (mounted) snack(context, 'Resumen del perfil copiado');
                },
                child: const Text('Compartir perfil'),
              ),
            ),
          ]),
        ),
        Row(children: [
          Expanded(child: _tab('Looks', !_trips, () => setState(() => _trips = false))),
          Expanded(child: _tab('Viajes', _trips, () => setState(() => _trips = true))),
        ]),
        if (!_trips) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 8, 0),
            child: Row(children: [
              InkWell(
                onTap: () => setState(() => _newest = !_newest),
                child: Row(children: [Text(_newest ? 'Más recientes' : 'Más antiguos', style: const TextStyle(fontSize: 17)), const Icon(Icons.keyboard_arrow_down)]),
              ),
              const Spacer(),
              IconButton(icon: const Icon(Icons.search), onPressed: () => setState(() { _search = !_search; if (!_search) _q = ''; })),
            ]),
          ),
          if (_search)
            Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: TextField(decoration: const InputDecoration(hintText: 'Buscar look'), onChanged: (v) => setState(() => _q = v))),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: Wrap(spacing: 8, children: [
              ActionChip(
                avatar: const Icon(Icons.add, size: 18),
                label: const Text('Agregar Lookbook'),
                onPressed: () => snack(context, 'Pronto: agrupa tus looks en lookbooks'),
              ),
              FilterChip(label: const Text('Looks usados'), selected: _usedOnly, onSelected: (v) => setState(() => _usedOnly = v)),
            ]),
          ),
          if (looks.isEmpty)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: Text('Aún no tienes looks.\nUsa el botón + > Agregar look.', textAlign: TextAlign.center, style: TextStyle(color: AppTheme.muted))))
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, childAspectRatio: 0.6, mainAxisSpacing: 2, crossAxisSpacing: 2),
              itemCount: looks.length,
              itemBuilder: (_, i) => GestureDetector(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LookDetailScreen(lookId: looks[i].id))),
                child: LookThumb(looks[i]),
              ),
            ),
        ] else ...[
          Padding(
            padding: const EdgeInsets.all(16),
            child: OutlinedButton.icon(onPressed: () => _newTrip(app), icon: const Icon(Icons.add), label: const Text('Nuevo viaje')),
          ),
          if (app.data.trips.isEmpty)
            const Padding(padding: EdgeInsets.all(30), child: Center(child: Text('Planea qué llevar en tu próximo viaje', style: TextStyle(color: AppTheme.muted)))),
          ...app.data.trips.map((t) => ListTile(
                leading: const Icon(Icons.luggage_outlined),
                title: Text(t.name),
                subtitle: Text('${t.lookIds.length} looks'),
                trailing: IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => app.deleteTrip(t)),
                onTap: () {
                  final ls = t.lookIds.map(app.lookById).whereType<Look>().toList();
                  showModalBottomSheet(
                    context: context,
                    builder: (_) => SizedBox(
                      height: 280,
                      child: ls.isEmpty
                          ? const Center(child: Text('Este viaje no tiene looks'))
                          : ListView(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.all(16),
                              children: ls.map((l) => Container(width: 150, margin: const EdgeInsets.only(right: 10), child: LookThumb(l))).toList()),
                    ),
                  );
                },
              )),
        ],
      ]),
    );
  }

  Widget _stat(String n, String l) => Column(children: [
        Text(n, style: const TextStyle(fontSize: 20)),
        Text(l, style: const TextStyle(fontSize: 15, color: Colors.black87)),
      ]);

  Widget _tab(String t, bool sel, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: Container(
          height: 50,
          alignment: Alignment.center,
          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: sel ? AppTheme.ink : Colors.black12, width: 2))),
          child: Text(t, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: sel ? AppTheme.ink : AppTheme.muted)),
        ),
      );
}
