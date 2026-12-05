import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yemekhane_app/core/config/app_config.dart';
import 'package:yemekhane_app/core/theme/app_theme.dart';
import 'package:yemekhane_app/features/university/presentation/university_picker_page.dart';
import 'package:yemekhane_app/features/university/university.dart';
import 'package:yemekhane_app/features/university/university_cubit.dart';

Future<UniversityCubit> _pump(WidgetTester tester) async {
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
        home: const UniversityPickerPage(),
      ),
    ),
  );
  return cubit;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('81 il var, desteklenen tek il İstanbul', () {
    expect(turkishCities, hasLength(81));
    expect(turkishCities.toSet(), hasLength(81));
    expect(Universities.supportedCities, {'İstanbul'});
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

  testWidgets('İstanbul dışı il seçilince "ileride eklenecek" der', (
    tester,
  ) async {
    await _pump(tester);
    await tester.enterText(find.byType(TextField), 'Ankara');
    await tester.pump();
    await tester.tap(find.widgetWithText(ListTile, 'Ankara'));
    await tester.pumpAndSettle();
    expect(find.text('Ankara ileride eklenecek'), findsOneWidget);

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
