import 'social_models.dart';

/// Yorum, beğeni ve fotoğraflar. Ekranlar sadece bunu bilir.
abstract class SocialRepository {
  /// Beğeni sayısı, benim beğenip beğenmediğim, yorum sayısı.
  /// Giriş gerektirmez.
  Future<MealSummary> summary(MealKey key);

  Future<void> setLiked(MealKey key, bool liked);

  /// En yeni önce, en fazla 100 yorum.
  Future<List<MealComment>> comments(MealKey key);

  /// Takma ad; henüz seçilmediyse null.
  Future<String?> myNickname();

  Future<void> setNickname(String nickname);

  Future<void> addComment(MealKey key, {String? body, PickedPhoto? photo});

  Future<void> deleteComment(MealComment comment);

  Future<void> report(MealComment comment);
}
