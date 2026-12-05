import '../food_normalizer.dart';
import '../models/daily_menu_model.dart';

/// PDF'ten elle çevrilen aylık menü CSV'leri (KYK, MSGSÜ).
///
/// Biçim:
/// ```
/// tarih,ogun,yemek,kcal
/// 2026-12-01,kahvalti,Haşlanmış Yumurta,80
/// 2026-12-01,ogle,Mercimek Çorbası,
/// 2026-12-01,ogle_vej,Nohut Yemeği,
/// 2026-12-01,aksam,Etli Kuru Fasulye,390
/// ```
/// `ogun`: `kahvalti`, `ogle`, `ogle_vej`, `aksam`, `aksam_vej`.
/// `kcal` boş bırakılabilir. Yemek adında virgül olabilir.
/// `#` ile başlayan satırlar yorumdur. Dosyada `# ORNEK_VERI` satırı varsa
/// menü örnek veri olarak işaretlenir ve uygulamada bu belirtilir.
class MenuCsvParser {
  static const sampleMarker = 'ORNEK_VERI';

  static const _meals = {
    'kahvalti': MealKind.breakfast,
    'kahvaltı': MealKind.breakfast,
    'ogle': MealKind.lunch,
    'öğle': MealKind.lunch,
    'ogle_vej': MealKind.lunchVegetarian,
    'aksam': MealKind.dinner,
    'akşam': MealKind.dinner,
    'aksam_vej': MealKind.dinnerVegetarian,
  };

  static bool isSample(String csv) => csv.contains(sampleMarker);

  /// Gün → öğün → yemekler.
  static Map<DateTime, Map<MealKind, List<FoodItem>>> parse(String csv) {
    final result = <DateTime, Map<MealKind, List<FoodItem>>>{};

    for (final rawLine in csv.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#') || line.startsWith('tarih,')) {
        continue;
      }
      final parts = line.split(',');
      if (parts.length < 3) continue;

      final date = DateTime.tryParse(parts[0].trim());
      if (date == null) continue;
      final day = DateTime(date.year, date.month, date.day);

      final kind = _meals[parts[1].trim().toLowerCase()];
      if (kind == null) continue;

      // Yemek adında virgül olabilir: 4+ sütun varsa son sütun kalori kabul
      // edilir (sayı ya da boş).
      final last = parts.last.trim();
      final kcal = parts.length >= 4 ? int.tryParse(last) : null;
      final hasKcalColumn = parts.length >= 4 && (kcal != null || last.isEmpty);
      final rawName = parts
          .sublist(2, hasKcalColumn ? parts.length - 1 : parts.length)
          .join(',')
          .trim();
      final raw = kcal != null ? '$rawName ($kcal kcal)' : rawName;

      final item = FoodNormalizer.parse(
        raw,
        forceVegetarian:
            kind == MealKind.lunchVegetarian ||
            kind == MealKind.dinnerVegetarian,
      );
      if (item == null) continue;
      result.putIfAbsent(day, () => {}).putIfAbsent(kind, () => []).add(item);
    }
    return result;
  }
}

enum MealKind { breakfast, lunch, lunchVegetarian, dinner, dinnerVegetarian }

/// KYK İstanbul CSV'si (`data/kyk/kyk-YYYY-MM.csv`): sadece kahvaltı ve akşam.
class KykCsvParser {
  static Map<DateTime, KykMenu> parse(String csv) {
    final isSample = MenuCsvParser.isSample(csv);
    return {
      for (final entry in MenuCsvParser.parse(csv).entries)
        if (entry.value[MealKind.breakfast] != null ||
            entry.value[MealKind.dinner] != null)
          entry.key: KykMenu(
            breakfast: _meal(entry.value[MealKind.breakfast]),
            dinner: _meal(entry.value[MealKind.dinner]),
            isSample: isSample,
          ),
    };
  }
}

/// Üniversite CSV'si (ör. `data/msgsu/msgsu-YYYY-MM.csv`).
class CampusCsvParser {
  static Map<DateTime, CampusMenu> parse(String csv) {
    return {
      for (final entry in MenuCsvParser.parse(csv).entries)
        entry.key: CampusMenu(
          breakfast: _meal(entry.value[MealKind.breakfast]),
          lunch: _meal(entry.value[MealKind.lunch]),
          lunchVegetarian: _meal(entry.value[MealKind.lunchVegetarian]),
          dinner: _meal(entry.value[MealKind.dinner]),
          dinnerVegetarian: _meal(entry.value[MealKind.dinnerVegetarian]),
        ),
    }..removeWhere((_, menu) => menu.isEmpty);
  }
}

MealMenu? _meal(List<FoodItem>? items) =>
    items == null || items.isEmpty ? null : MealMenu(items);
