import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yemekhane_app/features/menu/data/food_normalizer.dart';
import 'package:yemekhane_app/features/menu/data/models/daily_menu_model.dart';
import 'package:yemekhane_app/features/menu/data/sources/campus_json_parser.dart';
import 'package:yemekhane_app/features/menu/data/sources/menu_csv_parser.dart';
import 'package:yemekhane_app/features/menu/data/sources/ytu_menu_parser.dart';

void main() {
  group('FoodNormalizer', () {
    test('kaloriyi ayırır ve Türkçe başlık harfine çevirir', () {
      final item = FoodNormalizer.parse('EZOGELİN ÇORBA (130 kcal)')!;
      expect(item.name, 'Ezogelin Çorba');
      expect(item.calories, 130);
      expect(item.category, FoodCategory.soup);
    });

    test('boşluksuz kalori yazımını da tanır', () {
      final item = FoodNormalizer.parse('PİRİNÇ PİLAV(350kcal)')!;
      expect(item.name, 'Pirinç Pilav');
      expect(item.calories, 350);
      expect(item.category, FoodCategory.sideDish);
    });

    test('parantez içi notu küçük harfle korur', () {
      final item = FoodNormalizer.parse('TAVUK BAGET(el.dil.pat) (350 kcal)')!;
      expect(item.name, 'Tavuk Baget (el.dil.pat)');
      expect(item.isVegetarian, isFalse);
      expect(item.isHighProtein, isTrue);
      expect(item.category, FoodCategory.mainDish);
    });

    test('V. önekini vejetaryen olarak işaretler', () {
      final item = FoodNormalizer.parse('V.BEZELYE YEMEĞİ (260 kcal)')!;
      expect(item.name, 'Bezelye Yemeği');
      expect(item.isVegetarian, isTrue);
    });

    test('bilinen yazım hatasını düzeltir', () {
      final item = FoodNormalizer.parse('AYRNA/MEYVE SUYU (120 kcal)')!;
      expect(item.name, 'Ayran / Meyve Suyu');
      expect(item.category, FoodCategory.dessertOrDrink);
    });

    test('I ve İ harflerini doğru dönüştürür', () {
      expect(FoodNormalizer.parse('IZGARA KÖFTE')!.name, 'Izgara Köfte');
      expect(FoodNormalizer.parse('İSKENDER KÖFTE')!.name, 'İskender Köfte');
    });

    test('mercimek köftesi vejetaryendir', () {
      expect(
        FoodNormalizer.parse('YEŞİL MERCİMEK KÖFTE')!.isVegetarian,
        isTrue,
      );
    });

    test('tavuk göğsü tatlıdır, hünkar beğendi etlidir', () {
      final tatli = FoodNormalizer.parse('TARÇINLI TAVUK GÖĞSÜ/MEYVE')!;
      expect(tatli.category, FoodCategory.dessertOrDrink);
      expect(tatli.isVegetarian, isTrue);
      expect(FoodNormalizer.parse('HÜNKAR BEĞENDİ')!.isVegetarian, isFalse);
    });

    test('omlet ve kroket etli sayılmaz (kelime içindeki "et")', () {
      expect(FoodNormalizer.parse('Sade Omlet')!.isVegetarian, isTrue);
      expect(FoodNormalizer.parse('Patates Kroket')!.isVegetarian, isTrue);
      expect(FoodNormalizer.parse('ETLİ NOHUT')!.isVegetarian, isFalse);
      expect(FoodNormalizer.parse('SEBZELİ ET SOTE')!.isVegetarian, isFalse);
    });

    test('yumurtalı yemek söğüşle birlikte de ana yemektir', () {
      final item = FoodNormalizer.parse('Haşlanmış Yumurta+Domates-Salatalık')!;
      expect(item.name, 'Haşlanmış Yumurta + Domates-Salatalık');
      expect(item.category, FoodCategory.mainDish);
    });

    test('KYK akşam menüsündeki seçenekli satırlar', () {
      expect(
        FoodNormalizer.parse('Nohut Yemeği / Mücver Kızartması + Yoğurt')!
            .category,
        FoodCategory.mainDish,
      );
      expect(
        FoodNormalizer.parse(
          'Patates Kızartması / Garnitürlü Makarna Salatası',
        )!.category,
        FoodCategory.sideDish,
      );
      expect(
        FoodNormalizer.parse('Halka / Tulumba Tatlısı')!.category,
        FoodCategory.dessertOrDrink,
      );
      expect(
        FoodNormalizer.parse('Fırında Palamut + Limon')!.isVegetarian,
        isFalse,
      );
    });

    test('birimleri küçük harf bırakır', () {
      expect(FoodNormalizer.parse('500 ML SU')!.name, '500 ml Su');
    });

    test('boş satırları ve başlık satırlarını atlar', () {
      expect(FoodNormalizer.parse(' '), isNull);
      expect(FoodNormalizer.parse('AKŞAM'), isNull);
    });
  });

  group('FoodNormalizer: diğer üniversitelerin yazımları', () {
    FoodItem parse(String s) => FoodNormalizer.parse(s)!;

    test('"turşusu" içecek değildir, "meyve suyu" içecektir', () {
      expect(parse('KIRMIZI PANCAR TURŞUSU').category, FoodCategory.sideDish);
      expect(parse('MEYVE SUYU').category, FoodCategory.dessertOrDrink);
    });

    test('kısaltmalı ve yöresel etli yemekler', () {
      for (final name in [
        'Kıy. Taze Fasulye',
        'Adana Dürüm',
        'Cordon Bleu',
        'Ankara Tava',
        'Şehriyeli Dana Güveç',
        'Bolenez Soslu Makarna',
        'Kaşarlı Cantık',
        'Mezgit Pane',
        'Böfstrogonof',
      ]) {
        expect(parse(name).isVegetarian, isFalse, reason: name);
      }
    });

    test('hamburger, soğan halkası, içecekler', () {
      expect(parse('Hamburger').isVegetarian, isFalse);
      expect(parse('Vegan Hamburger').isVegetarian, isTrue);
      expect(
        parse('Patates Kızartması-Soğan Halkası').category,
        FoodCategory.sideDish,
      );
      for (final name in ['Ice tea/Limonata/Ayran', 'Limonata', 'Soda']) {
        expect(
          parse(name).category,
          FoodCategory.dessertOrDrink,
          reason: name,
        );
      }
      expect(parse('Tahin Pekmez').category, FoodCategory.dessertOrDrink);
      expect(parse('Tereyağı').category, FoodCategory.sideDish);
      expect(parse('Tereyağlı Pirinç Pilav').category, FoodCategory.sideDish);
    });

    test('paçanga böreği paça değildir', () {
      expect(parse('Peynirli Paçanga Böreği').isVegetarian, isTrue);
      expect(parse('Pastırmalı Paçanga Böreği').isVegetarian, isFalse);
    });
  });

  group('YtuMenuParser', () {
    final body = File('test/fixtures/ytu-2026-11.json').readAsStringSync();
    final menus = YtuMenuParser.parse(body);

    test('Kasım 2026: 21 hafta içi günü okur', () {
      expect(menus.length, 21);
      expect(menus.keys.every((d) => d.weekday <= DateTime.friday), isTrue);
    });

    test('2 Kasım öğle ve vejetaryen menüsünü ayırır', () {
      final day = menus[DateTime(2026, 11, 2)]!;
      expect(day.lunch!.items.first.name, 'Ezogelin Çorba');
      expect(day.lunch!.items[1].name, 'Sebzeli Et Sote');
      expect(day.lunchVegetarian!.items[1].name, 'Bezelye Yemeği');
      expect(day.lunchVegetarian!.items.every((i) => i.isVegetarian), isTrue);
      expect(day.dinner!.items[1].name, 'Tavuk Baget (el.dil.pat)');
    });

    test('&nbsp; ile başlayan boş satırları atlar', () {
      final day = menus[DateTime(2026, 11, 2)]!;
      expect(day.dinnerVegetarian!.items.first.name, 'Mantar Çorba');
    });

    test('boş ay için boş sonuç döner', () {
      expect(YtuMenuParser.parse('[]'), isEmpty);
    });
  });

  group('KykCsvParser', () {
    const csv = '''
tarih,ogun,yemek,kcal
2026-12-01,kahvalti,Haşlanmış Yumurta,80
2026-12-01,kahvalti,500 ml Su,
2026-12-01,aksam,Mercimek Çorbası,170
2026-12-01,aksam,Domates, Biber Kızartma,120
2026-12-02,aksam,Tavuk Sote,330
''';

    test('günleri ve öğünleri ayırır', () {
      final menus = KykCsvParser.parse(csv);
      expect(menus.length, 2);
      final first = menus[DateTime(2026, 12, 1)]!;
      expect(first.breakfast!.items.length, 2);
      expect(first.dinner!.items.length, 2);
      expect(first.isSample, isFalse);
      expect(menus[DateTime(2026, 12, 2)]!.breakfast, isNull);
    });

    test('virgüllü yemek adını ve boş kaloriyi destekler', () {
      final first = KykCsvParser.parse(csv)[DateTime(2026, 12, 1)]!;
      expect(first.dinner!.items[1].name, 'Domates, Biber Kızartma');
      expect(first.dinner!.items[1].calories, 120);
      expect(first.breakfast!.items[1].calories, 0);
    });

    test('ORNEK_VERI işaretini okur', () {
      final menus = KykCsvParser.parse('# ORNEK_VERI\n$csv');
      expect(menus.values.every((m) => m.isSample), isTrue);
    });

    test('repodaki Aralık dosyası okunabilir', () {
      final file = File('data/kyk/kyk-2026-12.csv').readAsStringSync();
      final menus = KykCsvParser.parse(file);
      expect(menus.length, 31);
      expect(menus.values.every((m) => m.breakfast != null), isTrue);
      expect(menus.values.every((m) => m.dinner != null), isTrue);
      expect(menus.values.any((m) => m.isSample), isFalse);
    });
  });

  group('CampusJsonParser (tool/sync_menus.py çıktısı)', () {
    Map<DateTime, CampusMenu> fixture(String uni) => CampusJsonParser.parse(
      File('test/fixtures/$uni-2026-12.json').readAsStringSync(),
    );
    final dec8 = DateTime(2026, 12, 8);

    test('İÜ: kahvaltı, öğle, akşam ve vegan menü', () {
      final menu = fixture('iu')[dec8]!;
      expect(
        menu.breakfast!.items.map((e) => e.name),
        contains('Kaşar Peynir'),
      );
      expect(menu.lunch!.items.map((e) => e.name), contains('İzmir Köfte'));
      expect(menu.lunchVegetarian!.items.every((e) => e.isVegetarian), isTrue);
      expect(menu.dinnerVegetarian, isNotNull);
    });

    test('İÜ: hafta sonu günleri yok', () {
      final menus = fixture('iu');
      expect(menus.keys.any((d) => d.weekday == DateTime.sunday), isFalse);
    });

    test('Boğaziçi: Zy. kısaltmalı yemekler ve vegan akşam', () {
      final menu = fixture('boun')[dec8]!;
      expect(menu.lunch!.items.first.category, FoodCategory.soup);
      expect(
        menu.dinnerVegetarian!.items.map((e) => e.name),
        contains('Mücver'),
      );
    });

    test('GSÜ: standart ve vegan menü ayrı', () {
      final menu = fixture('gsu')[dec8]!;
      expect(menu.lunch!.items.map((e) => e.name), contains('Etli Dolma'));
      expect(
        menu.lunchVegetarian!.items.map((e) => e.name),
        contains('Etsiz Sarma'),
      );
    });

    test('İTÜ: BÜYÜK HARFLİ adları düzeltir, ana yemeği bulur', () {
      final menu = fixture('itu')[dec8]!;
      final names = menu.lunch!.items.map((e) => e.name).toList();
      expect(names.first, 'Mercimek Çorbası');
      final main = menu.lunch!.items.firstWhere(
        (e) => e.name == 'Pideli Köfte',
      );
      expect(main.category, FoodCategory.mainDish);
      expect(main.isVegetarian, isFalse);
    });

    test('Marmara: kalori, alternatif yemek ve vejetaryen menü', () {
      final menu = fixture('marmara')[DateTime(2026, 12, 1)]!;
      final names = menu.lunch!.items.map((e) => e.name).toList();
      expect(names, contains('Fırın Balık Roka Limon (alternatif)'));
      // Alternatif yemeğin kalorisi toplama katılmaz (sitedeki "Normal Toplam").
      expect(menu.lunch!.totalCalories, 1135);
      expect(menu.lunchVegetarian!.items.every((e) => e.isVegetarian), isTrue);
      expect(menu.dinner, isNull);
      expect(menu.breakfast, isNull);
    });

    test('bozuk ya da boş içerik çökertmez', () {
      expect(CampusJsonParser.parse('{}'), isEmpty);
      expect(CampusJsonParser.parse('[]'), isEmpty);
      expect(CampusJsonParser.parse('{"days": [{"date": "x"}]}'), isEmpty);
    });

    test('repodaki tüm üniversite dosyaları okunabilir', () {
      final files = Directory('data')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.json') && !f.path.contains('ytu'));
      expect(files, isNotEmpty);
      for (final file in files) {
        expect(
          CampusJsonParser.parse(file.readAsStringSync()),
          isNotEmpty,
          reason: file.path,
        );
      }
    });
  });

  group('CampusCsvParser (MSGSÜ gibi elle girilen menüler)', () {
    const csv = """tarih,ogun,yemek,kcal
2026-12-01,ogle,Mercimek Çorbası,150
2026-12-01,ogle,Etli Nohut,
2026-12-01,ogle_vej,Nohut Yemeği,
2026-12-01,aksam,Tavuk Döner,
2026-12-02,kahvalti,Beyaz Peynir,
""";

    test('öğünleri ve vejetaryen menüyü ayırır', () {
      final menus = CampusCsvParser.parse(csv);
      final day1 = menus[DateTime(2026, 12, 1)]!;
      expect(day1.lunch!.items, hasLength(2));
      expect(day1.lunch!.totalCalories, 150);
      expect(day1.lunchVegetarian!.items.single.isVegetarian, isTrue);
      expect(day1.dinner!.items.single.name, 'Tavuk Döner');
      expect(menus[DateTime(2026, 12, 2)]!.breakfast, isNotNull);
    });

    test('KYK ayrıştırıcısı öğle satırlarını yok sayar', () {
      final kyk = KykCsvParser.parse(csv);
      expect(kyk[DateTime(2026, 12, 1)]!.breakfast, isNull);
      expect(kyk[DateTime(2026, 12, 1)]!.dinner, isNotNull);
    });
  });
}
