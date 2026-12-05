import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/models/daily_menu_model.dart';
import '../data/repositories/menu_repository.dart';
import 'menu_state.dart';

class MenuCubit extends Cubit<MenuState> {
  final MenuRepository _repository;
  final DateTime Function() _now;

  /// [now] testlerde sabit bir zaman vermek için.
  MenuCubit(this._repository, {DateTime Function()? now})
    : _now = now ?? DateTime.now,
      super(const MenuState()) {
    // 14:30'a kadar öğle servisi sürer; ondan önce gündüz öğünleri açılır.
    final current = _now();
    final isDaytime =
        current.hour < 14 || (current.hour == 14 && current.minute < 30);
    emit(
      state.copyWith(mealSlot: isDaytime ? MealSlot.daytime : MealSlot.evening),
    );
  }

  /// Bu ayın ve gelecek ayın menülerini yükler, bugünden önceki günleri atar.
  Future<void> loadMenus() async {
    emit(state.copyWith(isLoading: true));
    final now = _now();
    final today = DateTime(now.year, now.month, now.day);

    try {
      final thisMonth = await _repository.getMonthMenus(today);
      // Gelecek ayın menüsü genelde ayın başında yayınlanır; yoksa sorun değil.
      var nextMonth = <DailyMenuModel>[];
      try {
        nextMonth = await _repository.getMonthMenus(
          DateTime(today.year, today.month + 1),
        );
      } catch (_) {}

      final menus = [
        ...thisMonth,
        ...nextMonth,
      ].where((m) => !m.date.isBefore(today)).toList();
      emit(state.copyWith(isLoading: false, menus: menus, selectedDayIndex: 0));
    } catch (e) {
      emit(state.copyWith(isLoading: false, errorMessage: e.toString()));
    }
  }

  void selectDay(int index) => emit(state.copyWith(selectedDayIndex: index));

  void selectSource(MenuSourceFilter filter) =>
      emit(state.copyWith(sourceFilter: filter));

  void selectMealSlot(MealSlot slot) => emit(state.copyWith(mealSlot: slot));

  void toggleVegetarianFilter() =>
      emit(state.copyWith(onlyVegetarian: !state.onlyVegetarian));

  void toggleFavorite(String foodName) {
    final updated = Set<String>.from(state.favoriteFoods);
    if (updated.contains(foodName)) {
      updated.remove(foodName);
    } else {
      updated.add(foodName);
    }
    emit(state.copyWith(favoriteFoods: updated));
  }
}
