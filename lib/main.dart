import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/app_config.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_cubit.dart';
import 'features/menu/data/repositories/mock_menu_repository.dart';
import 'features/menu/data/repositories/remote_menu_repository.dart';
import 'features/menu/logic/menu_cubit.dart';
import 'features/menu/presentation/pages/home_page.dart';
import 'features/social/data/social_repository.dart';
import 'features/social/data/supabase_social_repository.dart';
import 'features/university/presentation/university_picker_page.dart';
import 'features/university/university_cubit.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('tr_TR');
  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    publishableKey: AppConfig.supabaseKey,
  );
  runApp(const KampusSofraApp());
}

class KampusSofraApp extends StatelessWidget {
  const KampusSofraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return RepositoryProvider<SocialRepository>(
      create: (_) => SupabaseSocialRepository(Supabase.instance.client),
      child: MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => ThemeCubit()),
          BlocProvider(create: (_) => UniversityCubit()..load()),
        ],
        child: BlocBuilder<ThemeCubit, ThemeMode>(
          builder: (context, themeMode) {
            return MaterialApp(
              debugShowCheckedModeBanner: false,
              title: 'Kampüs Sofra',
              themeMode: themeMode,
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              home: const _Root(),
            );
          },
        ),
      ),
    );
  }
}

/// Üniversite seçilmediyse seçim ekranı, seçildiyse o okulun menüleri.
class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<UniversityCubit, UniversityState>(
      builder: (context, state) {
        if (!state.loaded) return const Scaffold();
        final university = state.university;
        if (university == null) return const UniversityPickerPage();

        // Üniversite değişince key değişir; MenuCubit baştan kurulup
        // yeni okulun menüsünü yükler.
        return BlocProvider(
          key: ValueKey(university.id),
          create: (_) => MenuCubit(
            AppConfig.useMockData
                ? MockMenuRepository()
                : RemoteMenuRepository(university),
          )..loadMenus(),
          child: const HomePage(),
        );
      },
    );
  }
}
