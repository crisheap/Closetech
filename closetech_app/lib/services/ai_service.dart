import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../core/config.dart';
import '../models/models.dart';
import 'image_tools.dart';

enum AiErrorKind { generic, noKey, invalidKey, modelUnavailable, quotaZero, rateLimited, network, blocked }

class AiException implements Exception {
  final String message;
  final AiErrorKind kind;
  final Duration? retryAfter;
  AiException(this.message, [this.kind = AiErrorKind.generic, this.retryAfter]);
  @override
  String toString() => message;
}

class DetectedGarment {
  final String name;
  final String category;
  final String color;
  final String description;

  final List<int>? box;
  DetectedGarment({
    required this.name,
    required this.category,
    required this.color,
    required this.description,
    this.box,
  });
}

class GarmentRef {
  final String name;
  final String description;
  final Uint8List? bytes;
  GarmentRef({required this.name, this.description = '', this.bytes});
}

class GeneratedImage {
  final Uint8List bytes;
  final String mime;

  final String method;
  GeneratedImage(this.bytes, this.mime, {this.method = 'ia'});
  String get ext => mime.contains('png') ? 'png' : (mime.contains('webp') ? 'webp' : 'jpg');
}

class ClosetAdvice {
  final String message;
  final List<String> itemIds;
  ClosetAdvice(this.message, this.itemIds);
}

class AiService {
  SharedPreferences? _prefs;
  static const _keyPref = 'gemini_api_key';
  static const _serperPref = 'serper_api_key';
  static const _textPref = 'ai_text_model';
  static const _imagePref = 'ai_image_model';
  static const _storesPref = 'extra_stores';
  static const _pollPref = 'pollinations_key';

  String lastProvider = '';

  final Set<String> _blocked = {};

  void attach(SharedPreferences p) => _prefs = p;

  String get apiKey {
    final saved = _prefs?.getString(_keyPref) ?? '';
    return saved.isNotEmpty ? saved : AppConfig.geminiApiKey;
  }

  bool get hasKey => apiKey.isNotEmpty;
  Future<void> saveKey(String k) async {
    await _prefs?.setString(_keyPref, k.trim());
    _blocked.clear();
  }

  String get serperKey {
    final saved = _prefs?.getString(_serperPref) ?? '';
    return saved.isNotEmpty ? saved : AppConfig.serperApiKey;
  }

  Future<void> saveSerperKey(String k) async => _prefs?.setString(_serperPref, k.trim());

  String get textModelPref => _prefs?.getString(_textPref) ?? '';
  String get imageModelPref => _prefs?.getString(_imagePref) ?? '';
  Future<void> saveModels({String text = '', String image = ''}) async {
    await _prefs?.setString(_textPref, text.trim());
    await _prefs?.setString(_imagePref, image.trim());
    _blocked.clear();
  }

  String get pollinationsKey => _prefs?.getString(_pollPref) ?? '';
  Future<void> savePollinationsKey(String k) async => _prefs?.setString(_pollPref, k.trim());

  String get extraStoresRaw => _prefs?.getString(_storesPref) ?? '';
  Future<void> saveExtraStores(String raw) async => _prefs?.setString(_storesPref, raw.trim());

  List<StoreDef> get extraStores {
    final out = <StoreDef>[];
    for (final line in extraStoresRaw.split('\n')) {
      var t = line.trim();
      if (t.isEmpty) continue;
      String? name;
      if (t.contains('|')) {
        final p = t.split('|');
        name = p.first.trim();
        t = p.sublist(1).join('|').trim();
      }
      t = t.replaceFirst(RegExp(r'^https?://', caseSensitive: false), '').split('/').first;
      if (t.isEmpty || !t.contains('.')) continue;
      out.add(StoreDef(name == null || name.isEmpty ? t.replaceFirst('www.', '') : name, t));
    }
    return out;
  }

  List<String> get textModels =>
      <String>{if (textModelPref.isNotEmpty) textModelPref, AppConfig.textModel, ...AppConfig.textModelFallbacks}.toList();

  List<String> get imageModels =>
      <String>{if (imageModelPref.isNotEmpty) imageModelPref, AppConfig.imageModel, ...AppConfig.imageModelFallbacks}.toList();

  bool get imageAvailable => hasKey && imageModels.any((m) => !_blocked.contains(m));
  List<String> get blockedModels => _blocked.toList();
  void resetBlocked() => _blocked.clear();

  Map<String, dynamic> _text(String t) => {'text': t};
  Map<String, dynamic> _img(Uint8List b, [String mime = 'image/jpeg']) => {
        'inline_data': {'mime_type': mime, 'data': base64Encode(b)}
      };

  String _fmt(Duration d) {
    if (d.inHours > 0) return '${d.inHours} h ${d.inMinutes % 60} min';
    if (d.inMinutes > 0) return '${d.inMinutes} min';
    return '${d.inSeconds} s';
  }

  Duration? _retryFrom(String msg) {
    final m = RegExp(r'retry in ((?:\d+h)?(?:\d+m)?(?:[\d.]+s)?)', caseSensitive: false).firstMatch(msg);
    final t = m?.group(1) ?? '';
    if (t.isEmpty) return null;
    final h = int.tryParse(RegExp(r'(\d+)h').firstMatch(t)?.group(1) ?? '') ?? 0;
    final mi = int.tryParse(RegExp(r'(\d+)m').firstMatch(t)?.group(1) ?? '') ?? 0;
    final s = double.tryParse(RegExp(r'([\d.]+)s').firstMatch(t)?.group(1) ?? '') ?? 0;
    return Duration(hours: h, minutes: mi, seconds: s.ceil());
  }

  AiException _errorFrom(http.Response res, String model) {
    var msg = 'Error ${res.statusCode}';
    try {
      final j = jsonDecode(utf8.decode(res.bodyBytes));
      msg = '${j['error']['message']}';
    } catch (_) {}
    final low = msg.toLowerCase();
    final code = res.statusCode;

    if (low.contains('prepayment credits') || low.contains('credits are depleted')) {
      return AiException(
          'Tu proyecto de Google tiene facturación prepago sin saldo. Crea una API key en un proyecto nuevo sin facturación (aistudio.google.com/apikey) o recarga créditos.',
          AiErrorKind.quotaZero);
    }
    if (code == 429 || low.contains('resource_exhausted') || low.contains('exceeded your current quota')) {
      if (low.contains('limit: 0')) {
        return AiException(
            'Tu plan gratuito de Google no incluye el modelo $model (cuota 0). No es un fallo temporal: esperar no lo arregla.',
            AiErrorKind.quotaZero);
      }
      final wait = _retryFrom(msg);
      return AiException(
          'Límite de uso de la IA alcanzado.${wait == null ? ' Intenta en unos minutos.' : ' Intenta de nuevo en ${_fmt(wait)}.'}',
          AiErrorKind.rateLimited,
          wait);
    }
    if (code == 400 && (low.contains('api key not valid') || low.contains('api_key_invalid'))) {
      return AiException('Tu API key de Gemini no es válida. Revísala en Perfil > ajustes.', AiErrorKind.invalidKey);
    }
    if (code == 404 || low.contains('no longer available') || low.contains('is not found') || low.contains('not supported for generatecontent')) {
      return AiException('El modelo $model ya no está disponible para tu cuenta.', AiErrorKind.modelUnavailable);
    }
    if (code == 403) {
      return low.contains('api key')
          ? AiException('Tu API key de Gemini no tiene permiso. Revísala en Perfil > ajustes.', AiErrorKind.invalidKey)
          : AiException('Tu cuenta no tiene acceso al modelo $model.', AiErrorKind.modelUnavailable);
    }
    if (code >= 500) {
      return AiException('Los servidores de Google están ocupados. Intenta de nuevo en un momento.', AiErrorKind.network);
    }
    return AiException(msg);
  }

  Future<Map<String, dynamic>> _call(String model, List<Map<String, dynamic>> parts,
      {Map<String, dynamic>? config, int timeout = 120}) async {
    final key = apiKey;
    if (key.isEmpty) {
      throw AiException('Falta la API key de Gemini. Ve a Perfil > engranaje > API key de IA.', AiErrorKind.noKey);
    }
    final uri = Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent');
    http.Response res;
    try {
      res = await http
          .post(uri,
              headers: {'Content-Type': 'application/json', 'x-goog-api-key': key},
              body: jsonEncode({
                'contents': [
                  {'role': 'user', 'parts': parts}
                ],
                if (config != null) 'generationConfig': config,
              }))
          .timeout(Duration(seconds: timeout));
    } on TimeoutException {
      throw AiException('La IA tardó demasiado. Intenta de nuevo.', AiErrorKind.network);
    } catch (e) {
      throw AiException('Sin conexión con la IA: $e', AiErrorKind.network);
    }
    if (res.statusCode != 200) throw _errorFrom(res, model);
    return Map<String, dynamic>.from(jsonDecode(utf8.decode(res.bodyBytes)) as Map);
  }

  Future<Map<String, dynamic>> _callChain(List<String> models, List<Map<String, dynamic>> parts,
      {Map<String, dynamic>? config, int timeout = 120}) async {
    AiException? last;
    for (final m in models) {
      if (_blocked.contains(m)) continue;
      for (var attempt = 0; attempt < 2; attempt++) {
        try {
          return await _call(m, parts, config: config, timeout: timeout);
        } on AiException catch (e) {
          last = e;
          if (e.kind == AiErrorKind.rateLimited && attempt == 0 && e.retryAfter != null && e.retryAfter!.inSeconds <= 15) {
            await Future.delayed(e.retryAfter! + const Duration(seconds: 1));
            continue;
          }
          if (e.kind == AiErrorKind.network && attempt == 0 && e.message.contains('ocupados')) {
            await Future.delayed(const Duration(seconds: 2));
            continue;
          }
          if (e.kind == AiErrorKind.modelUnavailable || e.kind == AiErrorKind.quotaZero) _blocked.add(m);
          if (e.kind == AiErrorKind.noKey ||
              e.kind == AiErrorKind.invalidKey ||
              e.kind == AiErrorKind.network ||
              e.kind == AiErrorKind.blocked) {
            rethrow;
          }
          break;
        }
      }
    }
    throw last ?? AiException('No hay modelos de IA disponibles. Revisa tus ajustes.');
  }

  Future<Map<String, dynamic>> _callText(List<Map<String, dynamic>> parts, {Map<String, dynamic>? config}) async {
    AiException? geminiErr;
    if (hasKey) {
      try {
        final r = await _callChain(textModels, parts, config: config);
        lastProvider = 'Gemini';
        return r;
      } on AiException catch (e) {
        geminiErr = e;
      }
    }
    try {
      final r = await _pollinationsText(parts, json: config?['responseMimeType'] == 'application/json');
      lastProvider = 'Pollinations (gratis)';
      return r;
    } on AiException catch (e) {
      throw geminiErr ??
          AiException(
              'No pude conectar con la IA gratuita (${e.message}). Agrega una API key de Gemini en Perfil > ajustes o intenta de nuevo.',
              AiErrorKind.noKey);
    }
  }

  Future<Map<String, dynamic>> _pollinationsText(List<Map<String, dynamic>> parts, {bool json = false}) async {
    final content = <Map<String, dynamic>>[];
    var hasImage = false;
    for (final p in parts) {
      if (p['text'] != null) {
        content.add({'type': 'text', 'text': p['text']});
      } else if (p['inline_data'] is Map) {
        final d = p['inline_data'] as Map;
        hasImage = true;
        content.add({
          'type': 'image_url',
          'image_url': {'url': 'data:${d['mime_type']};base64,${d['data']}'}
        });
      }
    }
    if (json) {
      content.add({'type': 'text', 'text': 'Responde SOLO con JSON válido, sin texto extra ni markdown.'});
    }
    final models = hasImage ? ['openai'] : ['openai', 'mistral'];
    AiException? last;
    for (final model in models) {
      try {
        final res = await http
            .post(Uri.parse('https://text.pollinations.ai/openai'),
                headers: {
                  'Content-Type': 'application/json',
                  if (pollinationsKey.isNotEmpty) 'Authorization': 'Bearer $pollinationsKey',
                },
                body: jsonEncode({
                  'model': model,
                  'messages': [
                    {'role': 'user', 'content': hasImage ? content : content.map((c) => c['text']).join('\n')}
                  ],
                  'private': true,
                }))
            .timeout(const Duration(seconds: 90));
        if (res.statusCode != 200) {
          last = AiException('Pollinations respondió ${res.statusCode}', AiErrorKind.network);
          continue;
        }
        final j = jsonDecode(utf8.decode(res.bodyBytes));
        final txt = (j['choices']?[0]?['message']?['content'] ?? '').toString();
        if (txt.trim().isEmpty) {
          last = AiException('Pollinations no devolvió texto', AiErrorKind.network);
          continue;
        }
        return {
          'candidates': [
            {
              'content': {
                'parts': [
                  {'text': txt}
                ]
              }
            }
          ]
        };
      } on TimeoutException {
        last = AiException('tardó demasiado', AiErrorKind.network);
      } catch (e) {
        last = AiException('$e', AiErrorKind.network);
      }
    }
    throw last ?? AiException('sin respuesta', AiErrorKind.network);
  }

  List<dynamic> _partsOf(Map<String, dynamic> r) {
    final c = r['candidates'];
    if (c is! List || c.isEmpty) {
      throw AiException('La IA no devolvió resultado (posible bloqueo de seguridad).', AiErrorKind.blocked);
    }
    return (c[0]['content']?['parts'] as List?) ?? [];
  }

  String _textOf(Map<String, dynamic> r) => _partsOf(r).map((p) => (p['text'] ?? '').toString()).join();

  GeneratedImage _imageOf(Map<String, dynamic> r) {
    for (final p in _partsOf(r)) {
      final d = p['inlineData'] ?? p['inline_data'];
      if (d != null) {
        final mime = (d['mimeType'] ?? d['mime_type'] ?? 'image/png').toString();
        return GeneratedImage(base64Decode(d['data'] as String), mime);
      }
    }
    final t = _textOf(r);
    throw AiException(t.isEmpty ? 'La IA no generó ninguna imagen.' : 'La IA respondió sin imagen: $t');
  }

  dynamic _parseJson(String s) {
    final t = s.trim().replaceAll('```json', '').replaceAll('```', '').trim();
    final a = t.indexOf(RegExp(r'[\[{]'));
    final b = t.lastIndexOf(RegExp(r'[\]}]'));
    if (a < 0 || b < a) throw AiException('Respuesta de la IA no válida.');
    try {
      return jsonDecode(t.substring(a, b + 1));
    } catch (_) {
      throw AiException('No pude interpretar la respuesta de la IA.');
    }
  }

  String _cat(String c) => AppConfig.guessCategory(c);

  Future<String> describeAppearance(Uint8List face, Uint8List body) async {
    final r = await _callText([
      _text('Eres un estilista profesional. Analiza la foto 1 (rostro) y la foto 2 (cuerpo completo). '
          'Describe en español, en máximo 80 palabras y de forma neutral y respetuosa, solo rasgos útiles '
          'para recomendar ropa y recrear a la persona en imágenes: tono de piel, cabello, lentes/barba, '
          'complexión y proporciones, postura. No inventes edad ni identidad.'),
      _img(face),
      _img(body),
    ]);
    return _textOf(r).trim();
  }

  Future<List<DetectedGarment>> detectGarments(Uint8List photo) async {
    final r = await _callText(
      [
        _text('Analiza esta foto de una persona. Lista SOLO las prendas y calzado claramente visibles que lleva puestos '
            '(no accesorios pequeños salvo gafas/cinturón/gorra visibles). Devuelve JSON: '
            '[{"name":"nombre corto en español con color, ej. Blazer crema de un pecho",'
            '"category":"una de: ${AppConfig.categories.join(', ')}",'
            '"color":"color principal en español",'
            '"description":"descripción visual breve en inglés: material, corte, detalles",'
            '"box_2d":[ymin,xmin,ymax,xmax]}]. '
            'box_2d es el recuadro que encierra SOLO esa prenda, con enteros normalizados de 0 a 1000 '
            '(origen arriba a la izquierda, orden y_min, x_min, y_max, x_max). '
            'Si no hay prendas visibles devuelve [].'),
        _img(photo),
      ],
      config: {'responseMimeType': 'application/json', 'temperature': 0.2},
    );
    final j = _parseJson(_textOf(r));
    if (j is! List) return [];
    return j.whereType<Map>().map((e) {
      final cat = _cat((e['category'] ?? '').toString());
      List<int>? box;
      final raw = e['box_2d'];
      if (raw is List && raw.length == 4) {
        box = raw.map((v) => (v is num) ? v.round() : 0).toList();
      }
      return DetectedGarment(
        name: (e['name'] ?? 'Prenda').toString(),
        category: cat,
        color: (e['color'] ?? '').toString(),
        description: (e['description'] ?? '').toString(),
        box: box ?? _guessBox(cat),
      );
    }).toList();
  }

  List<int> _guessBox(String category) {
    switch (category) {
      case 'Tops':
        return [120, 150, 520, 850];
      case 'Abrigos':
        return [110, 100, 600, 900];
      case 'Pantalones Y Faldas':
        return [450, 200, 920, 800];
      case 'Zapatos':
        return [850, 150, 1000, 850];
      case 'Trajes':
        return [110, 150, 920, 850];
      default:
        return [0, 200, 300, 800];
    }
  }

  Future<GeneratedImage> digitizeGarment(Uint8List photo, DetectedGarment g) async {
    if (imageAvailable) {
      try {
        final r = await _callChain(
          imageModels,
          [
            _text('From the attached photo, extract ONLY this garment: "${g.name}" (${g.description}). '
                'Output a clean e-commerce product photo of that single item, centered, ghost-mannequin or flat-lay, '
                'evenly lit, on a plain light gray (#F1F1F1) background. Keep the exact color, fabric, pattern and details. '
                'Do NOT include the person, skin, other clothes, text, or watermark.'),
            _img(photo),
          ],
          config: {
            'responseModalities': ['TEXT', 'IMAGE']
          },
        );
        return _imageOf(r);
      } on AiException {

      }
    }
    final box = g.box ?? _guessBox(g.category);
    try {
      final bytes = await ImageTools.cropGarmentTile(photo, box);
      return GeneratedImage(bytes, 'image/png', method: 'recorte');
    } catch (e) {
      throw AiException('No pude recortar la prenda de la foto: $e');
    }
  }

  Future<GeneratedImage> generateLook({
    required Uint8List face,
    required Uint8List body,
    required String appearance,
    required List<GarmentRef> garments,
  }) async {
    if (!hasKey) {
      throw AiException('Falta la API key de Gemini. Ve a Perfil > engranaje > API key de IA.', AiErrorKind.noKey);
    }
    if (!imageAvailable) {
      throw AiException(
          'La IA de imágenes no está disponible con tu API key (el plan gratuito de Google no incluye cuota para modelos de imagen).',
          AiErrorKind.quotaZero);
    }
    final parts = <Map<String, dynamic>>[];
    final list = garments
        .asMap()
        .entries
        .map((e) => '- ${e.value.name}${e.value.description.isEmpty ? '' : ' (${e.value.description})'}'
            '${e.value.bytes != null ? ' [reference image ${e.key + 3}]' : ''}')
        .join('\n');
    parts.add(_text('Image 1 is the face of a real person and image 2 is their full-body photo. '
        'Create ONE photorealistic, head-to-toe, front-facing standing full-body photo of THIS EXACT person '
        '(same face, hair, glasses, skin tone and body proportions${appearance.isEmpty ? '' : ': $appearance'}) '
        'wearing exactly these garments, replacing their current clothes:\n$list\n'
        'Respect each garment\'s real color, fabric and fit; combine them as a coherent outfit with appropriate layering. '
        'Plain light-gray studio background (#F1F1F1), soft even lighting, vertical 3:4 framing, shoes visible. '
        'No text, no watermark, no extra people.'));
    parts.add(_img(face));
    parts.add(_img(body));
    for (final g in garments) {
      if (g.bytes != null) parts.add(_img(g.bytes!));
    }
    final r = await _callChain(
      imageModels,
      parts,
      config: {
        'responseModalities': ['TEXT', 'IMAGE']
      },
      timeout: 180,
    );
    return _imageOf(r);
  }

  Future<GeneratedImage> composeLookBoard(List<Uint8List> images) async {
    final bytes = await ImageTools.composeBoard(images);
    return GeneratedImage(bytes, 'image/png', method: 'tablero');
  }

  Future<GeneratedImage?> _pollinationsImage(String prompt, {int w = 640, int h = 800, String method = 'ilustración'}) async {
    final clean = prompt.replaceAll(RegExp(r'[/?#%\\]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    final short = clean.length > 700 ? clean.substring(0, 700) : clean;
    for (final model in ['flux', 'turbo']) {
      final secs = model == 'flux' ? 55 : 35;
      try {
        final uri = Uri.https('image.pollinations.ai', '/prompt/$short', {
          'width': '$w',
          'height': '$h',
          'model': model,
          'nologo': 'true',
          'seed': '${DateTime.now().millisecondsSinceEpoch % 100000}',
        });
        final r = await http.get(uri, headers: {
          if (pollinationsKey.isNotEmpty) 'Authorization': 'Bearer $pollinationsKey',
        }).timeout(Duration(seconds: secs));
        final ct = r.headers['content-type'] ?? '';
        if (r.statusCode == 200 && ct.startsWith('image/') && r.bodyBytes.length > 2000) {
          return GeneratedImage(r.bodyBytes, ct.split(';').first, method: method);
        }
      } catch (_) {}
    }
    return null;
  }

  Future<GeneratedImage?> sketchItem(String name) => _pollinationsImage(
      'product photo of $name, single clothing item, centered, plain light gray background, studio lighting, no person, no text');

  Future<GeneratedImage?> renderLookFree({required String appearance, required List<GarmentRef> garments}) {
    final list = garments.map((g) => g.description.isEmpty ? g.name : '${g.name} (${g.description})').join(', ');
    final who = appearance.trim().isEmpty ? 'a person' : 'a person, ${appearance.trim()}';
    return _pollinationsImage(
      'full body fashion photo, head to toe, standing front view, $who, wearing exactly these garments and nothing else on top: $list. '
      'Keep the exact colors and cuts of each garment. '
      'Plain light gray studio background, soft even lighting, photorealistic, shoes visible, no text, no watermark',
      w: 640,
      h: 832,
      method: 'ilustración',
    );
  }

  Future<ClosetAdvice> askStylist({
    required String question,
    required List<ClosetItem> closet,
    required String weather,
    required UserProfile? profile,
  }) async {
    final inv = closet.map((i) => '{"id":"${i.id}","name":"${i.name}","cat":"${i.category}"}').join(',');
    final r = await _callText(
      [
        _text('Eres un estilista personal. Responde en español, breve y cálido. '
            'Perfil: ${profile?.appearance ?? ''}. Estilo preferido: ${profile?.stylePrefs ?? ''}. Clima: $weather.\n'
            'Clóset del usuario: [$inv]\nPregunta: "$question"\n'
            'Devuelve JSON {"message":"consejo en máx 60 palabras","ids":["ids del clóset a combinar, máximo 5"]}. '
            'Usa solo ids que existan. Si falta algo, dilo en el mensaje.'),
      ],
      config: {'responseMimeType': 'application/json'},
    );
    final j = _parseJson(_textOf(r));
    final valid = closet.map((e) => e.id).toSet();
    final ids = ((j['ids'] ?? []) as List).map((e) => e.toString()).where(valid.contains).toList();
    return ClosetAdvice((j['message'] ?? '').toString(), ids);
  }

  Future<List<OutfitIdea>> generateIdeas({
    required UserProfile? profile,
    required List<ClosetItem> closet,
    required String weather,
  }) async {
    final inv = closet.take(30).map((i) => i.name).join(', ');
    final r = await _callText(
      [
        _text('Eres un estilista. Crea 6 ideas de outfits actuales para esta persona. Género: ${profile?.gender ?? ''}. '
            'Estilo: ${profile?.stylePrefs ?? ''}. Clima: $weather. Prendas que ya tiene: $inv. '
            'Mezcla prendas que ya tiene con 1-2 prendas nuevas por outfit que pueda comprar. '
            'JSON: [{"title":"","occasion":"","items":[{"name":"español","category":"${AppConfig.categories.join('|')}",'
            '"query":"2 a 4 palabras en español, sin marcas, como se escribiría en el buscador de una tienda de ropa colombiana (ej. camisa lino blanca)"}]}] '
            'con 3-5 items por outfit.'),
      ],
      config: {'responseMimeType': 'application/json'},
    );
    final j = _parseJson(_textOf(r));
    if (j is! List) return [];
    return j
        .whereType<Map>()
        .map((e) => OutfitIdea(
              title: (e['title'] ?? 'Outfit').toString(),
              occasion: (e['occasion'] ?? '').toString(),
              items: ((e['items'] ?? []) as List)
                  .whereType<Map>()
                  .map((i) => IdeaItem(
                        name: (i['name'] ?? '').toString(),
                        category: _cat((i['category'] ?? '').toString()),
                        query: (i['query'] ?? i['name'] ?? '').toString(),
                      ))
                  .toList(),
            ))
        .where((o) => o.items.isNotEmpty)
        .toList();
  }

  Future<String> diagnose() async {
    final sb = StringBuffer();
    if (!hasKey) sb.writeln('Sin API key de Gemini: la app usa el respaldo gratuito (Pollinations).');
    for (final m in hasKey ? textModels : <String>[]) {
      try {
        await _call(m, [_text('Responde solo: ok')], timeout: 30);
        sb.writeln('✔ $m (texto y visión): funciona');
      } on AiException catch (e) {
        sb.writeln('✘ $m: ${e.message}');
        if (e.kind == AiErrorKind.invalidKey || e.kind == AiErrorKind.noKey) break;
      }
    }
    try {
      await _pollinationsText([_text('Responde solo: ok')]);
      sb.writeln('✔ Pollinations (respaldo gratis, sin key): funciona');
    } on AiException catch (e) {
      sb.writeln('✘ Pollinations (respaldo gratis): ${e.message}');
    }
    sb.writeln(imageAvailable
        ? 'Imágenes con IA: sin bloqueos conocidos (se prueban al crear un look).'
        : 'Imágenes con IA: no disponibles con tu key. La app recorta tus fotos y arma los looks como tablero.');
    if (_blocked.isNotEmpty) sb.writeln('Modelos descartados en esta sesión: ${_blocked.join(', ')}');
    return sb.toString().trim();
  }
}
