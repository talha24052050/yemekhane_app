import 'package:flutter_test/flutter_test.dart';
import 'package:yemekhane_app/features/menu/data/kyk_al_gotur.dart';

void main() {
  test('KYK al götür: 4 paket, her birinde ana ürün ve ortak kalemler', () {
    expect(KykAlGotur.menus.map((m) => m.title), [
      'Al Götür Menü 1',
      'Al Götür Menü 2',
      'Al Götür Menü 3',
      'Al Götür Menü 4',
    ]);
    for (final menu in KykAlGotur.menus) {
      expect(menu.items, isNotEmpty);
    }
    expect(KykAlGotur.common, contains('1 adet 500 ml su'));
  });
}
