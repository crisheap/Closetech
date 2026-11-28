class UserProfile {
  String name;
  String gender;
  int? age;
  double? heightCm;
  double? weightKg;
  String stylePrefs;
  String appearance;
  String? faceFile;
  String? bodyFile;
  DateTime createdAt;

  UserProfile({
    required this.name,
    this.gender = '',
    this.age,
    this.heightCm,
    this.weightKg,
    this.stylePrefs = '',
    this.appearance = '',
    this.faceFile,
    this.bodyFile,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'name': name,
        'gender': gender,
        'age': age,
        'heightCm': heightCm,
        'weightKg': weightKg,
        'stylePrefs': stylePrefs,
        'appearance': appearance,
        'faceFile': faceFile,
        'bodyFile': bodyFile,
        'createdAt': createdAt.toIso8601String(),
      };

  factory UserProfile.fromJson(Map<String, dynamic> j) => UserProfile(
        name: (j['name'] ?? '') as String,
        gender: (j['gender'] ?? '') as String,
        age: (j['age'] as num?)?.toInt(),
        heightCm: (j['heightCm'] as num?)?.toDouble(),
        weightKg: (j['weightKg'] as num?)?.toDouble(),
        stylePrefs: (j['stylePrefs'] ?? '') as String,
        appearance: (j['appearance'] ?? '') as String,
        faceFile: j['faceFile'] as String?,
        bodyFile: j['bodyFile'] as String?,
        createdAt: DateTime.tryParse((j['createdAt'] ?? '') as String) ?? DateTime.now(),
      );
}

class ClosetItem {
  String id;
  String name;
  String brand;
  String category;
  String color;
  String description;
  String? imageFile;
  String? sourceUrl;
  String price;
  bool isDraft;
  bool isWishlist;
  int usedCount;
  DateTime createdAt;

  ClosetItem({
    required this.id,
    required this.name,
    this.brand = '',
    required this.category,
    this.color = '',
    this.description = '',
    this.imageFile,
    this.sourceUrl,
    this.price = '',
    this.isDraft = false,
    this.isWishlist = false,
    this.usedCount = 0,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'brand': brand,
        'category': category,
        'color': color,
        'description': description,
        'imageFile': imageFile,
        'sourceUrl': sourceUrl,
        'price': price,
        'isDraft': isDraft,
        'isWishlist': isWishlist,
        'usedCount': usedCount,
        'createdAt': createdAt.toIso8601String(),
      };

  factory ClosetItem.fromJson(Map<String, dynamic> j) => ClosetItem(
        id: j['id'] as String,
        name: (j['name'] ?? '') as String,
        brand: (j['brand'] ?? '') as String,
        category: (j['category'] ?? 'Tops') as String,
        color: (j['color'] ?? '') as String,
        description: (j['description'] ?? '') as String,
        imageFile: j['imageFile'] as String?,
        sourceUrl: j['sourceUrl'] as String?,
        price: (j['price'] ?? '') as String,
        isDraft: (j['isDraft'] ?? false) as bool,
        isWishlist: (j['isWishlist'] ?? false) as bool,
        usedCount: (j['usedCount'] ?? 0) as int,
        createdAt: DateTime.tryParse((j['createdAt'] ?? '') as String) ?? DateTime.now(),
      );
}

class Look {
  String id;
  String name;
  String? imageFile;
  bool aiGenerated;
  List<String> itemIds;
  int usedCount;
  DateTime createdAt;

  Look({
    required this.id,
    required this.name,
    this.imageFile,
    this.aiGenerated = false,
    List<String>? itemIds,
    this.usedCount = 0,
    DateTime? createdAt,
  })  : itemIds = itemIds ?? [],
        createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'imageFile': imageFile,
        'aiGenerated': aiGenerated,
        'itemIds': itemIds,
        'usedCount': usedCount,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Look.fromJson(Map<String, dynamic> j) => Look(
        id: j['id'] as String,
        name: (j['name'] ?? '') as String,
        imageFile: j['imageFile'] as String?,
        aiGenerated: (j['aiGenerated'] ?? false) as bool,
        itemIds: ((j['itemIds'] ?? []) as List).map((e) => e.toString()).toList(),
        usedCount: (j['usedCount'] ?? 0) as int,
        createdAt: DateTime.tryParse((j['createdAt'] ?? '') as String) ?? DateTime.now(),
      );
}

class Trip {
  String id;
  String name;
  List<String> lookIds;
  Trip({required this.id, required this.name, List<String>? lookIds}) : lookIds = lookIds ?? [];

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'lookIds': lookIds};
  factory Trip.fromJson(Map<String, dynamic> j) => Trip(
        id: j['id'] as String,
        name: (j['name'] ?? '') as String,
        lookIds: ((j['lookIds'] ?? []) as List).map((e) => e.toString()).toList(),
      );
}

class UserData {
  UserProfile? profile;
  List<ClosetItem> items;
  List<Look> looks;
  List<Trip> trips;
  Map<String, String> plan;

  UserData({
    this.profile,
    List<ClosetItem>? items,
    List<Look>? looks,
    List<Trip>? trips,
    Map<String, String>? plan,
  })  : items = items ?? [],
        looks = looks ?? [],
        trips = trips ?? [],
        plan = plan ?? {};

  Map<String, dynamic> toJson() => {
        'profile': profile?.toJson(),
        'items': items.map((e) => e.toJson()).toList(),
        'looks': looks.map((e) => e.toJson()).toList(),
        'trips': trips.map((e) => e.toJson()).toList(),
        'plan': plan,
      };

  factory UserData.fromJson(Map<String, dynamic> j) => UserData(
        profile: j['profile'] == null
            ? null
            : UserProfile.fromJson(Map<String, dynamic>.from(j['profile'] as Map)),
        items: ((j['items'] ?? []) as List)
            .map((e) => ClosetItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        looks: ((j['looks'] ?? []) as List)
            .map((e) => Look.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        trips: ((j['trips'] ?? []) as List)
            .map((e) => Trip.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        plan: ((j['plan'] ?? {}) as Map).map((k, v) => MapEntry(k.toString(), v.toString())),
      );
}

class AuthUser {
  final String id;
  final String email;
  final String name;
  AuthUser({required this.id, required this.email, required this.name});
}

class IdeaItem {
  final String name;
  final String category;
  final String query;
  IdeaItem({required this.name, required this.category, required this.query});
}

class OutfitIdea {
  final String title;
  final String occasion;
  final List<IdeaItem> items;
  OutfitIdea({required this.title, required this.occasion, required this.items});
}

final List<OutfitIdea> seedIdeas = [
  OutfitIdea(title: 'Oficina relajada', occasion: 'Trabajo', items: [
    IdeaItem(name: 'Camisa blanca de lino', category: 'Tops', query: 'camisa blanca lino hombre'),
    IdeaItem(name: 'Pantalón de pinzas crema', category: 'Pantalones Y Faldas', query: 'pantalon pinzas crema'),
    IdeaItem(name: 'Mocasines de cuero café', category: 'Zapatos', query: 'mocasines cuero cafe'),
  ]),
  OutfitIdea(title: 'Blazer + jean', occasion: 'Smart casual', items: [
    IdeaItem(name: 'Camiseta negra básica', category: 'Tops', query: 'camiseta negra cuello redondo'),
    IdeaItem(name: 'Blazer crema', category: 'Abrigos', query: 'blazer crema hombre'),
    IdeaItem(name: 'Jean azul oscuro', category: 'Pantalones Y Faldas', query: 'jean azul oscuro recto'),
    IdeaItem(name: 'Botines de gamuza', category: 'Zapatos', query: 'botines gamuza chelsea'),
  ]),
  OutfitIdea(title: 'Fin de semana urbano', occasion: 'Casual', items: [
    IdeaItem(name: 'Suéter gris con cremallera', category: 'Tops', query: 'sueter gris media cremallera'),
    IdeaItem(name: 'Jean recto', category: 'Pantalones Y Faldas', query: 'jean recto azul'),
    IdeaItem(name: 'Zapatillas blancas retro', category: 'Zapatos', query: 'zapatillas blancas retro'),
  ]),
  OutfitIdea(title: 'Noche elegante', occasion: 'Evento', items: [
    IdeaItem(name: 'Camisa blanca', category: 'Tops', query: 'camisa blanca slim'),
    IdeaItem(name: 'Blazer negro', category: 'Abrigos', query: 'blazer negro slim'),
    IdeaItem(name: 'Pantalón negro', category: 'Pantalones Y Faldas', query: 'pantalon vestir negro'),
    IdeaItem(name: 'Zapatos oxford', category: 'Zapatos', query: 'zapatos oxford negros'),
  ]),
  OutfitIdea(title: 'Capas de invierno', occasion: 'Frío', items: [
    IdeaItem(name: 'Chaqueta de cuero con borrego', category: 'Abrigos', query: 'chaqueta cuero shearling'),
    IdeaItem(name: 'Camisa blanca', category: 'Tops', query: 'camisa blanca oxford'),
    IdeaItem(name: 'Jean oscuro', category: 'Pantalones Y Faldas', query: 'jean oscuro'),
    IdeaItem(name: 'Zapatillas negras', category: 'Zapatos', query: 'zapatillas negras lona'),
  ]),
];
