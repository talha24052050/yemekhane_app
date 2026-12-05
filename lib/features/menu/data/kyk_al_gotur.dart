/// KYK yurtlarında kahvaltı yerine alınabilen "Al Götür" paketleri.
///
/// Liste günlük değişmiyor ve illere göre ayrı yayınlanmıyor; yurt
/// yemekhanelerindeki Al Götür Menü 1-4 tanımından alındı (Aralık 2026).
/// KYK'nın resmi şartnamesi internette açık değil, liste değişirse
/// buradan elle güncellenir.
class AlGoturMenu {
  final String title;
  final List<String> items;

  const AlGoturMenu(this.title, this.items);
}

class KykAlGotur {
  /// Her pakette ortak olan kalemler.
  static const common = [
    '1 paket süt (200 ml) veya meyve suyu (200 ml) veya ayran (270-330 ml)',
    '1 adet meyve (150-200 g)',
    '1 paket kek (en az 35 g)',
    '1 adet çay',
    '1 adet 500 ml su',
  ];

  static const menus = [
    AlGoturMenu('Al Götür Menü 1', [
      'Kaşarlı soğuk sandviç (sandviç ekmeği + 100 g kaşar + söğüş + yeşillik) '
          'veya kaşarlı salamlı soğuk sandviç (50 g kaşar + 50 g piliç salam + '
          'söğüş + yeşillik)',
    ]),
    AlGoturMenu('Al Götür Menü 2', [
      '1 adet gözleme (150 g yufka + 100 g beyaz peynir / patates / ıspanak)',
    ]),
    AlGoturMenu('Al Götür Menü 3', [
      '2 adet simit / poğaça / açma',
      '2 paket (20 g) krem / labne peynir',
    ]),
    AlGoturMenu('Al Götür Menü 4', [
      'Kaşarlı tost (yarım ekmek veya sandviç ekmeği + 100 g kaşar + ketçap + '
          'mayonez) veya karışık tost (50 g kaşar + 50 g sucuk + ketçap + mayonez)',
    ]),
  ];
}
