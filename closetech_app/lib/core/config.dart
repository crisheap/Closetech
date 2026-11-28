class StoreDef {
  final String name;
  final String host;
  const StoreDef(this.name, this.host);
}

class AppConfig {

  static const String geminiApiKey = String.fromEnvironment('GEMINI_API_KEY');

  static const String serperApiKey = String.fromEnvironment('SERPER_API_KEY');

  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL', defaultValue: '');
  static const String supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: '');

  static const String textModel =
      String.fromEnvironment('GEMINI_TEXT_MODEL', defaultValue: 'gemini-3.8-flash');
  static const List<String> textModelFallbacks = ['gemini-3.5-flash-lite', 'gemini-3.6-flash'];

  static const String imageModel =
      String.fromEnvironment('GEMINI_IMAGE_MODEL', defaultValue: 'gemini-3.1-flash-image');
  static const List<String> imageModelFallbacks = ['gemini-2.5-flash-image'];

  static const List<StoreDef> defaultStores = [
    StoreDef('Arturo Calle', 'www.arturocalle.com'),
    StoreDef('Studio F', 'www.studiof.com.co'),
    StoreDef('Offcorss', 'www.offcorss.com'),
    StoreDef('Koaj', 'www.koaj.co'),
    StoreDef('Americanino', 'www.americanino.com'),
    StoreDef('Gef', 'www.gef.co'),
    StoreDef('Totto', 'www.totto.com'),
    StoreDef('Tennis', 'www.tennis.com.co'),
  ];

  static const int weeklyGoal = 25;

  static const double defaultLat = 4.711;
  static const double defaultLon = -74.072;

  static const List<String> categories = [
    'Tops',
    'Trajes',
    'Pantalones Y Faldas',
    'Abrigos',
    'Zapatos',
    'Accesorios',
  ];

  static String guessCategory(String text) {
    final l = text.toLowerCase();
    for (final k in categories) {
      if (k.toLowerCase() == l) return k;
    }
    if (l.contains('abrig') || l.contains('chaq') || l.contains('coat') || l.contains('jacket') || l.contains('blazer') || l.contains('saco') || l.contains('cazadora') || l.contains('buzo con capucha') || l.contains('hoodie')) {
      return 'Abrigos';
    }
    if (l.contains('zap') || l.contains('shoe') || l.contains('bota') || l.contains('botin') || l.contains('oxford') || l.contains('sneak') || l.contains('tenis') || l.contains('mocas') || l.contains('sandal')) {
      return 'Zapatos';
    }
    if (l.contains('pant') || l.contains('jean') || l.contains('falda') || l.contains('short') || l.contains('bermuda') || l.contains('jogger') || l.contains('legging')) {
      return 'Pantalones Y Faldas';
    }
    if (l.contains('traje') || l.contains('suit') || l.contains('vestido') || l.contains('enterizo') || l.contains('overol')) {
      return 'Trajes';
    }
    if (l.contains('top') || l.contains('camis') || l.contains('shirt') || l.contains('polo') || l.contains('suéter') || l.contains('sueter') || l.contains('buzo') || l.contains('blusa') || l.contains('cardigan')) {
      return 'Tops';
    }
    if (l.contains('gorra') || l.contains('cintur') || l.contains('bolso') || l.contains('gafas') || l.contains('reloj') || l.contains('bufanda') || l.contains('sombrero') || l.contains('mochila')) {
      return 'Accesorios';
    }
    return 'Tops';
  }
}
