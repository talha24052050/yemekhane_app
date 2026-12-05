import 'dart:convert';

import '../food_normalizer.dart';
import '../models/daily_menu_model.dart';

/// `tool/sync_menus.py`'nin yazdığı ortak biçim (`data/<id>/<id>-YYYY-MM.json`):
/// ```json
/// {"source": "sks.istanbul.edu.tr", "days": [
///   {"date": "2026-12-01", "breakfast": ["..."], "lunch": ["..."],
///    "lunchVegetarian": ["..."], "dinner": ["..."], "dinnerVegetarian": ["..."]}
/// ]}
/// ```
/// Olmayan öğünün anahtarı hiç yoktur. Yemek adları kaynaktaki gibidir;
/// büyük harf düzeltme ve sınıflandırma [FoodNormalizer]'da yapılır.
class CampusJsonParser {
  static Map<DateTime, CampusMenu> parse(String body) {
    final decoded = jsonDecode(body);
    final days = decoded is Map<String, dynamic> ? decoded['days'] : null;
    if (days is! List) return {};

    final result = <DateTime, CampusMenu>{};
    for (final day in days.whereType<Map<String, dynamic>>()) {
      final date = DateTime.tryParse(day['date'] as String? ?? '');
      if (date == null) continue;
      final menu = CampusMenu(
        breakfast: _meal(day['breakfast']),
        lunch: _meal(day['lunch']),
        lunchVegetarian: _meal(day['lunchVegetarian'], vegetarian: true),
        dinner: _meal(day['dinner']),
        dinnerVegetarian: _meal(day['dinnerVegetarian'], vegetarian: true),
      );
      if (menu.isEmpty) continue;
      result[DateTime(date.year, date.month, date.day)] = menu;
    }
    return result;
  }

  static MealMenu? _meal(Object? list, {bool vegetarian = false}) {
    if (list is! List) return null;
    final items = list
        .whereType<String>()
        .map((raw) => FoodNormalizer.parse(raw, forceVegetarian: vegetarian))
        .whereType<FoodItem>()
        .toList();
    return items.isEmpty ? null : MealMenu(items);
  }
}
