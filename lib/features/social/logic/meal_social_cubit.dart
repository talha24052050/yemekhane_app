import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/social_models.dart';
import '../data/social_repository.dart';

class MealSocialState extends Equatable {
  final MealSummary summary;
  final bool loaded;

  /// Son işlemin hatası; ekranda bir kez gösterilip temizlenir.
  final String? error;

  const MealSocialState({
    this.summary = const MealSummary(),
    this.loaded = false,
    this.error,
  });

  MealSocialState copyWith({
    MealSummary? summary,
    bool? loaded,
    String? error,
  }) => MealSocialState(
    summary: summary ?? this.summary,
    loaded: loaded ?? this.loaded,
    error: error,
  );

  @override
  List<Object?> get props => [summary, loaded, error];
}

/// Bir öğün kartının beğeni ve yorum sayısı.
class MealSocialCubit extends Cubit<MealSocialState> {
  final SocialRepository _repository;
  final MealKey key;

  MealSocialCubit(this._repository, this.key) : super(const MealSocialState());

  Future<void> load() async {
    try {
      final summary = await _repository.summary(key);
      if (!isClosed) emit(MealSocialState(summary: summary, loaded: true));
    } on SocialException {
      // Sayılar gelmezse kart yine çalışır; sessizce sıfır gösterilir.
      if (!isClosed) emit(state.copyWith(loaded: true));
    }
  }

  /// Hemen ekranda değişir; sunucu reddederse geri alınır.
  Future<void> toggleLike() async {
    final before = state.summary;
    final liked = !before.likedByMe;
    emit(
      state.copyWith(
        summary: before.copyWith(
          likedByMe: liked,
          likeCount: (before.likeCount + (liked ? 1 : -1)).clamp(0, 1 << 30),
        ),
      ),
    );
    try {
      await _repository.setLiked(key, liked);
    } on SocialException catch (e) {
      if (!isClosed) emit(state.copyWith(summary: before, error: e.message));
    }
  }

  /// Yorum sayfası kapanınca sayıları tazele.
  Future<void> refresh() => load();
}
