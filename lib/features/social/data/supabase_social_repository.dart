import 'dart:math';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'social_models.dart';
import 'social_repository.dart';

/// Supabase (`kampus-sofra` projesi) üzerinden yorum, beğeni ve fotoğraf.
///
/// Kullanıcılar hesapsızdır: ilk beğeni ya da yorumda arka planda anonim
/// hesap açılır (Supabase "anonymous sign-in"), takma ad `profiles`
/// tablosunda tutulur. Sadece okuyan kullanıcı için hesap açılmaz.
/// Güvenlik kuralları veritabanındadır (RLS): herkes sadece kendi adına
/// yazar ve sadece kendi kaydını siler; 3 şikayet alan yorum gizlenir.
class SupabaseSocialRepository implements SocialRepository {
  static const _bucket = 'meal-photos';

  final SupabaseClient _client;

  SupabaseSocialRepository(this._client);

  String? get _userId => _client.auth.currentUser?.id;

  Future<String> _ensureSignedIn() async {
    final id = _userId;
    if (id != null) return id;
    try {
      final response = await _client.auth.signInAnonymously();
      return response.user!.id;
    } on AuthException {
      throw const SocialException(
        'Yorum ve beğeni şu an kullanılamıyor. Biraz sonra tekrar dene.',
      );
    }
  }

  Map<String, Object> _match(MealKey key) => {
    'source': key.source,
    'meal_date': key.isoDate,
    'meal': key.meal,
  };

  @override
  Future<MealSummary> summary(MealKey key) => _guard(() async {
    final rows = await _client.rpc(
      'meal_summary',
      params: {
        'p_source': key.source,
        'p_meal_date': key.isoDate,
        'p_meal': key.meal,
      },
    );
    final row = (rows as List).isEmpty ? const {} : rows.first as Map;
    return MealSummary(
      likeCount: (row['like_count'] as num?)?.toInt() ?? 0,
      likedByMe: row['liked_by_me'] as bool? ?? false,
      commentCount: (row['comment_count'] as num?)?.toInt() ?? 0,
    );
  });

  @override
  Future<void> setLiked(MealKey key, bool liked) => _guard(() async {
    await _ensureSignedIn();
    final likes = _client.from('meal_likes');
    if (liked) {
      try {
        await likes.insert(_match(key));
      } on PostgrestException catch (e) {
        // Zaten beğenilmişse (ör. iki cihazdan) hata sayılmaz.
        if (e.code != '23505') rethrow;
      }
    } else {
      await likes.delete().match({..._match(key), 'user_id': _userId!});
    }
  });

  @override
  Future<List<MealComment>> comments(MealKey key) => _guard(() async {
    final rows = await _client
        .from('comments')
        .select('id, user_id, body, photo_path, created_at, profiles(nickname)')
        .match(_match(key))
        .order('created_at', ascending: false)
        .limit(100);
    final me = _userId;
    return [
      for (final row in rows)
        MealComment(
          id: (row['id'] as num).toInt(),
          nickname:
              (row['profiles'] as Map?)?['nickname'] as String? ?? 'Anonim',
          body: row['body'] as String?,
          photoPath: row['photo_path'] as String?,
          photoUrl: row['photo_path'] == null
              ? null
              : _client.storage
                    .from(_bucket)
                    .getPublicUrl(row['photo_path'] as String),
          createdAt: DateTime.parse(row['created_at'] as String).toLocal(),
          isMine: me != null && row['user_id'] == me,
        ),
    ];
  });

  @override
  Future<String?> myNickname() => _guard(() async {
    final id = _userId;
    if (id == null) return null;
    final row = await _client
        .from('profiles')
        .select('nickname')
        .eq('id', id)
        .maybeSingle();
    return row?['nickname'] as String?;
  });

  @override
  Future<void> setNickname(String nickname) => _guard(() async {
    final id = await _ensureSignedIn();
    final name = nickname.trim();
    final existing = await _client
        .from('profiles')
        .select('id')
        .eq('id', id)
        .maybeSingle();
    if (existing == null) {
      await _client.from('profiles').insert({'id': id, 'nickname': name});
    } else {
      await _client.from('profiles').update({'nickname': name}).eq('id', id);
    }
  });

  @override
  Future<void> addComment(
    MealKey key, {
    String? body,
    PickedPhoto? photo,
  }) => _guard(() async {
    final id = await _ensureSignedIn();
    final text = body?.trim();
    String? path;
    if (photo != null) {
      path =
          '$id/${DateTime.now().millisecondsSinceEpoch}_'
          '${Random().nextInt(1 << 32).toRadixString(16)}.${photo.extension}';
      await _client.storage
          .from(_bucket)
          .uploadBinary(
            path,
            Uint8List.fromList(photo.bytes),
            fileOptions: FileOptions(contentType: photo.mimeType),
          );
    }
    try {
      await _client.from('comments').insert({
        ..._match(key),
        'body': (text == null || text.isEmpty) ? null : text,
        'photo_path': path,
      });
    } catch (_) {
      // Yorum yazılamadıysa yüklenen fotoğraf boşta kalmasın.
      if (path != null) {
        await _client.storage
            .from(_bucket)
            .remove([path])
            .catchError((_) => <FileObject>[]);
      }
      rethrow;
    }
  });

  @override
  Future<void> deleteComment(MealComment comment) => _guard(() async {
    await _client.from('comments').delete().eq('id', comment.id);
    final path = comment.photoPath;
    if (path != null) {
      await _client.storage.from(_bucket).remove([path]);
    }
  });

  @override
  Future<void> report(MealComment comment) => _guard(() async {
    await _ensureSignedIn();
    try {
      await _client.from('comment_reports').insert({'comment_id': comment.id});
    } on PostgrestException catch (e) {
      // Aynı yorumu ikinci kez şikayet etmek hata sayılmaz.
      if (e.code == '23505') return;
      rethrow;
    }
  });

  /// Supabase hatalarını kullanıcıya gösterilecek mesaja çevirir.
  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on SocialException {
      rethrow;
    } on PostgrestException catch (e) {
      // Veritabanı tetikleyicilerinin kendi Türkçe mesajları (P0001).
      if (e.code == 'P0001') throw SocialException(e.message);
      throw const SocialException('İşlem yapılamadı. Tekrar dene.');
    } on StorageException {
      throw const SocialException(
        'Fotoğraf yüklenemedi. JPEG, PNG ya da WebP ve en fazla 5 MB olmalı.',
      );
    } catch (_) {
      throw const SocialException('Bağlantı kurulamadı. Tekrar dene.');
    }
  }
}
