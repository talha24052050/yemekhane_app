import 'dart:async';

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

    try {
      // Kampüs bulmak için yaklaşık konum yeter; hızlı ve pil dostu.
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 15),
        ),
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

  Future<GeoPoint?> _lastKnown() async {
    try {
      final p = await Geolocator.getLastKnownPosition();
      return p == null ? null : GeoPoint(p.latitude, p.longitude);
    } catch (_) {
      return null; // web'de desteklenmiyor
    }
  }
}
