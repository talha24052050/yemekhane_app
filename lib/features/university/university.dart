import 'package:equatable/equatable.dart';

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
    ),
    University(
      id: 'gsu',
      name: 'Galatasaray Üniversitesi',
      shortName: 'GSÜ',
      city: 'İstanbul',
      format: MenuDataFormat.campusJson,
      sourceLabel: 'sks.gsu.edu.tr',
    ),
    University(
      id: 'iu',
      name: 'İstanbul Üniversitesi',
      shortName: 'İÜ',
      city: 'İstanbul',
      format: MenuDataFormat.campusJson,
      sourceLabel: 'sks.istanbul.edu.tr',
    ),
    University(
      id: 'itu',
      name: 'İstanbul Teknik Üniversitesi',
      shortName: 'İTÜ',
      city: 'İstanbul',
      format: MenuDataFormat.campusJson,
      sourceLabel: 'bidb.itu.edu.tr',
    ),
    University(
      id: 'msgsu',
      name: 'Mimar Sinan Güzel Sanatlar Üniversitesi',
      shortName: 'MSGSÜ',
      city: 'İstanbul',
      format: MenuDataFormat.csv,
      sourceLabel: 'msgsu.edu.tr (aylık PDF)',
    ),
    University(
      id: 'tau',
      name: 'Türk-Alman Üniversitesi',
      shortName: 'TAÜ',
      city: 'İstanbul',
      format: MenuDataFormat.campusJson,
      sourceLabel: 'sks.tau.edu.tr',
      breakfastHours: 'Hafta içi 07:00 - 09:00  •  Hafta sonu 08:00 - 10:00',
      lunchHours: 'Hafta içi 11:30 - 14:00  •  Hafta sonu 12:00 - 13:30',
      dinnerHours: 'Hafta içi 17:00 - 19:00  •  Hafta sonu 17:00 - 18:30',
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
