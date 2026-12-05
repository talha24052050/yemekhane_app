import 'package:equatable/equatable.dart';

/// Yorum ve beğeninin bağlı olduğu öğün: "YTÜ, 5 Aralık, öğle".
/// [source] üniversite id'si ya da `kyk`; [meal] breakfast / lunch / dinner.
class MealKey extends Equatable {
  final String source;
  final DateTime date;
  final String meal;

  MealKey(this.source, DateTime date, this.meal)
    : date = DateTime(date.year, date.month, date.day);

  String get isoDate =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  @override
  List<Object?> get props => [source, date, meal];
}

class MealSummary extends Equatable {
  final int likeCount;
  final bool likedByMe;
  final int commentCount;

  const MealSummary({
    this.likeCount = 0,
    this.likedByMe = false,
    this.commentCount = 0,
  });

  MealSummary copyWith({int? likeCount, bool? likedByMe, int? commentCount}) =>
      MealSummary(
        likeCount: likeCount ?? this.likeCount,
        likedByMe: likedByMe ?? this.likedByMe,
        commentCount: commentCount ?? this.commentCount,
      );

  @override
  List<Object?> get props => [likeCount, likedByMe, commentCount];
}

class MealComment extends Equatable {
  final int id;
  final String nickname;
  final String? body;
  final String? photoUrl;
  final String? photoPath;
  final DateTime createdAt;
  final bool isMine;

  const MealComment({
    required this.id,
    required this.nickname,
    required this.createdAt,
    this.body,
    this.photoUrl,
    this.photoPath,
    this.isMine = false,
  });

  @override
  List<Object?> get props => [id, nickname, body, photoUrl, createdAt, isMine];
}

/// Seçilen fotoğraf (sıkıştırılmış).
class PickedPhoto {
  final List<int> bytes;
  final String mimeType;

  const PickedPhoto(this.bytes, this.mimeType);

  String get extension => switch (mimeType) {
    'image/png' => 'png',
    'image/webp' => 'webp',
    _ => 'jpg',
  };
}

/// Kullanıcıya gösterilecek mesajla fırlatılır.
class SocialException implements Exception {
  final String message;
  const SocialException(this.message);

  @override
  String toString() => message;
}
