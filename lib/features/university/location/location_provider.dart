import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import 'geo.dart';

/// Konum alınamadığında kullanıcıya gösterilecek mesajla fırlatılır.
class LocationFailure implements Exception {
  final String message;
  const LocationFailure(this.message);

  @override
  String toString() => message;
}

/// Cihazın konumu. Testlerde sahtesi verilir.
abstract class LocationProvider {
  const LocationProvider();

  /// İzin ister (gerekirse) ve yaklaşık konumu döner.
  /// Konum alınamazsa [LocationFailure] fırlatır.
  Future<GeoPoint> current();
}

class GeolocatorLocationProvider extends LocationProvider {
  const GeolocatorLocationProvider();

  @override
  Future<GeoPoint> current() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationFailure(
        'Cihazında konum kapalı. Açıp tekrar dene ya da listeden seç.',
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const LocationFailure(
        'Konum izni verilmedi. Listeden elle seçebilirsin.',
      );
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationFailure(
        'Konum izni kapalı. Ayarlardan açabilir ya da listeden seçebilirsin.',
      );
    }

    // Telefonun yakın zamanda bildiği konum varsa beklemeden onu kullan:
    // kampüs bulmak için birkaç dakikalık konum yeterince doğru.
    final recent = await _lastKnown(maxAge: _maxAge);
    if (recent != null) return recent;

    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: _settings(),
      );
      return GeoPoint(position.latitude, position.longitude);
    } on TimeoutException {
      final last = await _lastKnown();
      if (last != null) return last;
      throw const LocationFailure(
        'Konum bulunamadı. Tekrar dene ya da listeden seç.',
      );
    } on LocationFailure {
      rethrow;
    } catch (_) {
      throw const LocationFailure(
        'Konum alınamadı. Listeden elle seçebilirsin.',
      );
    }
  }

  static const _maxAge = Duration(minutes: 10);
  static const _timeLimit = Duration(seconds: 10);

  /// Platforma göre hızlı konum ayarı. Önceki ayar (her yerde
  /// `LocationAccuracy.low`, önbelleksiz) yavaştı:
  /// * Android'de `low` = PRIORITY_LOW_POWER; Fused Location kendisi konum
  ///   aramaz, başka bir uygulama konum isteyene kadar bekleyebilir.
  ///   `medium` (BALANCED) Wi-Fi/baz istasyonundan 1-3 sn'de bulur; sadece
  ///   yaklaşık konum izni olduğu için sonuç yine yaklaşıktır.
  /// * Web'de `maximumAge` 0 olunca tarayıcı her seferinde sıfırdan arar.
  LocationSettings _settings() {
    if (kIsWeb) {
      return WebSettings(
        accuracy: LocationAccuracy.low,
        maximumAge: _maxAge,
        timeLimit: _timeLimit,
      );
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.medium,
        maxUpdateAge: _maxAge,
        timeLimit: _timeLimit,
      );
    }
    return const LocationSettings(
      accuracy: LocationAccuracy.low,
      timeLimit: _timeLimit,
    );
  }

  /// Cihazın son bildiği konum; [maxAge] verilirse ondan eskisi yok sayılır.
  Future<GeoPoint?> _lastKnown({Duration? maxAge}) async {
    // Web'de yok; orada WebSettings.maximumAge aynı işi görür.
    if (kIsWeb) return null;
    try {
      final p = await Geolocator.getLastKnownPosition();
      if (p == null) return null;
      if (maxAge != null && DateTime.now().difference(p.timestamp) > maxAge) {
        return null;
      }
      return GeoPoint(p.latitude, p.longitude);
    } catch (_) {
      return null;
    }
  }
}
