import 'package:equatable/equatable.dart';

import 'location/geo.dart';

/// Bir üniversitenin menüsü `data/` klasöründe hangi biçimde duruyor.
enum MenuDataFormat {
  /// YTÜ SKS API'sinin yanıtı aynen: `data/ytu/ytu-YYYY-MM.json`.
  ytuApi,

  /// `tool/sync_menus.py`'nin yazdığı ortak biçim: `data/<id>/<id>-YYYY-MM.json`.
  campusJson,

  /// PDF'ten elle çevrilen CSV: `data/<id>/<id>-YYYY-MM.csv`.
  csv,
}

class University extends Equatable {
  /// `data/` altındaki klasör adı ve kayıt anahtarı. Değiştirilmemeli.
  final String id;
  final String name;

  /// Kartlarda kullanılan kısa ad (ör. "İTÜ").
  final String shortName;
  final String city;
  final MenuDataFormat format;

  /// Menünün alındığı yer, uygulamanın altında gösterilir.
  final String sourceLabel;

  /// Bilinen servis saatleri; bilinmiyorsa null.
  final String? breakfastHours;
  final String? lunchHours;
  final String? dinnerHours;

  /// Kampüsler: "Konumumla bul" en yakın kampüsün üniversitesini seçer.
  final List<Campus> campuses;

  /// Menü elle (PDF'ten) giriliyorsa true; ay başında gecikebilir.
  bool get isManual => format == MenuDataFormat.csv;

  const University({
    required this.id,
    required this.name,
    required this.shortName,
    required this.city,
    required this.format,
    required this.sourceLabel,
    this.breakfastHours,
    this.lunchHours,
    this.dinnerHours,
    this.campuses = const [],
  });

  @override
  List<Object?> get props => [id];
}

class Universities {
  static const ytu = University(
    id: 'ytu',
    name: 'Yıldız Teknik Üniversitesi',
    shortName: 'YTÜ',
    city: 'İstanbul',
    format: MenuDataFormat.ytuApi,
    sourceLabel: 'sks.yildiz.edu.tr',
    lunchHours: '11:30 - 14:30',
    dinnerHours: '17:00 - 19:15',
    campuses: [
      Campus('Davutpaşa Kampüsü', GeoPoint(41.0270, 28.8900)),
      Campus('Yıldız Kampüsü', GeoPoint(41.0510, 29.0110)),
    ],
  );

  static const all = <University>[
    ytu,
    University(
      id: 'boun',
      name: 'Boğaziçi Üniversitesi',
      shortName: 'Boğaziçi',
      city: 'İstanbul',
      format: MenuDataFormat.campusJson,
      sourceLabel: 'yemekhane.bogazici.edu.tr',
      campuses: [
        Campus('Güney Kampüs', GeoPoint(41.0835, 29.0510)),
        Campus('Kuzey Kampüs', GeoPoint(41.0875, 29.0440)),
        Campus('Sarıtepe Kampüsü', GeoPoint(41.2390, 29.0120)),
      ],
    ),
    University(
      id: 'gsu',
      name: 'Galatasaray Üniversitesi',
      shortName: 'GSÜ',
      city: 'İstanbul',
      format: MenuDataFormat.campusJson,
      sourceLabel: 'sks.gsu.edu.tr',
      campuses: [Campus('Ortaköy Kampüsü', GeoPoint(41.0470, 29.0230))],
    ),
    University(
      id: 'iu',
      name: 'İstanbul Üniversitesi',
      shortName: 'İÜ',
      city: 'İstanbul',
      format: MenuDataFormat.campusJson,
      sourceLabel: 'sks.istanbul.edu.tr',
      campuses: [
        Campus('Beyazıt Kampüsü', GeoPoint(41.0110, 28.9640)),
        Campus('Avcılar Kampüsü', GeoPoint(40.9900, 28.7280)),
        Campus('Cerrahpaşa', GeoPoint(41.0045, 28.9390)),
      ],
    ),
    University(
      id: 'itu',
      name: 'İstanbul Teknik Üniversitesi',
      shortName: 'İTÜ',
      city: 'İstanbul',
      format: MenuDataFormat.campusJson,
      sourceLabel: 'bidb.itu.edu.tr',
      campuses: [
        Campus('Ayazağa Kampüsü', GeoPoint(41.1055, 29.0250)),
        Campus('Maçka Kampüsü', GeoPoint(41.0440, 28.9940)),
        Campus('Gümüşsuyu Kampüsü', GeoPoint(41.0375, 28.9900)),
        Campus('Tuzla Kampüsü', GeoPoint(40.8160, 29.3000)),
      ],
    ),
    University(
      id: 'marmara',
      name: 'Marmara Üniversitesi',
      shortName: 'Marmara',
      city: 'İstanbul',
      format: MenuDataFormat.campusJson,
      sourceLabel: 'sks.marmara.edu.tr',
      campuses: [
        Campus('Göztepe Kampüsü', GeoPoint(40.9875, 29.0535)),
        Campus('Başıbüyük Kampüsü', GeoPoint(40.9520, 29.1530)),
        Campus('Haydarpaşa Kampüsü', GeoPoint(41.0010, 29.0200)),
      ],
    ),
    University(
      id: 'odtu',
      name: 'Orta Doğu Teknik Üniversitesi',
      shortName: 'ODTÜ',
      city: 'Ankara',
      format: MenuDataFormat.campusJson,
      sourceLabel: 'kafeterya.metu.edu.tr',
      campuses: [Campus('Ana Kampüs', GeoPoint(39.8915, 32.7830))],
    ),
    University(
      id: 'hacettepe',
      name: 'Hacettepe Üniversitesi',
      shortName: 'Hacettepe',
      city: 'Ankara',
      format: MenuDataFormat.campusJson,
      sourceLabel: 'beslenme.hacettepe.edu.tr',
      breakfastHours: '08:00 - 09:15',
      lunchHours: '11:30 - 14:00',
      dinnerHours: '17:00 - 19:00',
      campuses: [
        Campus('Beytepe Kampüsü', GeoPoint(39.8665, 32.7345)),
        Campus('Sıhhiye Kampüsü', GeoPoint(39.9330, 32.8645)),
      ],
    ),
    University(
      id: 'gazi',
      name: 'Gazi Üniversitesi',
      shortName: 'Gazi',
      city: 'Ankara',
      format: MenuDataFormat.campusJson,
      sourceLabel: 'mediko.gazi.edu.tr',
      campuses: [Campus('Merkez Kampüs', GeoPoint(39.9380, 32.8225))],
    ),
    University(
      id: 'bilkent',
      name: 'İhsan Doğramacı Bilkent Üniversitesi',
      shortName: 'Bilkent',
      city: 'Ankara',
      format: MenuDataFormat.campusJson,
      sourceLabel: 'bais.bilkent.edu.tr',
      lunchHours: '11:30 - 14:00',
      dinnerHours: '17:00 - 20:00',
      campuses: [
        Campus('Ana Kampüs', GeoPoint(39.8705, 32.7490)),
        Campus('Doğu Kampüs', GeoPoint(39.8675, 32.7650)),
      ],
    ),
    University(
      id: 'esogu',
      name: 'Eskişehir Osmangazi Üniversitesi',
      shortName: 'ESOGÜ',
      city: 'Eskişehir',
      format: MenuDataFormat.campusJson,
      sourceLabel: 'yemekhane.ogu.edu.tr',
      campuses: [Campus('Meşelik Kampüsü', GeoPoint(39.7505, 30.4835))],
    ),
    University(
      id: 'ege',
      name: 'Ege Üniversitesi',
      shortName: 'Ege',
      city: 'İzmir',
      format: MenuDataFormat.campusJson,
      sourceLabel: 'sksdb.ege.edu.tr (aylık Word)',
      campuses: [Campus('Bornova Kampüsü', GeoPoint(38.4560, 27.2265))],
    ),
    University(
      id: 'uludag',
      name: 'Bursa Uludağ Üniversitesi',
      shortName: 'BUÜ',
      city: 'Bursa',
      format: MenuDataFormat.campusJson,
      sourceLabel: 'uludag.edu.tr/yemek',
      campuses: [Campus('Görükle Kampüsü', GeoPoint(40.2245, 28.8720))],
    ),
    University(
      id: 'sakarya',
      name: 'Sakarya Üniversitesi',
      shortName: 'SAÜ',
      city: 'Sakarya',
      format: MenuDataFormat.campusJson,
      sourceLabel: 'menu.sabis.sakarya.edu.tr',
      campuses: [Campus('Esentepe Kampüsü', GeoPoint(40.7420, 30.3330))],
    ),
    University(
      id: 'msgsu',
      name: 'Mimar Sinan Güzel Sanatlar Üniversitesi',
      shortName: 'MSGSÜ',
      city: 'İstanbul',
      format: MenuDataFormat.csv,
      sourceLabel: 'msgsu.edu.tr (aylık PDF)',
      campuses: [
        Campus('Fındıklı Kampüsü', GeoPoint(41.0310, 28.9900)),
        Campus('Bomonti Kampüsü', GeoPoint(41.0590, 28.9810)),
      ],
    ),
  ];

  /// Şu an menüsü olan iller. Diğerleri "yakında" olarak gösterilir.
  static Set<String> get supportedCities => {for (final u in all) u.city};

  static List<University> inCity(String city) =>
      all.where((u) => u.city == city).toList();

  static University? byId(String? id) {
    for (final u in all) {
      if (u.id == id) return u;
    }
    return null;
  }
}

/// KYK menüsü il il farklı. İstanbul'unki `data/kyk/`, diğer illerinki
/// `data/kyk<il>/` (ör. `data/kykankara/kykankara-2026-12.csv`). Aynı ad
/// yorum ve beğenilerde öğünün kaynağı olarak da kullanılır.
class Kyk {
  static String sourceId(String city) =>
      city == 'İstanbul' ? 'kyk' : 'kyk${asciiSlug(city)}';

  /// Servis saatleri sadece İstanbul için biliniyor.
  static bool hasKnownHours(String city) => city == 'İstanbul';
}

/// "Eskişehir" → "eskisehir"
String asciiSlug(String s) {
  const map = {
    'ç': 'c',
    'Ç': 'c',
    'ğ': 'g',
    'Ğ': 'g',
    'ı': 'i',
    'I': 'i',
    'İ': 'i',
    'ö': 'o',
    'Ö': 'o',
    'ş': 's',
    'Ş': 's',
    'ü': 'u',
    'Ü': 'u',
  };
  final out = StringBuffer();
  for (final ch in s.split('')) {
    final m = map[ch] ?? ch.toLowerCase();
    if (RegExp('[a-z]').hasMatch(m)) out.write(m);
  }
  return out.toString();
}

/// Türkiye'nin 81 ili, alfabetik.
const turkishCities = <String>[
  'Adana',
  'Adıyaman',
  'Afyonkarahisar',
  'Ağrı',
  'Aksaray',
  'Amasya',
  'Ankara',
  'Antalya',
  'Ardahan',
  'Artvin',
  'Aydın',
  'Balıkesir',
  'Bartın',
  'Batman',
  'Bayburt',
  'Bilecik',
  'Bingöl',
  'Bitlis',
  'Bolu',
  'Burdur',
  'Bursa',
  'Çanakkale',
  'Çankırı',
  'Çorum',
  'Denizli',
  'Diyarbakır',
  'Düzce',
  'Edirne',
  'Elazığ',
  'Erzincan',
  'Erzurum',
  'Eskişehir',
  'Gaziantep',
  'Giresun',
  'Gümüşhane',
  'Hakkari',
  'Hatay',
  'Iğdır',
  'Isparta',
  'İstanbul',
  'İzmir',
  'Kahramanmaraş',
  'Karabük',
  'Karaman',
  'Kars',
  'Kastamonu',
  'Kayseri',
  'Kilis',
  'Kırıkkale',
  'Kırklareli',
  'Kırşehir',
  'Kocaeli',
  'Konya',
  'Kütahya',
  'Malatya',
  'Manisa',
  'Mardin',
  'Mersin',
  'Muğla',
  'Muş',
  'Nevşehir',
  'Niğde',
  'Ordu',
  'Osmaniye',
  'Rize',
  'Sakarya',
  'Samsun',
  'Şanlıurfa',
  'Siirt',
  'Sinop',
  'Şırnak',
  'Sivas',
  'Tekirdağ',
  'Tokat',
  'Trabzon',
  'Tunceli',
  'Uşak',
  'Van',
  'Yalova',
  'Yozgat',
  'Zonguldak',
];
