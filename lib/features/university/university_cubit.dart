import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'university.dart';

class UniversityState extends Equatable {
  /// Kayıtlı seçim telefondan okundu mu? Okunana kadar boş ekran gösterilir.
  final bool loaded;
  final University? university;

  const UniversityState({this.loaded = false, this.university});

  @override
  List<Object?> get props => [loaded, university];
}

/// Kullanıcının seçtiği üniversiteyi tutar ve telefonda / tarayıcıda saklar.
class UniversityCubit extends Cubit<UniversityState> {
  static const _key = 'selected_university';

  UniversityCubit() : super(const UniversityState());

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    emit(
      UniversityState(
        loaded: true,
        university: Universities.byId(prefs.getString(_key)),
      ),
    );
  }

  Future<void> select(University university) async {
    emit(UniversityState(loaded: true, university: university));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, university.id);
  }
}
