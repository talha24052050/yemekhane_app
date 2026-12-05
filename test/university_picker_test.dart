import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yemekhane_app/core/config/app_config.dart';
import 'package:yemekhane_app/core/theme/app_theme.dart';
import 'package:yemekhane_app/features/university/location/geo.dart';
import 'package:yemekhane_app/features/university/location/location_provider.dart';
import 'package:yemekhane_app/features/university/presentation/university_picker_page.dart';
import 'package:yemekhane_app/features/university/university.dart';
import 'package:yemekhane_app/features/university/university_cubit.dart';

class _FakeLocation extends LocationProvider {
  final GeoPoint? point;
  const _FakeLocation(this.point);

  @override
  Future<GeoPoint> current() async =>
      point ?? (throw const LocationFailure('Konum izni verilmedi.'));
}

const _davutpasa = GeoPoint(41.0262, 28.8895);
const _bebek = GeoPoint(41.0800, 29.0480);
const _goztepe = GeoPoint(40.9850, 29.0600);
const _maslak = GeoPoint(41.1080, 29.0200);
const _ankara = GeoPoint(39.92, 32.85);
const _trabzon = GeoPoint(41.00, 39.72);
const _odtuYakini = GeoPoint(39.8920, 32.7800);

Future<UniversityCubit> _pump(
  WidgetTester tester, {
  LocationProvider location = const _FakeLocation(null),
}) async {
  // Tüm üniversite listesi tek ekrana sığsın.
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final cubit = UniversityCubit();
  await cubit.load();
  await tester.pumpWidget(
    BlocProvider.value(
      value: cubit,
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        home: UniversityPickerPage(locationProvider: location),
      ),
    ),
  );
  return cubit;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('81 il var; İstanbul, Ankara ve Eskişehir destekleniyor', () {
    expect(turkishCities, hasLength(81));
    expect(turkishCities.toSet(), hasLength(81));
    expect(Universities.supportedCities, {
      'İstanbul',
      'Ankara',
      'Eskişehir',
      'İzmir',
      'Bursa',
      'Sakarya',
    });
    expect(turkishCities, containsAll(Universities.supportedCities));
  });

  test('veri adresleri biçime göre seçilir', () {
    final dec = DateTime(2026, 12);
    expect(
      AppConfig.campusMonthUrl(Universities.byId('itu')!, dec),
      endsWith('/itu/itu-2026-12.json'),
    );
    expect(
      AppConfig.campusMonthUrl(Universities.byId('msgsu')!, dec),
      endsWith('/msgsu/msgsu-2026-12.csv'),
    );
  });

  test('KYK listesi ile göre ayrılır', () {
    final dec = DateTime(2026, 12);
    expect(
      AppConfig.kykMonthUrl('İstanbul', dec),
      endsWith('/kyk/kyk-2026-12.csv'),
    );
    expect(
      AppConfig.kykMonthUrl('Eskişehir', dec),
      endsWith('/kykeskisehir/kykeskisehir-2026-12.csv'),
    );
    expect(Kyk.sourceId('Ankara'), 'kykankara');
    // Yorum kaynağı kuralı: ^[a-z]{2,16}$
    for (final city in Universities.supportedCities) {
      expect(Kyk.sourceId(city), matches(RegExp(r'^[a-z]{2,16}$')));
    }
  });

  test('ODTÜ/Bilkent konumu Ankara, ESOGÜ konumu Eskişehir', () {
    final odtu = Universities.byId('odtu')!.campuses.first.location;
    final esogu = Universities.byId('esogu')!.campuses.first.location;
    expect(CampusLocator.cityAt(odtu), 'Ankara');
    expect(CampusLocator.cityAt(esogu), 'Eskişehir');
    final near = CampusLocator.nearestCampus(
      const GeoPoint(39.8690, 32.7500),
      Universities.inCity('Ankara'),
    );
    expect(near?.university.id, 'bilkent');
  });

  group('CampusLocator', () {
    test('ili konumdan bulur (İstanbul\'un iki yakası ve komşu ilçeler)', () {
      expect(CampusLocator.cityAt(_davutpasa), 'İstanbul');
      expect(CampusLocator.cityAt(const GeoPoint(41.18, 29.60)), 'İstanbul');
      expect(CampusLocator.cityAt(const GeoPoint(41.08, 28.24)), 'İstanbul');
      expect(CampusLocator.cityAt(const GeoPoint(40.80, 29.43)), 'Kocaeli');
      expect(CampusLocator.cityAt(const GeoPoint(41.16, 27.80)), 'Tekirdağ');
      expect(CampusLocator.cityAt(_ankara), 'Ankara');
      expect(CampusLocator.cityAt(const GeoPoint(38.42, 27.14)), 'İzmir');
      expect(CampusLocator.cityAt(const GeoPoint(40.2245, 28.8720)), 'Bursa');
      expect(CampusLocator.cityAt(const GeoPoint(40.7420, 30.3330)), 'Sakarya');
      expect(CampusLocator.cityAt(_trabzon), 'Trabzon');
    });

    test('en yakın kampüsün üniversitesini seçer', () {
      final ist = Universities.inCity('İstanbul');
      String near(GeoPoint p) =>
          CampusLocator.nearestCampus(p, ist)!.university.id;
      expect(near(_davutpasa), 'ytu');
      expect(near(_bebek), 'boun');
      expect(near(_goztepe), 'marmara');
      expect(near(_maslak), 'itu');
      expect(near(const GeoPoint(40.9900, 28.7300)), 'iu'); // Avcılar
      expect(CampusLocator.nearestCampus(_ankara, const []), isNull);
    });

    test('her üniversitenin kampüs konumu var ve referans iller listede', () {
      for (final u in Universities.all) {
        expect(u.campuses, isNotEmpty, reason: u.id);
      }
      expect(formatDistance(0.85), '850 m');
      expect(formatDistance(2.34), '2,3 km');
    });
  });

  testWidgets('Konumumla bul: İstanbul\'da en yakın okulu seçer ve kaydeder', (
    tester,
  ) async {
    final cubit = await _pump(tester, location: const _FakeLocation(_bebek));
    await tester.tap(find.text('Konumumla bul'));
    await tester.pumpAndSettle();
    expect(cubit.state.university?.id, 'boun');
    expect(find.textContaining('Konumuna göre Boğaziçi'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('selected_university'), 'boun');
  });

  testWidgets('Konumumla bul: Ankara\'da en yakın kampüsü seçer', (
    tester,
  ) async {
    final cubit = await _pump(
      tester,
      location: const _FakeLocation(_odtuYakini),
    );
    await tester.tap(find.text('Konumumla bul'));
    await tester.pumpAndSettle();
    expect(cubit.state.university?.id, 'odtu');
  });

  testWidgets('Konumumla bul: desteklenmeyen ilde "ileride eklenecek" der', (
    tester,
  ) async {
    final cubit = await _pump(tester, location: const _FakeLocation(_trabzon));
    await tester.tap(find.text('Konumumla bul'));
    await tester.pumpAndSettle();
    expect(find.text('Trabzon ileride eklenecek'), findsOneWidget);
    expect(cubit.state.university, isNull);
  });

  testWidgets('izin verilmezse mesaj gösterir, elle seçim çalışır', (
    tester,
  ) async {
    final cubit = await _pump(tester);
    expect(find.textContaining('Konumuna izin verirsen'), findsOneWidget);
    await tester.tap(find.text('Konumumla bul'));
    await tester.pumpAndSettle();
    expect(find.text('Konum izni verilmedi.'), findsOneWidget);
    expect(cubit.state.university, isNull);

    await tester.enterText(find.byType(TextField), 'İstanbul');
    await tester.pump();
    await tester.tap(find.widgetWithText(ListTile, 'İstanbul'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Marmara Üniversitesi'));
    await tester.pumpAndSettle();
    expect(cubit.state.university?.id, 'marmara');
  });

  testWidgets('desteklenmeyen il seçilince "ileride eklenecek" der', (
    tester,
  ) async {
    await _pump(tester);
    await tester.enterText(find.byType(TextField), 'Trabzon');
    await tester.pump();
    await tester.tap(find.widgetWithText(ListTile, 'Trabzon'));
    await tester.pumpAndSettle();
    expect(find.text('Trabzon ileride eklenecek'), findsOneWidget);

    await tester.tap(find.text('Başka il seç'));
    await tester.pumpAndSettle();
    expect(find.text('Hangi ildesin?'), findsOneWidget);
  });

  testWidgets('İstanbul seçilince üniversite listesi, seçim kaydedilir', (
    tester,
  ) async {
    final cubit = await _pump(tester);
    // Türkçe küçük harfle aranınca da bulur.
    await tester.enterText(find.byType(TextField), 'istanbul');
    await tester.pump();
    await tester.tap(find.widgetWithText(ListTile, 'İstanbul'));
    await tester.pumpAndSettle();

    for (final u in Universities.inCity('İstanbul')) {
      expect(find.text(u.name), findsOneWidget);
    }

    await tester.tap(find.text('Boğaziçi Üniversitesi'));
    await tester.pumpAndSettle();
    expect(cubit.state.university?.id, 'boun');

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('selected_university'), 'boun');

    // Uygulama yeniden açılınca kayıtlı seçim geri gelir.
    final reopened = UniversityCubit();
    await reopened.load();
    expect(reopened.state.university?.id, 'boun');
  });
}
