import 'dart:convert';

import '../food_normalizer.dart';
import '../models/daily_menu_model.dart';

/// YTÜ SKS API'sinin aylık JSON yanıtını ayrıştırır.
///
/// Kaynak: `https://sks.yildiz.edu.tr/api/food-menu?type=student_food_menu&list_date=YYYYMM`
/// Her gün bir nesne; `lunch_menu` / `dinner_menu` normal menü,
/// `lunch2_menu` / `dinner2_menu` vejetaryen alternatif. Her yemek bir `<p>` etiketi.
class YtuMenuParser {
  static final _paragraph = RegExp(r'<p[^>]*>(.*?)</p>', dotAll: true);
  static final _tag = RegExp(r'<[^>]+>');

  static Map<DateTime, CampusMenu> parse(String body) {
    final decoded = jsonDecode(body);
    if (decoded is! List) return {};

    final result = <DateTime, CampusMenu>{};
    for (final day in decoded.whereType<Map<String, dynamic>>()) {
      final date = _parseDate(day['date'] as String?);
      if (date == null) continue;

      final menu = CampusMenu(
        lunch: _meal(day['lunch_menu']),
        lunchVegetarian: _meal(day['lunch2_menu'], vegetarian: true),
        dinner: _meal(day['dinner_menu']),
        dinnerVegetarian: _meal(day['dinner2_menu'], vegetarian: true),
      );
      if (menu.lunch == null && menu.dinner == null) continue;
      result[date] = menu;
    }
    return result;
  }

  /// "02-11-2026" → DateTime(2026, 11, 2)
  static DateTime? _parseDate(String? raw) {
    final parts = raw?.split('-');
    if (parts == null || parts.length != 3) return null;
    final d = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final y = int.tryParse(parts[2]);
    if (d == null || m == null || y == null) return null;
    return DateTime(y, m, d);
  }

  static MealMenu? _meal(Object? html, {bool vegetarian = false}) {
    if (html is! String || html.trim().isEmpty) return null;
    final items = _paragraph
        .allMatches(html)
        .map((m) => _unescape(m.group(1)!.replaceAll(_tag, '')))
        .map((line) => FoodNormalizer.parse(line, forceVegetarian: vegetarian))
        .whereType<FoodItem>()
        .toList();
    return items.isEmpty ? null : MealMenu(items);
  }

  static String _unescape(String s) => s
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&amp;', '&')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>');
}
