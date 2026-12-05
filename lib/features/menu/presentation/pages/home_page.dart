import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/theme_cubit.dart';
import '../../data/food_normalizer.dart';
import '../../data/kyk_al_gotur.dart';
import '../../data/models/daily_menu_model.dart';
import '../../logic/menu_cubit.dart';
import '../../logic/menu_state.dart';
import '../../../university/presentation/university_picker_page.dart';
import '../../../university/university.dart';
import '../../../university/university_cubit.dart';
import '../../../social/data/social_models.dart';
import '../../../social/presentation/meal_social_bar.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _currentTab = 0;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = Theme.of(context).extension<InstitutionColors>()!;
    final university = context.watch<UniversityCubit>().state.university!;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: BlocBuilder<MenuCubit, MenuState>(
              builder: (context, state) {
                if (state.isLoading) {
                  return Center(
                    child: CircularProgressIndicator(
                      color: colors.campusPrimary,
                    ),
                  );
                }

                if (state.errorMessage != null) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.wifi_off_rounded,
                            size: 40,
                            color: Colors.grey,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            state.errorMessage!,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: () =>
                                context.read<MenuCubit>().loadMenus(),
                            child: const Text('Tekrar dene'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      colors.accentGradientStart,
                                      colors.accentGradientEnd,
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: const Icon(
                                  Icons.spa_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Kampüs Sofra',
                                    style: TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.6,
                                    ),
                                  ),
                                  Text(
                                    '${university.shortName.toUpperCase()}  •  KYK',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.4,
                                      color: colors.campusPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              Tooltip(
                                message: 'Üniversiteyi değiştir',
                                child: _GlassIconButton(
                                  icon: Icons.school_rounded,
                                  color: colors.campusPrimary,
                                  onTap: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          const UniversityPickerPage(
                                            isChange: true,
                                          ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              _GlassIconButton(
                                icon: isDark
                                    ? Icons.light_mode_rounded
                                    : Icons.dark_mode_rounded,
                                color: colors.campusPrimary,
                                onTap: () => context
                                    .read<ThemeCubit>()
                                    .toggleTheme(Theme.of(context).brightness),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: _currentTab == 0
                          ? _MenuFeedView(
                              state: state,
                              colors: colors,
                              university: university,
                            )
                          : _InfoTab(colors: colors, university: university),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: isDark ? const Color(0xFF232825) : const Color(0xFFE7E5E4),
              width: 0.8,
            ),
          ),
        ),
        child: NavigationBar(
          height: 66,
          elevation: 0,
          backgroundColor: Theme.of(context).scaffoldBackgroundColor,
          indicatorColor: colors.campusContainer,
          selectedIndex: _currentTab,
          onDestinationSelected: (index) => setState(() => _currentTab = index),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.restaurant_menu_outlined, size: 22),
              selectedIcon: Icon(Icons.restaurant_menu_rounded, size: 22),
              label: 'Menüler',
            ),
            NavigationDestination(
              icon: Icon(Icons.access_time_rounded, size: 22),
              selectedIcon: Icon(Icons.access_time_filled_rounded, size: 22),
              label: 'Saatler',
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuFeedView extends StatelessWidget {
  final MenuState state;
  final InstitutionColors colors;
  final University university;

  const _MenuFeedView({
    required this.state,
    required this.colors,
    required this.university,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentMenu = state.selectedMenu;

    if (currentMenu == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text(
            'Bugün ve sonrası için henüz yayınlanmış menü yok.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final fullDateText = DateFormat(
      'd MMMM, EEEE',
      'tr_TR',
    ).format(currentMenu.date);

    final campusMeal = state.campusMeal;
    final campusBreakfast = state.campusBreakfast;
    final kykMeal = state.kykMeal;
    final isDaytime = state.mealSlot == MealSlot.daytime;
    final short = university.shortName;
    final campusTitle = isDaytime
        ? '$short Öğle Yemeği'
        : '$short Akşam Yemeği';
    final kykCity = university.city;
    final kykHours = Kyk.hasKnownHours(kykCity);
    final kykTitle = isDaytime ? 'KYK Kahvaltı' : 'KYK Akşam Yemeği';

    return RefreshIndicator(
      onRefresh: () => context.read<MenuCubit>().loadMenus(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [colors.accentGradientStart, colors.accentGradientEnd],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF163020).withValues(alpha: 0.22),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        fullDateText,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (campusMeal != null && campusMeal.totalCalories > 0)
                      Text(
                        '$short ${campusMeal.totalCalories} kcal',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'Bugün Menüde Ne Var?',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${university.name} ve KYK öğünleri tek ekranda.',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  height: 62,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: state.menus.length,
                    itemBuilder: (context, index) {
                      final date = state.menus[index].date;
                      final isSelected = index == state.selectedDayIndex;
                      final dayName = DateFormat('E', 'tr_TR').format(date);

                      return GestureDetector(
                        onTap: () => context.read<MenuCubit>().selectDay(index),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: 52,
                          margin: const EdgeInsets.only(right: 8),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? Colors.white
                                : Colors.white.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                dayName,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: isSelected
                                      ? const Color(0xFF163020)
                                      : Colors.white.withValues(alpha: 0.7),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${date.day}',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: isSelected
                                      ? const Color(0xFF163020)
                                      : Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF171B19)
                        : const Color(0xFFE7E5E4).withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      _PillTab(
                        label: 'Tümü',
                        isSelected: state.sourceFilter == MenuSourceFilter.all,
                        activeColor: colors.campusPrimary,
                        onTap: () => context.read<MenuCubit>().selectSource(
                          MenuSourceFilter.all,
                        ),
                      ),
                      _PillTab(
                        label: short,
                        isSelected:
                            state.sourceFilter == MenuSourceFilter.campus,
                        activeColor: colors.campusPrimary,
                        onTap: () => context.read<MenuCubit>().selectSource(
                          MenuSourceFilter.campus,
                        ),
                      ),
                      _PillTab(
                        label: 'KYK',
                        isSelected: state.sourceFilter == MenuSourceFilter.kyk,
                        activeColor: colors.campusPrimary,
                        onTap: () => context.read<MenuCubit>().selectSource(
                          MenuSourceFilter.kyk,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              GestureDetector(
                onTap: () => context.read<MenuCubit>().toggleVegetarianFilter(),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: state.onlyVegetarian
                        ? colors.campusContainer
                        : (isDark ? const Color(0xFF171B19) : Colors.white),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: state.onlyVegetarian
                          ? colors.campusPrimary
                          : (isDark
                                ? const Color(0xFF262B28)
                                : const Color(0xFFE7E5E4)),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.eco_outlined,
                        size: 16,
                        color: state.onlyVegetarian
                            ? colors.campusPrimary
                            : Colors.grey,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Veg',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: state.onlyVegetarian
                              ? colors.campusPrimary
                              : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF171B19)
                  : const Color(0xFFE7E5E4).withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                _PillTab(
                  label: 'Kahvaltı & Öğle',
                  isSelected: isDaytime,
                  activeColor: colors.campusPrimary,
                  onTap: () => context.read<MenuCubit>().selectMealSlot(
                    MealSlot.daytime,
                  ),
                ),
                _PillTab(
                  label: 'Akşam',
                  isSelected: !isDaytime,
                  activeColor: colors.campusPrimary,
                  onTap: () => context.read<MenuCubit>().selectMealSlot(
                    MealSlot.evening,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (state.sourceFilter != MenuSourceFilter.kyk &&
              campusBreakfast != null) ...[
            _EditorialMenuCard(
              eyebrow: 'ÜNİVERSİTE YEMEKHANESİ',
              title: '$short Kahvaltı',
              subtitle: university.breakfastHours,
              accentColor: colors.campusPrimary,
              badgeBgColor: colors.campusContainer,
              items: _filterItems(campusBreakfast.items, state.onlyVegetarian),
              onCopy: () => _copyMenu(
                context,
                '$short Kahvaltı',
                currentMenu.date,
                campusBreakfast.items,
              ),
              footer: MealSocialBar(
                mealKey: MealKey(university.id, currentMenu.date, 'breakfast'),
                title: '$short Kahvaltı',
                accentColor: colors.campusPrimary,
              ),
            ),
            const SizedBox(height: 18),
          ],
          if (state.sourceFilter != MenuSourceFilter.kyk)
            _EditorialMenuCard(
              eyebrow: state.onlyVegetarian
                  ? 'ÜNİVERSİTE YEMEKHANESİ  •  VEJETARYEN'
                  : 'ÜNİVERSİTE YEMEKHANESİ',
              title: campusTitle,
              subtitle: isDaytime
                  ? university.lunchHours
                  : university.dinnerHours,
              accentColor: colors.campusPrimary,
              badgeBgColor: colors.campusContainer,
              items: campusMeal?.items ?? const [],
              emptyText: currentMenu.campusMenu != null
                  ? 'Bu öğün için menü yayınlanmamış.'
                  : university.isManual
                  ? '$short menüsü bu gün için henüz girilmedi.'
                  : currentMenu.date.weekday >= DateTime.saturday
                  ? '$short bu hafta sonu için menü yayınlamadı.'
                  : '$short bu günün menüsünü henüz yayınlamadı.',
              onCopy: () => _copyMenu(
                context,
                campusTitle,
                currentMenu.date,
                campusMeal?.items ?? const [],
              ),
              footer: campusMeal == null || campusMeal.items.isEmpty
                  ? null
                  : MealSocialBar(
                      mealKey: MealKey(
                        university.id,
                        currentMenu.date,
                        isDaytime ? 'lunch' : 'dinner',
                      ),
                      title: campusTitle,
                      accentColor: colors.campusPrimary,
                    ),
            ),
          if (state.sourceFilter == MenuSourceFilter.all)
            const SizedBox(height: 18),
          if (state.sourceFilter != MenuSourceFilter.campus)
            _EditorialMenuCard(
              eyebrow: currentMenu.kykMenu?.isSample == true
                  ? 'KYK ${FoodNormalizer.turkishUpper(kykCity)}  •  ÖRNEK VERİ'
                  : 'KYK ${FoodNormalizer.turkishUpper(kykCity)}',
              title: kykTitle,
              subtitle: !kykHours
                  ? null
                  : isDaytime
                  ? ServiceHours.kykBreakfast
                  : ServiceHours.kykDinner,
              accentColor: colors.kykPrimary,
              badgeBgColor: colors.kykContainer,
              items: _filterItems(
                kykMeal?.items ?? const [],
                state.onlyVegetarian,
              ),
              emptyText: currentMenu.kykMenu == null
                  ? 'KYK $kykCity listesi bu gün için henüz girilmedi.'
                  : 'Bu filtreye uygun yemek bulunmuyor.',
              onCopy: () => _copyMenu(
                context,
                kykTitle,
                currentMenu.date,
                kykMeal?.items ?? const [],
              ),
              footer: !isDaytime && (kykMeal == null || kykMeal.items.isEmpty)
                  ? null
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (isDaytime)
                          OutlinedButton.icon(
                            onPressed: () => _showAlGotur(context, colors),
                            icon: const Icon(
                              Icons.takeout_dining_outlined,
                              size: 18,
                            ),
                            label: const Text('Al Götür Menü'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: colors.kykPrimary,
                              side: BorderSide(
                                color: colors.kykPrimary.withValues(alpha: 0.4),
                              ),
                            ),
                          ),
                        if (kykMeal != null && kykMeal.items.isNotEmpty) ...[
                          if (isDaytime) const SizedBox(height: 12),
                          MealSocialBar(
                            mealKey: MealKey(
                              Kyk.sourceId(kykCity),
                              currentMenu.date,
                              isDaytime ? 'breakfast' : 'dinner',
                            ),
                            title: kykTitle,
                            accentColor: colors.kykPrimary,
                          ),
                        ],
                      ],
                    ),
            ),
          const SizedBox(height: 18),
          Text(
            'Resmi bir uygulama değildir. $short menüsünün kaynağı: '
            '${university.sourceLabel}',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
          ),
        ],
      ),
    );
  }

  List<FoodItem> _filterItems(List<FoodItem> items, bool onlyVeg) {
    if (!onlyVeg) return items;
    return items.where((item) => item.isVegetarian).toList();
  }

  void _copyMenu(
    BuildContext context,
    String title,
    DateTime date,
    List<FoodItem> items,
  ) {
    final formattedDate = DateFormat('d MMMM EEEE', 'tr_TR').format(date);
    final foodList = items.map((e) => '• ${e.name}').join('\n');
    Clipboard.setData(
      ClipboardData(text: '$title ($formattedDate)\n$foodList'),
    );

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$title menüsü kopyalandı'),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        duration: const Duration(seconds: 2),
      ),
    );
  }
}

class _EditorialMenuCard extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String? subtitle;
  final Color accentColor;
  final Color badgeBgColor;
  final List<FoodItem> items;
  final VoidCallback onCopy;
  final String emptyText;

  /// Kartın altı: beğeni ve yorumlar (menü varsa).
  final Widget? footer;

  const _EditorialMenuCard({
    required this.eyebrow,
    required this.title,
    this.subtitle,
    required this.accentColor,
    required this.badgeBgColor,
    required this.items,
    required this.onCopy,
    this.emptyText = 'Bu filtreye uygun yemek bulunmuyor.',
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        eyebrow,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.3,
                          color: accentColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Menüyü Kopyala',
                  icon: const Icon(Icons.ios_share_rounded, size: 18),
                  color: Colors.grey,
                  onPressed: onCopy,
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  emptyText,
                  style: const TextStyle(color: Colors.grey),
                ),
              ),
            ...items.asMap().entries.map((entry) {
              final index = entry.key;
              final food = entry.value;
              final isLast = index == items.length - 1;

              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: badgeBgColor.withValues(alpha: 0.7),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            _categoryIcon(food.category),
                            size: 17,
                            color: accentColor,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                food.name,
                                style: const TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  if (food.calories > 0)
                                    Text(
                                      '${food.calories} kcal',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey,
                                      ),
                                    ),
                                  if (food.isVegetarian) ...[
                                    const SizedBox(width: 8),
                                    Text(
                                      '•  Vejetaryen',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: accentColor,
                                      ),
                                    ),
                                  ],
                                  if (food.isHighProtein) ...[
                                    const SizedBox(width: 8),
                                    const Text(
                                      '•  Protein',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.grey,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!isLast)
                    Divider(
                      height: 1,
                      color: isDark
                          ? const Color(0xFF232825)
                          : const Color(0xFFF1F1EF),
                    ),
                ],
              );
            }),
            if (footer != null) ...[
              const SizedBox(height: 8),
              Divider(
                height: 1,
                color: isDark
                    ? const Color(0xFF232825)
                    : const Color(0xFFF1F1EF),
              ),
              const SizedBox(height: 6),
              footer!,
            ],
          ],
        ),
      ),
    );
  }

  IconData _categoryIcon(FoodCategory category) {
    switch (category) {
      case FoodCategory.soup:
        return Icons.soup_kitchen_rounded;
      case FoodCategory.mainDish:
        return Icons.dinner_dining_rounded;
      case FoodCategory.sideDish:
        return Icons.rice_bowl_rounded;
      case FoodCategory.dessertOrDrink:
        return Icons.local_cafe_rounded;
    }
  }
}

class _PillTab extends StatelessWidget {
  final String label;
  final bool isSelected;
  final Color activeColor;
  final VoidCallback onTap;

  const _PillTab({
    required this.label,
    required this.isSelected,
    required this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: isSelected
                ? (isDark ? const Color(0xFF232B27) : Colors.white)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            boxShadow: isSelected && !isDark
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? activeColor : Colors.grey,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassIconButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _GlassIconButton({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF171B19) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isDark ? const Color(0xFF262B28) : const Color(0xFFE7E5E4),
          ),
        ),
        child: Icon(icon, size: 19, color: color),
      ),
    );
  }
}

class _InfoTab extends StatelessWidget {
  final InstitutionColors colors;
  final University university;

  const _InfoTab({required this.colors, required this.university});

  @override
  Widget build(BuildContext context) {
    final hours = [
      if (university.breakfastHours != null)
        _TimeRow(label: 'Kahvaltı', time: university.breakfastHours!),
      if (university.lunchHours != null)
        _TimeRow(label: 'Öğle Yemeği', time: university.lunchHours!),
      if (university.dinnerHours != null)
        _TimeRow(label: 'Akşam Yemeği', time: university.dinnerHours!),
    ];

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${university.shortName} Yemekhanesi',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: colors.campusPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                if (hours.isEmpty)
                  const Text(
                    'Bu okulun servis saatleri henüz eklenmedi.',
                    style: TextStyle(fontSize: 14, color: Colors.grey),
                  )
                else
                  for (final (i, row) in hours.indexed) ...[
                    if (i > 0) const SizedBox(height: 10),
                    row,
                  ],
              ],
            ),
          ),
        ),
        if (Kyk.hasKnownHours(university.city)) ...[
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'KYK Yurt Yemek Saatleri',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: colors.kykPrimary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const _TimeRow(
                    label: 'Hafta İçi Sabah',
                    time: '06:00 - 12:00',
                  ),
                  const SizedBox(height: 10),
                  const _TimeRow(
                    label: 'Hafta Sonu Sabah',
                    time: '06:00 - 12:30',
                  ),
                  const SizedBox(height: 10),
                  const _TimeRow(label: 'Akşam Yemeği', time: '16:00 - 23:00'),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        _AlGoturCard(colors: colors),
      ],
    );
  }
}

void _showAlGotur(BuildContext context, InstitutionColors colors) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      builder: (_, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.only(bottom: 24),
        children: [_AlGoturContent(colors: colors)],
      ),
    ),
  );
}

class _AlGoturCard extends StatelessWidget {
  final InstitutionColors colors;

  const _AlGoturCard({required this.colors});

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: _AlGoturContent(colors: colors),
      ),
    );
  }
}

class _AlGoturContent extends StatelessWidget {
  final InstitutionColors colors;

  const _AlGoturContent({required this.colors});

  @override
  Widget build(BuildContext context) {
    const itemStyle = TextStyle(fontSize: 14, height: 1.35);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 8, 22, 4),
          child: Text(
            'KYK Al Götür Kahvaltı',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: colors.kykPrimary,
            ),
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(22, 0, 22, 4),
          child: Text(
            'Kahvaltı yerine paket alabilirsin. Tüm yurtlarda aynı.',
            style: TextStyle(fontSize: 13, color: Colors.grey),
          ),
        ),
        for (final menu in KykAlGotur.menus)
          ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 22),
            childrenPadding: const EdgeInsets.fromLTRB(22, 0, 22, 12),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            shape: const Border(),
            collapsedShape: const Border(),
            title: Text(
              menu.title,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            children: [
              for (final item in [...menu.items, ...KykAlGotur.common])
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('• $item', style: itemStyle),
                ),
            ],
          ),
      ],
    );
  }
}

class _TimeRow extends StatelessWidget {
  final String label;
  final String time;

  const _TimeRow({required this.label, required this.time});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 14, color: Colors.grey)),
        Text(
          time,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}
