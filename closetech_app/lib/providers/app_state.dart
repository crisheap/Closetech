import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../core/config.dart';
import '../models/models.dart';
import '../services/ai_service.dart';
import '../services/auth_service.dart';
import '../services/link_service.dart';
import '../services/storage_service.dart';
import '../services/store_service.dart';
import '../services/weather_service.dart';

class AppState extends ChangeNotifier {
  final StorageService storage = StorageService();
  final AuthService auth = AuthService();
  final AiService ai = AiService();
  final WeatherService weatherService = WeatherService();
  final LinkService links = LinkService();
  late final StoreSearchService stores =
      StoreSearchService(serperKey: () => ai.serperKey, extraStores: () => ai.extraStores);
  late SharedPreferences prefs;
  static const _uuid = Uuid();

  bool ready = false;
  AuthUser? user;
  UserData data = UserData();
  WeatherInfo? weather;
  List<OutfitIdea> ideas = List.of(seedIdeas);
  bool ideasLoading = false;
  int outfitShift = 0;

  Future<void> init() async {
    prefs = await SharedPreferences.getInstance();
    await storage.init();
    ai.attach(prefs);
    auth.attach(storage, prefs);
    user = await auth.restoreSession();
    if (user != null) await _loadData();
    ready = true;
    notifyListeners();
    loadWeather();
  }

  String get uid => user!.id;
  String? path(String? file) => file == null ? null : storage.path(file);
  UserProfile? get profile => data.profile;
  bool get hasProfile => data.profile != null;

  Future<void> _loadData() async {
    data = UserData.fromJson(await storage.readJson('data_${user!.id}.json'));
  }

  Future<void> save() async {
    if (user == null) return;
    await storage.writeJson('data_${user!.id}.json', data.toJson());
    notifyListeners();
  }

  Future<String?> register(String email, String pass, String name) async {
    final (u, err) = await auth.register(email, pass, name);
    if (u == null) return err;
    user = u;
    data = UserData();
    await save();
    return null;
  }

  Future<String?> login(String email, String pass) async {
    final (u, err) = await auth.login(email, pass);
    if (u == null) return err;
    user = u;
    await _loadData();
    notifyListeners();
    return null;
  }

  Future<void> logout() async {
    await auth.logout();
    user = null;
    data = UserData();
    notifyListeners();
  }

  Future<void> deleteAccount() async {
    final id = uid;
    await storage.deleteUserFiles(id);
    await auth.deleteAccount(id);
    user = null;
    data = UserData();
    notifyListeners();
  }

  Future<void> loadWeather() async {
    weather = await weatherService.fetch();
    notifyListeners();
  }

  String get weatherText => weather?.summary ?? 'templado';

  Future<void> saveProfile(UserProfile p, {Uint8List? face, Uint8List? body}) async {
    if (face != null) {
      await storage.deleteImage(p.faceFile);
      p.faceFile = await storage.saveImage(uid, face);
    }
    if (body != null) {
      await storage.deleteImage(p.bodyFile);
      p.bodyFile = await storage.saveImage(uid, body);
    }
    data.profile = p;
    await save();
  }

  List<ClosetItem> get closet => data.items.where((i) => !i.isDraft && !i.isWishlist).toList();
  List<ClosetItem> get drafts => data.items.where((i) => i.isDraft).toList();
  List<ClosetItem> get wishlist => data.items.where((i) => i.isWishlist && !i.isDraft).toList();
  ClosetItem? itemById(String id) {
    for (final i in data.items) {
      if (i.id == id) return i;
    }
    return null;
  }

  Future<ClosetItem> addItem({
    required String name,
    String brand = '',
    required String category,
    String color = '',
    String description = '',
    Uint8List? image,
    String ext = 'png',
    String? sourceUrl,
    String price = '',
    bool draft = false,
    bool wishlist = false,
  }) async {
    final file = image == null ? null : await storage.saveImage(uid, image, ext: ext);
    final it = ClosetItem(
      id: _uuid.v4(),
      name: name,
      brand: brand,
      category: category,
      color: color,
      description: description,
      imageFile: file,
      sourceUrl: sourceUrl,
      price: price,
      isDraft: draft,
      isWishlist: wishlist,
    );
    data.items.insert(0, it);
    await save();
    return it;
  }

  Future<ClosetItem> addItemFromProduct(StoreProduct p, {String? category, bool wishlist = true}) async {
    final bytes = await links.downloadImage(p.imageUrl);
    return addItem(
      name: p.title,
      brand: p.store,
      category: category ?? AppConfig.guessCategory(p.title),
      price: p.price,
      image: bytes,
      ext: bytes == null ? 'jpg' : LinkService.extOf(bytes),
      sourceUrl: p.url,
      wishlist: wishlist,
    );
  }

  Future<ClosetItem?> resolveIdeaItem(IdeaItem i) async {
    final res = await stores.search(i.query.isEmpty ? i.name : i.query, limit: 6, preferFree: true);
    if (res.products.isNotEmpty) {
      return addItemFromProduct(res.products.first, category: i.category, wishlist: true);
    }
    final sketch = await ai.sketchItem(i.name);
    if (sketch == null) return null;
    return addItem(name: i.name, category: i.category, image: sketch.bytes, ext: sketch.ext, wishlist: true);
  }

  Future<void> confirmDraft(ClosetItem it, {String? name, String? brand, String? category}) async {
    if (name != null) it.name = name;
    if (brand != null) it.brand = brand;
    if (category != null) it.category = category;
    it.isDraft = false;
    await save();
  }

  Future<void> updateItem(ClosetItem it) => save();

  Future<void> moveWishlistToCloset(ClosetItem it) async {
    it.isWishlist = false;
    await save();
  }

  Future<void> deleteItems(Iterable<String> ids) async {
    final set = ids.toSet();
    for (final it in data.items.where((i) => set.contains(i.id))) {
      await storage.deleteImage(it.imageFile);
    }
    data.items.removeWhere((i) => set.contains(i.id));
    for (final l in data.looks) {
      l.itemIds.removeWhere(set.contains);
    }
    await save();
  }

  Look? lookById(String id) {
    for (final l in data.looks) {
      if (l.id == id) return l;
    }
    return null;
  }

  Future<Look> addLook({
    required String name,
    Uint8List? image,
    String ext = 'png',
    bool aiGenerated = false,
    List<String> itemIds = const [],
  }) async {
    final file = image == null ? null : await storage.saveImage(uid, image, ext: ext);
    final l = Look(
      id: _uuid.v4(),
      name: name,
      imageFile: file,
      aiGenerated: aiGenerated,
      itemIds: List.of(itemIds),
    );
    data.looks.insert(0, l);
    await save();
    return l;
  }

  Future<void> deleteLook(Look l) async {
    await storage.deleteImage(l.imageFile);
    data.looks.removeWhere((x) => x.id == l.id);
    data.plan.removeWhere((_, v) => v == l.id);
    for (final t in data.trips) {
      t.lookIds.remove(l.id);
    }
    await save();
  }

  Future<void> markLookUsed(Look l) async {
    l.usedCount++;
    for (final id in l.itemIds) {
      final it = itemById(id);
      if (it != null) it.usedCount++;
    }
    await save();
  }

  static String dateKey(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> planLook(DateTime day, String? lookId) async {
    final k = dateKey(day);
    if (lookId == null) {
      data.plan.remove(k);
    } else {
      data.plan[k] = lookId;
    }
    await save();
  }

  Look? lookForDay(DateTime d) {
    final id = data.plan[dateKey(d)];
    return id == null ? null : lookById(id);
  }

  Future<void> addTrip(String name, List<String> lookIds) async {
    data.trips.insert(0, Trip(id: _uuid.v4(), name: name, lookIds: lookIds));
    await save();
  }

  Future<void> deleteTrip(Trip t) async {
    data.trips.removeWhere((x) => x.id == t.id);
    await save();
  }

  List<List<ClosetItem>> dailyOutfits() {
    final seed = DateTime.now().difference(DateTime(2024)).inDays + outfitShift;
    final c = closet;
    List<ClosetItem> of(String cat) => c.where((i) => i.category == cat).toList();
    final tops = of('Tops'), bottoms = of('Pantalones Y Faldas'), outer = of('Abrigos');
    final shoes = of('Zapatos'), suits = of('Trajes');
    final cold = weather == null || weather!.temp < 20;
    final out = <List<ClosetItem>>[];
    for (var k = 0; k < 3; k++) {
      final o = <ClosetItem>[];
      if (k == 2 && suits.isNotEmpty) {
        o.add(suits[seed % suits.length]);
      } else {
        if (tops.isNotEmpty) o.add(tops[(seed + k) % tops.length]);
        if (bottoms.isNotEmpty) o.add(bottoms[(seed + k) % bottoms.length]);
      }
      if (outer.isNotEmpty && cold) o.add(outer[(seed + k) % outer.length]);
      if (shoes.isNotEmpty) o.add(shoes[(seed + k) % shoes.length]);
      if (o.isNotEmpty) out.add(o);
    }
    return out;
  }

  void shuffleOutfits() {
    outfitShift++;
    notifyListeners();
  }

  String get occasionLabel => (weather != null && weather!.temp < 14) ? 'Abrigado' : 'Smart casual';

  Future<String?> refreshIdeas() async {
    stores.clearCache();
    ideasLoading = true;
    notifyListeners();
    try {
      final r = await ai.generateIdeas(profile: profile, closet: closet, weather: weatherText);
      if (r.isNotEmpty) ideas = r;
      return null;
    } on AiException catch (e) {
      return e.message;
    } finally {
      ideasLoading = false;
      notifyListeners();
    }
  }

  int get goalRemaining => (AppConfig.weeklyGoal - closet.length).clamp(0, AppConfig.weeklyGoal);
}
