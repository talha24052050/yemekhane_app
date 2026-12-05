import 'package:equatable/equatable.dart';

enum FoodCategory { soup, mainDish, sideDish, dessertOrDrink }

/// Tek bir yemek satırı. [calories] 0 ise kalori bilinmiyor demektir.
class FoodItem extends Equatable {
  final String name;
  final FoodCategory category;
  final int calories;
  final bool isVegetarian;
  final bool isHighProtein;

  const FoodItem({
    required this.name,
    required this.category,
    this.calories = 0,
    this.isVegetarian = false,
    this.isHighProtein = false,
  });

  @override
  List<Object?> get props => [
    name,
    category,
    calories,
    isVegetarian,
    isHighProtein,
  ];
}

/// Bir öğün: yemeklerin listesi.
class MealMenu extends Equatable {
  final List<FoodItem> items;

  const MealMenu(this.items);

  /// Toplam kalori. YTÜ'deki "Salata Sandviç Büfesi" alternatif olduğu için
  /// toplama katılmaz.
  int get totalCalories => items
      .where((item) => !item.name.contains('Büfe'))
      .fold(0, (sum, item) => sum + item.calories);

  bool get isEmpty => items.isEmpty;

  @override
  List<Object?> get props => [items];
}

/// Üniversite yemekhanesi: öğle ve akşam, her biri için normal ve vejetaryen
/// menü; bazı okullarda (İÜ, Boğaziçi) kahvaltı da var. Okulun servis
/// vermediği günlerde bu nesne hiç oluşmaz.
class CampusMenu extends Equatable {
  final MealMenu? breakfast;
  final MealMenu? lunch;
  final MealMenu? lunchVegetarian;
  final MealMenu? dinner;
  final MealMenu? dinnerVegetarian;

  const CampusMenu({
    this.breakfast,
    this.lunch,
    this.lunchVegetarian,
    this.dinner,
    this.dinnerVegetarian,
  });

  bool get isEmpty => breakfast == null && lunch == null && dinner == null;

  @override
  List<Object?> get props => [
    breakfast,
    lunch,
    lunchVegetarian,
    dinner,
    dinnerVegetarian,
  ];
}

/// KYK yurdu (seçili üniversitenin ili): kahvaltı ve akşam yemeği (öğle yok).
class KykMenu extends Equatable {
  final MealMenu? breakfast;
  final MealMenu? dinner;

  /// Gerçek liste gelmeden konan örnek veri mi? Uygulamada belirtilir.
  final bool isSample;

  const KykMenu({this.breakfast, this.dinner, this.isSample = false});

  @override
  List<Object?> get props => [breakfast, dinner, isSample];
}

/// Bir günün iki kurumdaki menüleri. O gün verisi olmayan kurum null'dır.
class DailyMenuModel extends Equatable {
  final DateTime date;
  final CampusMenu? campusMenu;
  final KykMenu? kykMenu;

  const DailyMenuModel({required this.date, this.campusMenu, this.kykMenu});

  @override
  List<Object?> get props => [date, campusMenu, kykMenu];
}

/// KYK İstanbul yurt servis saatleri (üniversitelerinki [University] içinde).
class ServiceHours {
  static const kykBreakfast =
      'Hafta içi 06:00 - 12:00  •  Hafta sonu 06:00 - 12:30';
  static const kykDinner = '16:00 - 23:00';
}
