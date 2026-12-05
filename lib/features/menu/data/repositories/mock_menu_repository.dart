import '../models/daily_menu_model.dart';
import 'menu_repository.dart';

/// İnternetsiz geliştirme ve testler için sahte veri.
/// `flutter run --dart-define=MOCK=true` ile kullanılır.
class MockMenuRepository implements MenuRepository {
  @override
  Future<List<DailyMenuModel>> getMonthMenus(DateTime month) async {
    await Future.delayed(const Duration(milliseconds: 300));
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;

    return List.generate(daysInMonth, (index) {
      final date = DateTime(month.year, month.month, index + 1);
      final isWeekend = date.weekday >= DateTime.saturday;
      final isEven = index.isEven;

      return DailyMenuModel(
        date: date,
        campusMenu: isWeekend
            ? null
            : CampusMenu(
                lunch: MealMenu(isEven ? _ytuA : _ytuB),
                lunchVegetarian: const MealMenu(_ytuVeg),
                dinner: MealMenu(isEven ? _ytuB : _ytuA),
                dinnerVegetarian: const MealMenu(_ytuVeg),
              ),
        kykMenu: KykMenu(
          breakfast: const MealMenu(_kykBreakfast),
          dinner: MealMenu(isEven ? _kykDinnerA : _kykDinnerB),
          isSample: true,
        ),
      );
    });
  }

  static const _ytuA = [
    FoodItem(
      name: 'Mercimek Çorba',
      category: FoodCategory.soup,
      calories: 145,
      isVegetarian: true,
    ),
    FoodItem(
      name: 'Orman Kebabı',
      category: FoodCategory.mainDish,
      calories: 380,
      isHighProtein: true,
    ),
    FoodItem(
      name: 'Pirinç Pilav',
      category: FoodCategory.sideDish,
      calories: 240,
      isVegetarian: true,
    ),
    FoodItem(
      name: 'Ayran / Meyve Suyu',
      category: FoodCategory.dessertOrDrink,
      calories: 100,
      isVegetarian: true,
    ),
  ];

  static const _ytuB = [
    FoodItem(
      name: 'Ezogelin Çorba',
      category: FoodCategory.soup,
      calories: 150,
      isVegetarian: true,
    ),
    FoodItem(
      name: 'Fırın İzmir Köfte',
      category: FoodCategory.mainDish,
      calories: 410,
      isHighProtein: true,
    ),
    FoodItem(
      name: 'Makarna (soslu)',
      category: FoodCategory.sideDish,
      calories: 230,
      isVegetarian: true,
    ),
    FoodItem(
      name: 'Kemalpaşa Tatlısı',
      category: FoodCategory.dessertOrDrink,
      calories: 150,
      isVegetarian: true,
    ),
  ];

  static const _ytuVeg = [
    FoodItem(
      name: 'Mercimek Çorba',
      category: FoodCategory.soup,
      calories: 145,
      isVegetarian: true,
    ),
    FoodItem(
      name: 'Nohut Yemeği',
      category: FoodCategory.mainDish,
      calories: 260,
      isVegetarian: true,
      isHighProtein: true,
    ),
    FoodItem(
      name: 'Pirinç Pilav',
      category: FoodCategory.sideDish,
      calories: 240,
      isVegetarian: true,
    ),
    FoodItem(
      name: 'Meyve',
      category: FoodCategory.dessertOrDrink,
      calories: 80,
      isVegetarian: true,
    ),
  ];

  static const _kykBreakfast = [
    FoodItem(
      name: 'Haşlanmış Yumurta',
      category: FoodCategory.mainDish,
      calories: 80,
      isVegetarian: true,
      isHighProtein: true,
    ),
    FoodItem(
      name: 'Beyaz Peynir',
      category: FoodCategory.sideDish,
      calories: 120,
      isVegetarian: true,
    ),
    FoodItem(
      name: 'Siyah / Yeşil Zeytin',
      category: FoodCategory.sideDish,
      calories: 65,
      isVegetarian: true,
    ),
    FoodItem(
      name: 'Çeyrek Ekmek',
      category: FoodCategory.sideDish,
      calories: 150,
      isVegetarian: true,
    ),
  ];

  static const _kykDinnerA = [
    FoodItem(
      name: 'Yayla Çorbası',
      category: FoodCategory.soup,
      calories: 140,
      isVegetarian: true,
    ),
    FoodItem(
      name: 'Sebzeli Tavuk Sote',
      category: FoodCategory.mainDish,
      calories: 360,
      isHighProtein: true,
    ),
    FoodItem(
      name: 'Bulgur Pilavı',
      category: FoodCategory.sideDish,
      calories: 220,
      isVegetarian: true,
    ),
    FoodItem(
      name: 'Ayran',
      category: FoodCategory.dessertOrDrink,
      calories: 70,
      isVegetarian: true,
    ),
  ];

  static const _kykDinnerB = [
    FoodItem(
      name: 'Domates Çorbası',
      category: FoodCategory.soup,
      calories: 130,
      isVegetarian: true,
    ),
    FoodItem(
      name: 'Etli Kuru Fasulye',
      category: FoodCategory.mainDish,
      calories: 390,
      isHighProtein: true,
    ),
    FoodItem(
      name: 'Pirinç Pilavı',
      category: FoodCategory.sideDish,
      calories: 240,
      isVegetarian: true,
    ),
    FoodItem(
      name: 'Cacık',
      category: FoodCategory.sideDish,
      calories: 90,
      isVegetarian: true,
    ),
  ];
}
