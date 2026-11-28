import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;

class LinkPreview {
  final String? title;
  final String? imageUrl;
  final String? site;
  final String? price;
  LinkPreview({this.title, this.imageUrl, this.site, this.price});
}

class LinkService {
  static const _ua =
      'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Mobile Safari/537.36';
  static const headers = {'User-Agent': _ua};

  String? _meta(String html, String prop) {
    final a = RegExp(
        '<meta[^>]+(?:property|name)=["\']$prop["\'][^>]*content=["\']([^"\']+)["\']',
        caseSensitive: false);
    final b = RegExp(
        '<meta[^>]+content=["\']([^"\']+)["\'][^>]*(?:property|name)=["\']$prop["\']',
        caseSensitive: false);
    return a.firstMatch(html)?.group(1) ?? b.firstMatch(html)?.group(1);
  }

  String _decode(String s) =>
      s.replaceAll('&amp;', '&').replaceAll('&quot;', '"').replaceAll('&#39;', "'").replaceAll('&#x27;', "'");

  Map<String, dynamic>? _findProduct(dynamic j) {
    if (j is List) {
      for (final e in j) {
        final p = _findProduct(e);
        if (p != null) return p;
      }
      return null;
    }
    if (j is Map) {
      final t = j['@type'];
      if (t == 'Product' || (t is List && t.contains('Product'))) return Map<String, dynamic>.from(j);
      if (j['@graph'] != null) return _findProduct(j['@graph']);
    }
    return null;
  }

  Map<String, dynamic>? _jsonLdProduct(String html) {
    final re = RegExp(r'''<script[^>]+type=["']application/ld\+json["'][^>]*>(.*?)</script>''',
        caseSensitive: false, dotAll: true);
    for (final m in re.allMatches(html)) {
      try {
        final p = _findProduct(jsonDecode(m.group(1)!.trim()));
        if (p != null) return p;
      } catch (_) {}
    }
    return null;
  }

  String? _firstImage(dynamic v) {
    if (v is String) return v;
    if (v is List && v.isNotEmpty) return _firstImage(v.first);
    if (v is Map) return (v['url'] ?? v['contentUrl'])?.toString();
    return null;
  }

  Future<LinkPreview?> preview(String url) async {
    try {
      final uri = Uri.parse(url.startsWith('http') ? url : 'https://$url');
      final r = await http.get(uri, headers: headers).timeout(const Duration(seconds: 12));
      if (r.statusCode != 200) return null;
      final html = utf8.decode(r.bodyBytes, allowMalformed: true);
      var title = _meta(html, 'og:title');
      var img = _meta(html, 'og:image');
      String? price;
      final ld = _jsonLdProduct(html);
      if (ld != null) {
        title ??= ld['name']?.toString();
        img ??= _firstImage(ld['image']);
        final offers = ld['offers'];
        final o = offers is List && offers.isNotEmpty ? offers.first : offers;
        if (o is Map && o['price'] != null) price = '${o['price']} ${o['priceCurrency'] ?? ''}'.trim();
      }
      return LinkPreview(
        title: title == null ? null : _decode(title),
        imageUrl: img == null ? null : uri.resolve(_decode(img)).toString(),
        site: _meta(html, 'og:site_name') ?? uri.host.replaceFirst('www.', ''),
        price: price,
      );
    } catch (_) {
      return null;
    }
  }

  Future<Uint8List?> downloadImage(String url) async {
    try {
      final r = await http.get(Uri.parse(url), headers: headers).timeout(const Duration(seconds: 15));
      if (r.statusCode != 200 || r.bodyBytes.isEmpty) return null;
      return r.bodyBytes;
    } catch (_) {
      return null;
    }
  }

  static String extOf(Uint8List b) {
    if (b.length > 12) {
      if (b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47) return 'png';
      if (b[0] == 0x52 && b[1] == 0x49 && b[2] == 0x46 && b[3] == 0x46 && b[8] == 0x57 && b[9] == 0x45) return 'webp';
    }
    return 'jpg';
  }
}
