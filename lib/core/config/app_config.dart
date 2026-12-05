import '../../features/university/university.dart';

/// Uygulamanın veri kaynakları.
///
/// Uygulama üniversite sitelerine doğrudan istek atmaz: çoğu tarayıcıdan gelen
/// isteklere izin vermediği (CORS) için web sürümü çalışmaz. Bunun yerine
/// `.github/workflows/sync-menus.yml` her gün menüleri bu repodaki
/// `data/<üni>/` klasörlerine kopyalar; KYK ve MSGSÜ menüleri PDF olduğu için
/// elle CSV'ye çevrilip konur. Hem mobil hem web aynı adresten okur.
class AppConfig {
  static const dataBaseUrl = String.fromEnvironment(
    'DATA_BASE_URL',
    defaultValue: 'https://raw.githubusercontent.com/talha24052050/yemekhane_app/main/data',
  );

  /// Yorum, beğeni ve fotoğraflar (Supabase `kampus-sofra` projesi).
  /// Bu anahtar herkese açık olacak şekilde tasarlanmıştır (publishable);
  /// yetkileri veritabanındaki RLS kuralları belirler.
  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://uxzzfvqvqndfkivttuqa.supabase.co',
  );
  static const supabaseKey = String.fromEnvironment(
    'SUPABASE_KEY',
    defaultValue: 'sb_publishable_TxpYWyddPzsmDkQZlmS5Fg_SVQiV8ux',
  );

  /// `flutter run --dart-define=MOCK=true` ile internetsiz sahte veri.
  static const useMockData = bool.fromEnvironment('MOCK');

  static String campusMonthUrl(University university, DateTime month) {
    final ext = university.format == MenuDataFormat.csv ? 'csv' : 'json';
    return '$dataBaseUrl/${university.id}/${university.id}-${_yyyyMm(month)}.$ext';
  }

  static String kykMonthUrl(String city, DateTime month) {
    final id = Kyk.sourceId(city);
    return '$dataBaseUrl/$id/$id-${_yyyyMm(month)}.csv';
  }

  static String _yyyyMm(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}';
}
