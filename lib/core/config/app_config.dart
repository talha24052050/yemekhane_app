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
    defaultValue:
        'https://raw.githubusercontent.com/talha24052050/yemekhane_app/main/data',
  );

  /// `flutter run --dart-define=MOCK=true` ile internetsiz sahte veri.
  static const useMockData = bool.fromEnvironment('MOCK');

  static String campusMonthUrl(University university, DateTime month) {
    final ext = university.format == MenuDataFormat.csv ? 'csv' : 'json';
    return '$dataBaseUrl/${university.id}/${university.id}-${_yyyyMm(month)}.$ext';
  }

  static String kykMonthUrl(DateTime month) =>
      '$dataBaseUrl/kyk/kyk-${_yyyyMm(month)}.csv';

  static String _yyyyMm(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}';
}
