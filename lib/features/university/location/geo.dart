import 'dart:math' as math;

import 'package:equatable/equatable.dart';

import '../university.dart';

class GeoPoint extends Equatable {
  final double latitude;
  final double longitude;

  const GeoPoint(this.latitude, this.longitude);

  /// İki nokta arasındaki kuş uçuşu mesafe (km, haversine).
  double distanceKm(GeoPoint other) {
    const earthRadiusKm = 6371.0;
    double rad(double deg) => deg * math.pi / 180;
    final dLat = rad(other.latitude - latitude);
    final dLon = rad(other.longitude - longitude);
    final a =
        math.pow(math.sin(dLat / 2), 2) +
        math.cos(rad(latitude)) *
            math.cos(rad(other.latitude)) *
            math.pow(math.sin(dLon / 2), 2);
    return 2 * earthRadiusKm * math.asin(math.sqrt(a));
  }

  @override
  List<Object?> get props => [latitude, longitude];
}

class Campus extends Equatable {
  final String name;
  final GeoPoint location;

  const Campus(this.name, this.location);

  @override
  List<Object?> get props => [name, location];
}

/// Konuma göre bulunan üniversite ve en yakın kampüsü.
class NearestCampus {
  final University university;
  final Campus campus;
  final double distanceKm;

  const NearestCampus(this.university, this.campus, this.distanceKm);
}

/// Konumdan il ve en yakın üniversiteyi bulur. Tamamen cihazda çalışır:
/// konum hiçbir servise gönderilmez.
class CampusLocator {
  /// Konumun hangi ilde olduğunu tahmin eder: en yakın referans noktasının ili.
  /// Referans noktaları il merkezleri; geniş ya da sınırı karışık iller için
  /// (İstanbul, Kocaeli, Tekirdağ) ilçe noktaları da var. Sınıra çok yakın
  /// yerlerde yanılabilir; kullanıcı her zaman elle değiştirebilir.
  static String cityAt(GeoPoint point) {
    var best = _referencePoints.first;
    var bestDistance = double.infinity;
    for (final ref in _referencePoints) {
      final d = point.distanceKm(ref.$2);
      if (d < bestDistance) {
        bestDistance = d;
        best = ref;
      }
    }
    return best.$1;
  }

  /// Verilen üniversiteler içinde en yakın kampüs; kampüs bilgisi yoksa null.
  static NearestCampus? nearestCampus(
    GeoPoint point,
    Iterable<University> universities,
  ) {
    NearestCampus? best;
    for (final university in universities) {
      for (final campus in university.campuses) {
        final d = point.distanceKm(campus.location);
        if (best == null || d < best.distanceKm) {
          best = NearestCampus(university, campus, d);
        }
      }
    }
    return best;
  }

  static const _referencePoints = <(String, GeoPoint)>[
    // İstanbul: il çok geniş, iki yakada ilçe noktaları.
    ('İstanbul', GeoPoint(41.01, 28.98)), // Fatih
    ('İstanbul', GeoPoint(41.07, 28.25)), // Silivri
    ('İstanbul', GeoPoint(41.14, 28.46)), // Çatalca
    ('İstanbul', GeoPoint(41.02, 28.58)), // Büyükçekmece
    ('İstanbul', GeoPoint(41.18, 28.74)), // Arnavutköy
    ('İstanbul', GeoPoint(41.17, 29.05)), // Sarıyer
    ('İstanbul', GeoPoint(41.13, 29.10)), // Beykoz
    ('İstanbul', GeoPoint(41.18, 29.61)), // Şile
    ('İstanbul', GeoPoint(40.99, 29.03)), // Kadıköy
    ('İstanbul', GeoPoint(41.03, 29.18)), // Çekmeköy
    ('İstanbul', GeoPoint(40.88, 29.25)), // Pendik
    ('İstanbul', GeoPoint(40.82, 29.30)), // Tuzla
    // İstanbul'a komşu ilçeler, il merkezinden uzak oldukları için.
    ('Kocaeli', GeoPoint(40.80, 29.43)), // Gebze
    ('Tekirdağ', GeoPoint(41.16, 27.80)), // Çorlu
    // İl merkezleri.
    ('Adana', GeoPoint(37.00, 35.32)),
    ('Adıyaman', GeoPoint(37.76, 38.28)),
    ('Afyonkarahisar', GeoPoint(38.76, 30.54)),
    ('Ağrı', GeoPoint(39.72, 43.05)),
    ('Aksaray', GeoPoint(38.37, 34.03)),
    ('Amasya', GeoPoint(40.65, 35.83)),
    ('Ankara', GeoPoint(39.93, 32.86)),
    ('Antalya', GeoPoint(36.89, 30.71)),
    ('Ardahan', GeoPoint(41.11, 42.70)),
    ('Artvin', GeoPoint(41.18, 41.82)),
    ('Aydın', GeoPoint(37.85, 27.85)),
    ('Balıkesir', GeoPoint(39.65, 27.88)),
    ('Bartın', GeoPoint(41.64, 32.34)),
    ('Batman', GeoPoint(37.88, 41.13)),
    ('Bayburt', GeoPoint(40.26, 40.23)),
    ('Bilecik', GeoPoint(40.14, 29.98)),
    ('Bingöl', GeoPoint(38.88, 40.50)),
    ('Bitlis', GeoPoint(38.40, 42.11)),
    ('Bolu', GeoPoint(40.74, 31.61)),
    ('Burdur', GeoPoint(37.72, 30.29)),
    ('Bursa', GeoPoint(40.19, 29.06)),
    ('Çanakkale', GeoPoint(40.15, 26.41)),
    ('Çankırı', GeoPoint(40.60, 33.62)),
    ('Çorum', GeoPoint(40.55, 34.95)),
    ('Denizli', GeoPoint(37.78, 29.09)),
    ('Diyarbakır', GeoPoint(37.91, 40.24)),
    ('Düzce', GeoPoint(40.84, 31.16)),
    ('Edirne', GeoPoint(41.68, 26.56)),
    ('Elazığ', GeoPoint(38.67, 39.22)),
    ('Erzincan', GeoPoint(39.75, 39.49)),
    ('Erzurum', GeoPoint(39.90, 41.27)),
    ('Eskişehir', GeoPoint(39.78, 30.52)),
    ('Gaziantep', GeoPoint(37.07, 37.38)),
    ('Giresun', GeoPoint(40.91, 38.39)),
    ('Gümüşhane', GeoPoint(40.46, 39.48)),
    ('Hakkari', GeoPoint(37.57, 43.74)),
    ('Hatay', GeoPoint(36.20, 36.16)),
    ('Iğdır', GeoPoint(39.92, 44.04)),
    ('Isparta', GeoPoint(37.76, 30.55)),
    ('İzmir', GeoPoint(38.42, 27.14)),
    ('Kahramanmaraş', GeoPoint(37.58, 36.93)),
    ('Karabük', GeoPoint(41.20, 32.62)),
    ('Karaman', GeoPoint(37.18, 33.22)),
    ('Kars', GeoPoint(40.60, 43.10)),
    ('Kastamonu', GeoPoint(41.38, 33.78)),
    ('Kayseri', GeoPoint(38.73, 35.48)),
    ('Kilis', GeoPoint(36.72, 37.12)),
    ('Kırıkkale', GeoPoint(39.85, 33.51)),
    ('Kırklareli', GeoPoint(41.73, 27.22)),
    ('Kırşehir', GeoPoint(39.15, 34.16)),
    ('Kocaeli', GeoPoint(40.77, 29.92)),
    ('Konya', GeoPoint(37.87, 32.48)),
    ('Kütahya', GeoPoint(39.42, 29.98)),
    ('Malatya', GeoPoint(38.35, 38.31)),
    ('Manisa', GeoPoint(38.61, 27.43)),
    ('Mardin', GeoPoint(37.31, 40.74)),
    ('Mersin', GeoPoint(36.81, 34.64)),
    ('Muğla', GeoPoint(37.22, 28.36)),
    ('Muş', GeoPoint(38.74, 41.49)),
    ('Nevşehir', GeoPoint(38.62, 34.71)),
    ('Niğde', GeoPoint(37.97, 34.68)),
    ('Ordu', GeoPoint(40.98, 37.88)),
    ('Osmaniye', GeoPoint(37.07, 36.25)),
    ('Rize', GeoPoint(41.02, 40.52)),
    ('Sakarya', GeoPoint(40.78, 30.40)),
    ('Samsun', GeoPoint(41.29, 36.33)),
    ('Şanlıurfa', GeoPoint(37.16, 38.79)),
    ('Siirt', GeoPoint(37.93, 41.94)),
    ('Sinop', GeoPoint(42.03, 35.15)),
    ('Şırnak', GeoPoint(37.52, 42.46)),
    ('Sivas', GeoPoint(39.75, 37.02)),
    ('Tekirdağ', GeoPoint(40.98, 27.51)),
    ('Tokat', GeoPoint(40.31, 36.55)),
    ('Trabzon', GeoPoint(41.00, 39.72)),
    ('Tunceli', GeoPoint(39.11, 39.55)),
    ('Uşak', GeoPoint(38.68, 29.41)),
    ('Van', GeoPoint(38.49, 43.38)),
    ('Yalova', GeoPoint(40.65, 29.27)),
    ('Yozgat', GeoPoint(39.82, 34.81)),
    ('Zonguldak', GeoPoint(41.46, 31.79)),
  ];
}
