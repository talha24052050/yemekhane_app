import 'models/daily_menu_model.dart';

/// YTÜ ve KYK kaynaklarından gelen ham yemek satırlarını temizleyip
/// [FoodItem]'a çevirir.
///
/// Ham örnekler: "TAVUK BAGET(el.dil.pat) (350 kcal)", "V.BEZELYE YEMEĞİ",
/// "AYRNA/MEYVE SUYU (120 kcal)".
class FoodNormalizer {
  static final _kcal = RegExp(r'\((\d+)\s*kcal\)', caseSensitive: false);
  static final _vegPrefix = RegExp(r'^V\s*\.\s*');
  static final _spaces = RegExp(r'\s+');
  static final _slash = RegExp(r'\s*/\s*');
  static final _plus = RegExp(r'\s*\+\s*');
  static final _note = RegExp(r'^(.*?)\s*\((.*)\)$');

  /// Menü içine yanlışlıkla yazılmış başlıklar ("AKŞAM" gibi); atlanır.
  static const _headerWords = {'öğle', 'öğlen', 'akşam', 'kahvaltı', 'menü'};

  /// Bilinen yazım hataları (büyük harfli ham metin üzerinde düzeltilir).
  static const _typos = {'AYRNA': 'AYRAN'};

  static const _meatWords = [
    ' et ',
    ' etli',
    // Diğer üniversitelerin menülerinden (İTÜ, Boğaziçi, GSÜ, İÜ):
    ' kıy.', // "Kıy. Taze Fasulye" = kıymalı
    ' dana',
    'adana',
    'ankara tava',
    'iskender',
    'cordon',
    'karışık ızgara',
    'strogonof',
    'stroganof',
    'bolonez',
    'bolenez', // GSÜ yazımı
    'bolognese',
    'cantık',
    'mezgit',
    'hamburger',
    'tavuk',
    'piliç',
    'köfte',
    'kıyma',
    'kebap',
    'kebab',
    'kavurma',
    'sucuk',
    'sosis',
    'salam',
    'jambon',
    'balık',
    'hamsi',
    'somon',
    ' ton ',
    'hindi',
    'döner',
    'kuşbaşı',
    'biftek',
    'pastırma',
    'baget',
    'şinitzel',
    'schnitzel',
    'nugget',
    'mantı',
    'lahmacun',
    'kokoreç',
    'ciğer',
    'bonfile',
    'antrikot',
    'rosto',
    'çöp şiş',
    'karışık pizza',
    'palamut',
    'levrek',
    'alabalık',
    'çipura',
    'sardalya',
    'arabaşı',
    'hünkar',
    'düğün çorba',
    'işkembe',
    ' paça ', // "paçanga" etli değil
    'kelle',
  ];

  /// Et kelimesi geçse de vejetaryen olanlar.
  static const _vegetarianExceptions = [
    'mercimek köfte',
    'sebze köfte',
    'çiğ köfte',
    'patates köfte',
    'nohut köfte',
    'bulgur köfte',
    'ıspanak köfte',
    'falafel',
    'tavuk göğsü',
    'patates kavurma',
    'vegan',
  ];

  static const _proteinWords = [
    'yumurta',
    'omlet',
    'menemen',
    'nohut',
    'fasulye',
    'mercimek',
    'barbunya',
    'börülce',
    'bezelye',
  ];

  static const _eggWords = ['yumurta', 'omlet', 'menemen'];

  /// Yan malzeme kelimesi ("+ Yoğurt", "Patates") içerse de ana yemek olanlar.
  static const _mainDishWords = [
    'yemeğ',
    'graten',
    'musakka',
    ' türlü',
    'dolma',
    'sarma',
    'karnıyarık',
    'ratatuy',
    'şakşuka',
    'mücver',
    'kumpir',
    'enginar',
    'şölen',
  ];

  static const _dessertOrDrinkWords = [
    'ayran',
    'limonata',
    'ice tea',
    'ıce tea', // "ICE TEA" / "Ice tea" Türkçe küçük harfte "ıce" olur
    'soda',
    'kefir',
    'meyve',
    ' su ',
    ' suyu ',
    'çay',
    'tatlı',
    'helva',
    'sütlaç',
    'revani',
    'kek',
    'puding',
    'burma',
    'baklava',
    'kadayıf',
    'künefe',
    'tulumba',
    'komposto',
    'kazandibi',
    'muhallebi',
    'trileçe',
    'şekerpare',
    'lokma',
    'profiterol',
    'keşkül',
    'aşure',
    'irmik',
    'güllaç',
    'meysu',
    'kola',
    'gazoz',
    'süt',
    'reçel',
    'bal ',
    'çikolata',
    'pankek',
    'pekmez',
    'fındık krem',
    'supangle',
    ' halka ', // "Soğan Halkası" tatlı değil
    'magnolya',
    'pembe sultan',
    'browni',
    'pasta',
    'şalgam',
    'tavuk göğsü',
  ];

  static const _sideWords = [
    'pilav',
    'makarna',
    'erişte',
    'spagetti',
    'şehriye',
    'bulgur',
    'salat',
    'cacık',
    'turşu',
    'tarator',
    'piyaz',
    'söğüş',
    'zeytin',
    'peynir',
    'ekmek',
    'patates',
    'püre',
    'yoğurt',
    'domates',
    'salatalık',
    'büfe',
    'kısır',
    'haydari',
    'ezme',
    'pişi',
    'poğaça',
    'simit',
    'açma',
    'börek',
    'tereyağ',
  ];

  /// Ham bir satırı yemeğe çevirir. Boş satırlar için null döner.
  /// [forceVegetarian]: satır vejetaryen menüden geliyorsa true.
  static FoodItem? parse(String raw, {bool forceVegetarian = false}) {
    var text = raw.replaceAll(' ', ' ').replaceAll(_spaces, ' ').trim();
    if (text.isEmpty) return null;

    var calories = 0;
    final kcalMatch = _kcal.firstMatch(text);
    if (kcalMatch != null) {
      calories = int.parse(kcalMatch.group(1)!);
      text = text.replaceAll(_kcal, '').trim();
    }

    var isVegetarian = forceVegetarian;
    if (_vegPrefix.hasMatch(text)) {
      isVegetarian = true;
      text = text.replaceFirst(_vegPrefix, '');
    }

    _typos.forEach((wrong, right) => text = text.replaceAll(wrong, right));
    text = text.replaceAll(_slash, ' / ').replaceAll(_plus, ' + ');
    if (text.isEmpty || _headerWords.contains(turkishLower(text))) return null;

    final name = _prettify(text);
    final lower = ' ${turkishLower(name)} ';

    final hasMeat =
        _containsAny(lower, _meatWords) &&
        !_containsAny(lower, _vegetarianExceptions);
    if (!hasMeat) isVegetarian = true;

    final category = _categorize(lower, hasMeat: hasMeat);
    final isHighProtein =
        category == FoodCategory.mainDish &&
        (hasMeat || _containsAny(lower, _proteinWords));

    return FoodItem(
      name: name,
      category: category,
      calories: calories,
      isVegetarian: isVegetarian,
      isHighProtein: isHighProtein,
    );
  }

  static FoodCategory _categorize(String lower, {required bool hasMeat}) {
    if (lower.contains('çorba')) return FoodCategory.soup;
    // "Meyve suyu", "Ayran" gibi içecekler ve tatlılar, ana yemek
    // kelimesi içermiyorsa bu gruba girer.
    final firstPart = lower.split(' / ').first;
    if (_containsAny(' $firstPart ', _dessertOrDrinkWords) && !hasMeat) {
      return FoodCategory.dessertOrDrink;
    }
    // Yumurtalı yemekler yanında söğüş olsa da ana yemektir.
    if (_containsAny(lower, _eggWords)) return FoodCategory.mainDish;
    if (_containsAny(lower, _mainDishWords)) return FoodCategory.mainDish;
    if (_containsAny(lower, _sideWords) && !hasMeat) {
      return FoodCategory.sideDish;
    }
    return FoodCategory.mainDish;
  }

  /// "IZGARA KÖFTE(PAT.PÜRE)" → "Izgara Köfte (pat.püre)"
  static String _prettify(String text) {
    final noteMatch = _note.firstMatch(text);
    if (noteMatch != null && noteMatch.group(1)!.trim().isNotEmpty) {
      final main = turkishTitle(noteMatch.group(1)!.trim());
      final note = turkishLower(noteMatch.group(2)!.trim());
      return _units('$main ($note)');
    }
    return _units(turkishTitle(text));
  }

  /// "500 Ml Su" → "500 ml Su"
  static String _units(String s) => s.replaceAllMapped(
    RegExp(r'(\d) (Ml|Gr|Lt)\b'),
    (m) => '${m[1]} ${m[2]!.toLowerCase()}',
  );

  static bool _containsAny(String text, List<String> words) =>
      words.any(text.contains);

  /// Türkçe kurallarıyla küçük harf: I → ı, İ → i.
  static String turkishLower(String s) =>
      s.replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase();

  /// Türkçe kurallarıyla büyük harf: i → İ, ı → I.
  static String turkishUpper(String s) =>
      s.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();

  /// Her kelimenin ilk harfini büyütür: "MERCİMEK ÇORBA" → "Mercimek Çorba"
  static String turkishTitle(String s) {
    final lower = turkishLower(s);
    final buffer = StringBuffer();
    var capitalizeNext = true;
    for (final char in lower.split('')) {
      if (capitalizeNext && RegExp(r'[a-zçğıöşüâîû]').hasMatch(char)) {
        buffer.write(turkishUpper(char));
        capitalizeNext = false;
      } else {
        buffer.write(char);
        if (char == ' ' ||
            char == '/' ||
            char == '(' ||
            char == '-' ||
            char == '+') {
          capitalizeNext = true;
        } else if (RegExp(r'[a-zçğıöşüâîû0-9]').hasMatch(char)) {
          capitalizeNext = false;
        }
      }
    }
    return buffer.toString();
  }
}
