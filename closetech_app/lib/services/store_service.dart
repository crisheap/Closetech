import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/config.dart';

class StoreProduct {
  final String title;
  final String store;
  final String price;
  final String imageUrl;
  final String url;
  final String source;
  const StoreProduct({
    required this.title,
    required this.store,
    required this.imageUrl,
    required this.url,
    this.price = '',
    this.source = '',
  });
}

class StoreSearchResult {
  final List<StoreProduct> products;

  final Map<String, String> status;
  const StoreSearchResult(this.products, this.status);
}

class _StoreException implements Exception {
  final String message;
  _StoreException(this.message);
  @override
  String toString() => message;
}

class StoreSearchService {
  StoreSearchService({required this.serperKey, required this.extraStores});

  final String Function() serperKey;
  final List<StoreDef> Function() extraStores;

  static const _ua =
      'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Mobile Safari/537.36';
  static const _timeout = Duration(seconds: 10);
  static const _headers = {'User-Agent': _ua, 'Accept': 'application/json'};

  final Map<String, StoreSearchResult> _cache = {};
  final Map<String, Future<StoreProduct?>> _firstCache = {};

  Future<StoreSearchResult> search(String query, {int limit = 24, bool preferFree = false}) async {
    final q = query.trim();
    if (q.isEmpty) return const StoreSearchResult([], {});
    final ck = '${preferFree ? 'f' : 'a'}|$limit|${q.toLowerCase()}';
    final cached = _cache[ck];
    if (cached != null) return cached;

    var res = await _searchOnce(q, limit, preferFree);
    if (res.products.isEmpty) {

      final words = q.split(RegExp(r'\s+'));
      if (words.length > 2) {
        final short = await _searchOnce(words.take(2).join(' '), limit, preferFree);
        if (short.products.isNotEmpty) res = StoreSearchResult(short.products, {...res.status, ...short.status});
      }
    }
    if (res.products.isNotEmpty) _cache[ck] = res;
    return res;
  }

  Future<void> _tail = Future<void>.value();

  Future<StoreProduct?> firstProduct(String query) {
    final k = query.trim().toLowerCase();
    return _firstCache.putIfAbsent(k, () {
      final done = Completer<StoreProduct?>();
      _tail = _tail.then((_) async {
        try {
          final r = await search(query, limit: 6, preferFree: true);
          done.complete(r.products.isEmpty ? null : r.products.first);
        } catch (_) {
          done.complete(null);
        }
      });
      return done.future;
    });
  }

  void clearCache() {
    _cache.clear();
    _firstCache.clear();
  }

  Future<StoreSearchResult> _searchOnce(String q, int limit, bool preferFree) async {
    final status = <String, String>{};
    final lists = <List<StoreProduct>>[];

    Future<void> runStore(StoreDef s) async {
      try {
        var items = await _vtex(s, q);
        items ??= await _shopify(s, q);
        if (items == null) {
          status[s.name] = 'no compatible';
          return;
        }
        status[s.name] = items.isEmpty ? 'sin resultados' : '${items.length}';
        if (items.isNotEmpty) lists.add(items);
      } catch (_) {
        status[s.name] = 'sin respuesta';
      }
    }

    final stores = <StoreDef>[...AppConfig.defaultStores, ...extraStores()];
    await Future.wait(stores.map(runStore));

    final key = serperKey();
    if (key.isNotEmpty && (!preferFree || lists.isEmpty)) {
      try {
        final items = await _serper(q, key);
        status['Google Shopping'] = items.isEmpty ? 'sin resultados' : '${items.length}';
        if (items.isNotEmpty) lists.insert(0, items);
      } catch (e) {
        status['Google Shopping'] = '$e';
      }
    }

    final out = <StoreProduct>[];
    final seen = <String>{};
    var i = 0;
    while (out.length < limit && lists.any((l) => i < l.length)) {
      for (final l in lists) {
        if (i < l.length && out.length < limit) {
          final p = l[i];
          if (seen.add(p.imageUrl)) out.add(p);
        }
      }
      i++;
    }
    return StoreSearchResult(out, status);
  }

  Future<List<StoreProduct>?> _vtex(StoreDef s, String q) async {
    final uri = Uri.https(s.host, '/api/catalog_system/pub/products/search', {'ft': q, '_from': '0', '_to': '11'});
    final r = await http.get(uri, headers: _headers).timeout(_timeout);
    if (r.statusCode != 200 && r.statusCode != 206) return null;
    final body = utf8.decode(r.bodyBytes).trimLeft();
    if (!body.startsWith('[')) return null;
    final list = jsonDecode(body) as List;
    final out = <StoreProduct>[];
    for (final p in list.whereType<Map>()) {
      var img = '';
      num? price;
      final items = p['items'];
      if (items is List && items.isNotEmpty && items.first is Map) {
        final it = items.first as Map;
        final imgs = it['images'];
        if (imgs is List && imgs.isNotEmpty && imgs.first is Map) {
          img = ((imgs.first as Map)['imageUrl'] ?? '').toString();
        }
        final sellers = it['sellers'];
        if (sellers is List && sellers.isNotEmpty && sellers.first is Map) {
          final offer = (sellers.first as Map)['commertialOffer'];
          if (offer is Map && offer['Price'] is num) price = offer['Price'] as num;
        }
      }
      final name = (p['productName'] ?? '').toString();
      if (img.isEmpty || name.isEmpty) continue;
      final link = (p['link'] ?? '').toString();
      out.add(StoreProduct(
        title: name,
        store: s.name,
        imageUrl: _https(img),
        url: link.isEmpty ? 'https://${s.host}' : Uri.https(s.host, '/').resolve(link).toString(),
        price: _money(price),
        source: 'vtex',
      ));
    }
    return out;
  }

  Future<List<StoreProduct>?> _shopify(StoreDef s, String q) async {
    final uri = Uri.https(s.host, '/search/suggest.json', {'q': q, 'resources[type]': 'product', 'resources[limit]': '10'});
    final r = await http.get(uri, headers: _headers).timeout(_timeout);
    if (r.statusCode != 200) return null;
    final body = utf8.decode(r.bodyBytes).trimLeft();
    if (!body.startsWith('{')) return null;
    final j = jsonDecode(body);
    Object? products;
    if (j is Map) {
      final res = j['resources'];
      if (res is Map) {
        final results = res['results'];
        if (results is Map) products = results['products'];
      }
    }
    if (products is! List) return null;
    final out = <StoreProduct>[];
    for (final p in products.whereType<Map>()) {
      final img = (p['image'] ?? '').toString();
      final name = (p['title'] ?? '').toString();
      if (img.isEmpty || name.isEmpty) continue;
      final price = num.tryParse((p['price'] ?? '').toString());
      out.add(StoreProduct(
        title: name,
        store: s.name,
        imageUrl: _https(img),
        url: Uri.https(s.host, '/').resolve((p['url'] ?? '/').toString()).toString(),
        price: _money(price),
        source: 'shopify',
      ));
    }
    return out;
  }

  Future<List<StoreProduct>> _serper(String q, String key) async {
    final r = await http
        .post(Uri.parse('https://google.serper.dev/shopping'),
        headers: {'X-API-KEY': key, 'Content-Type': 'application/json'},
        body: jsonEncode({'q': q, 'gl': 'co', 'hl': 'es', 'num': 20}))
        .timeout(_timeout);
    if (r.statusCode == 401 || r.statusCode == 403) throw _StoreException('API key de Serper no válida');
    if (r.statusCode == 429) throw _StoreException('límite de Serper alcanzado');
    if (r.statusCode != 200) throw _StoreException('error ${r.statusCode}');
    final j = jsonDecode(utf8.decode(r.bodyBytes));
    Object? list;
    if (j is Map) list = j['shopping'];
    if (list is! List) return [];
    final out = <StoreProduct>[];
    for (final p in list.whereType<Map>()) {
      final img = (p['imageUrl'] ?? '').toString();
      final name = (p['title'] ?? '').toString();
      if (img.isEmpty || name.isEmpty) continue;
      out.add(StoreProduct(
        title: name,
        store: (p['source'] ?? 'Google Shopping').toString(),
        imageUrl: _https(img),
        url: (p['link'] ?? '').toString(),
        price: (p['price'] ?? '').toString(),
        source: 'google',
      ));
    }
    return out;
  }

  static String _https(String u) {
    if (u.startsWith('//')) return 'https:$u';
    if (u.startsWith('http://')) return 'https://${u.substring(7)}';
    return u;
  }

  static String _money(num? v) {
    if (v == null || v <= 0) return '';
    if (v >= 1000) {
      final s = v.round().toString();
      final b = StringBuffer();
      for (var i = 0; i < s.length; i++) {
        if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
        b.write(s[i]);
      }
      return '\$$b';
    }
    return '\$${v.toStringAsFixed(2).replaceAll('.', ',')}';
  }
}
