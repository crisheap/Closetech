import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/config.dart';
import '../core/theme.dart';
import '../models/models.dart';
import '../providers/app_state.dart';
import '../services/ai_service.dart';
import '../widgets/common.dart';
import '../widgets/idea_card.dart';
import 'create_look_screen.dart';
import 'look_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _ask = TextEditingController();
  final _page = PageController();
  int _pageIdx = 0;
  bool _asking = false;
  final Set<int> _liked = {};

  static const _letters = ['D', 'L', 'M', 'M', 'J', 'V', 'S'];

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Buenos días';
    if (h < 19) return 'Buenas tardes';
    return 'Buenas noches';
  }

  Future<void> _askStylist(AppState app) async {
    final q = _ask.text.trim();
    if (q.isEmpty) return;
    if (app.closet.isEmpty) {
      snack(context, 'Primero agrega prendas a tu clóset');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _asking = true);
    try {
      final r = await app.ai.askStylist(question: q, closet: app.closet, weather: app.weatherText, profile: app.profile);
      if (!mounted) return;
      final items = r.itemIds.map(app.itemById).whereType<ClosetItem>().toList();
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        builder: (_) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Sugerencia de tu estilista', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 10),
              Text(r.message),
              if (items.isNotEmpty) ...[
                const SizedBox(height: 14),
                SizedBox(height: 120, child: ListView(scrollDirection: Axis.horizontal, children: items.map((i) => Container(
                  width: 100, margin: const EdgeInsets.only(right: 8), color: AppTheme.tile, padding: const EdgeInsets.all(6),
                  child: FileImg(i.imageFile, fit: BoxFit.contain))).toList())),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () {
                    Navigator.pop(context);
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => CreateLookScreen(preselected: items.map((e) => e.id).toList())));
                  },
                  child: const Text('Crear look con esta sugerencia'),
                ),
              ],
            ]),
          ),
        ),
      );
    } on AiException catch (e) {
      if (mounted) snack(context, e.message);
    } finally {
      if (mounted) setState(() => _asking = false);
    }
  }

  void _pickLookForDay(AppState app, DateTime day) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('Look para el ${day.day}/${day.month}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            if (app.data.looks.isEmpty)
              const Padding(padding: EdgeInsets.all(20), child: Text('Aún no tienes looks. Crea uno con el botón +.'))
            else
              SizedBox(
                height: 220,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: app.data.looks
                      .map((l) => GestureDetector(
                            onTap: () {
                              app.planLook(day, l.id);
                              Navigator.pop(context);
                            },
                            child: Container(
                              width: 140,
                              margin: const EdgeInsets.only(right: 10),
                              child: ClipRRect(borderRadius: BorderRadius.circular(12), child: LookThumb(l)),
                            ),
                          ))
                      .toList(),
                ),
              ),
            if (app.lookForDay(day) != null)
              TextButton(
                onPressed: () {
                  app.planLook(day, null);
                  Navigator.pop(context);
                },
                child: const Text('Quitar look de este día'),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _planner(AppState app) {
    final now = DateTime.now();
    final sunday = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday % 7));
    final count = app.closet.length;
    final remaining = app.goalRemaining;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 14, offset: const Offset(0, 4))],
      ),
      child: Column(children: [
        const Text('CLOSETECH', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 2)),
        const SizedBox(height: 12),
        Row(
          children: List.generate(7, (i) {
            final d = sunday.add(Duration(days: i));
            final look = app.lookForDay(d);
            final today = d.day == now.day && d.month == now.month;
            return Expanded(
              child: GestureDetector(
                onTap: () => _pickLookForDay(app, d),
                child: Column(children: [
                  Text(_letters[i], style: const TextStyle(color: AppTheme.muted, fontSize: 13)),
                  const SizedBox(height: 4),
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: today ? AppTheme.ink : Colors.transparent)),
                    child: Text('${d.day}', style: TextStyle(color: today ? AppTheme.ink : AppTheme.muted)),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 54,
                    width: 40,
                    child: look == null
                        ? const Icon(Icons.accessibility_new, size: 42, color: Color(0xFFD0D0D0))
                        : ClipRRect(borderRadius: BorderRadius.circular(8), child: LookThumb(look)),
                  ),
                ]),
              ),
            );
          }),
        ),
        const SizedBox(height: 10),
        Text(remaining > 0 ? 'Planea tu semana' : 'Tu semana', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        Text(remaining > 0 ? 'Agrega $remaining artículos más para empezar' : 'Toca un día para asignar un look',
            style: const TextStyle(color: AppTheme.muted, fontSize: 13)),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: (count / AppConfig.weeklyGoal).clamp(0.0, 1.0),
                minHeight: 4,
                color: AppTheme.ink,
                backgroundColor: const Color(0xFFE0E0E0),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text('$count/${AppConfig.weeklyGoal}', style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
        ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final outfits = app.dailyOutfits();
    final w = app.weather;
    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        onRefresh: () async => app.loadWeather(),
        child: ListView(padding: const EdgeInsets.only(bottom: 120), children: [
          _planner(app),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 14),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Expanded(
                child: Text('${_greeting()}, ${app.profile?.name.split(' ').first ?? ''}',
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
              ),
              if (w != null)
                Row(children: [
                  Icon(w.icon, color: w.color, size: 30),
                  const SizedBox(width: 6),
                  Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${w.temp.round()}°', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    Text('H:${w.hi.round()}° L:${w.lo.round()}°', style: const TextStyle(color: AppTheme.muted, fontSize: 12)),
                  ]),
                ]),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              controller: _ask,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _askStylist(app),
              decoration: InputDecoration(
                hintText: 'Pregúntale a Closetech qué ponerte para trabajar',
                hintStyle: const TextStyle(fontSize: 14),
                prefixIcon: const Icon(Icons.auto_awesome_outlined),
                filled: true,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
                suffixIcon: Padding(
                  padding: const EdgeInsets.all(6),
                  child: CircleAvatar(
                    backgroundColor: AppTheme.ink,
                    child: _asking
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : IconButton(icon: const Icon(Icons.arrow_forward, color: Colors.white), onPressed: () => _askStylist(app)),
                  ),
                ),
              ),
            ),
          ),
          sectionTitle('Clase Diaria', trailing: Text(app.occasionLabel, style: const TextStyle(color: AppTheme.muted, fontSize: 16))),
          if (outfits.isEmpty)
            Container(
              height: 220,
              margin: const EdgeInsets.symmetric(horizontal: 20),
              alignment: Alignment.center,
              color: AppTheme.tile,
              child: const Padding(
                padding: EdgeInsets.all(20),
                child: Text('Agrega prendas a tu clóset con el botón + y aquí verás tus outfits del día.', textAlign: TextAlign.center),
              ),
            )
          else ...[
            Container(
              color: AppTheme.tile,
              height: 380,
              child: PageView.builder(
                controller: _page,
                itemCount: outfits.length,
                onPageChanged: (i) => setState(() => _pageIdx = i),
                itemBuilder: (_, i) => OutfitGrid(outfits[i]),
              ),
            ),
            Container(
              color: AppTheme.tile,
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                    outfits.length,
                    (i) => Container(
                          width: i == _pageIdx ? 14 : 5,
                          height: 5,
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(color: i == _pageIdx ? AppTheme.ink : Colors.black26, borderRadius: BorderRadius.circular(3)),
                        )),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Row(children: [
                IconButton(
                  icon: Icon(_liked.contains(_pageIdx) ? Icons.favorite : Icons.favorite_border, color: _liked.contains(_pageIdx) ? Colors.red : null),
                  onPressed: () async {
                    final i = _pageIdx.clamp(0, outfits.length - 1);
                    if (_liked.contains(i)) return;
                    await app.addLook(name: 'Outfit del día', itemIds: outfits[i].map((e) => e.id).toList());
                    setState(() => _liked.add(i));
                    if (mounted) snack(context, 'Guardado en tus looks');
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => CreateLookScreen(preselected: outfits[_pageIdx.clamp(0, outfits.length - 1)].map((e) => e.id).toList()))),
                ),
                IconButton(
                  icon: const Icon(Icons.thumb_down_outlined),
                  onPressed: () {
                    app.shuffleOutfits();
                    setState(() => _liked.clear());
                  },
                ),
                const Spacer(),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(150, 50)),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => CreateLookScreen(preselected: outfits[_pageIdx.clamp(0, outfits.length - 1)].map((e) => e.id).toList()))),
                  child: const Text('Crear avatar'),
                ),
              ]),
            ),
          ],
          if (app.data.looks.isNotEmpty) ...[
            sectionTitle('Tus looks recientes'),
            SizedBox(
              height: 220,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: app.data.looks
                    .take(8)
                    .map((l) => GestureDetector(
                          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LookDetailScreen(lookId: l.id))),
                          child: Container(
                            width: 150,
                            margin: const EdgeInsets.only(right: 10),
                            child: ClipRRect(borderRadius: BorderRadius.circular(14), child: LookThumb(l)),
                          ),
                        ))
                    .toList(),
              ),
            ),
          ],
          sectionTitle('Ideas de outfits'),
          ...app.ideas.map((i) => IdeaCard(i)),
        ]),
      ),
    );
  }
}
