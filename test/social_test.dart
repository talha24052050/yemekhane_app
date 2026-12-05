import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yemekhane_app/features/social/data/social_models.dart';
import 'package:yemekhane_app/features/social/data/social_repository.dart';
import 'package:yemekhane_app/features/social/logic/meal_social_cubit.dart';
import 'package:yemekhane_app/features/social/presentation/comments_sheet.dart';
import 'package:yemekhane_app/features/social/presentation/meal_social_bar.dart';

/// Bellekte çalışan sahte sunucu.
class FakeSocialRepository implements SocialRepository {
  final likes = <MealKey, int>{};
  final myLikes = <MealKey>{};
  final stored = <MealComment>[];
  final reported = <int>[];
  String? nickname;
  String? failWith;
  PickedPhoto? lastPhoto;
  int _nextId = 1;

  void _maybeFail() {
    if (failWith != null) throw SocialException(failWith!);
  }

  @override
  Future<MealSummary> summary(MealKey key) async => MealSummary(
    likeCount: likes[key] ?? 0,
    likedByMe: myLikes.contains(key),
    commentCount: stored.length,
  );

  @override
  Future<void> setLiked(MealKey key, bool liked) async {
    _maybeFail();
    liked ? myLikes.add(key) : myLikes.remove(key);
    likes[key] = (likes[key] ?? 0) + (liked ? 1 : -1);
  }

  @override
  Future<List<MealComment>> comments(MealKey key) async =>
      stored.reversed.where((c) => !reported.contains(c.id)).toList();

  @override
  Future<String?> myNickname() async => nickname;

  @override
  Future<void> setNickname(String value) async => nickname = value;

  @override
  Future<void> addComment(
    MealKey key, {
    String? body,
    PickedPhoto? photo,
  }) async {
    _maybeFail();
    lastPhoto = photo;
    stored.add(
      MealComment(
        id: _nextId++,
        nickname: nickname!,
        body: (body == null || body.isEmpty) ? null : body,
        createdAt: DateTime.now(),
        isMine: true,
      ),
    );
  }

  @override
  Future<void> deleteComment(MealComment comment) async =>
      stored.removeWhere((c) => c.id == comment.id);

  @override
  Future<void> report(MealComment comment) async => reported.add(comment.id);

  void addOthers(String text) => stored.add(
    MealComment(
      id: _nextId++,
      nickname: 'baskasi',
      body: text,
      createdAt: DateTime.now().subtract(const Duration(minutes: 5)),
    ),
  );
}

final _key = MealKey('ytu', DateTime(2026, 12, 7), 'lunch');

// 1x1 PNG
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

Future<void> _pumpSheet(
  WidgetTester tester,
  FakeSocialRepository repo, {
  PhotoPicker? picker,
}) async {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: CommentsSheet(
          repository: repo,
          mealKey: _key,
          title: 'YTÜ Öğle Yemeği',
          accentColor: Colors.green,
          pickPhoto: picker ?? (_) async => null,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('MealSocialCubit', () {
    test('sayıları yükler, beğeni anında değişir', () async {
      final repo = FakeSocialRepository()..likes[_key] = 4;
      final cubit = MealSocialCubit(repo, _key);
      await cubit.load();
      expect(cubit.state.summary.likeCount, 4);

      final pending = cubit.toggleLike();
      expect(cubit.state.summary.likedByMe, isTrue);
      expect(cubit.state.summary.likeCount, 5);
      await pending;
      expect(repo.myLikes, contains(_key));
    });

    test('sunucu reddederse beğeni geri alınır ve mesaj verilir', () async {
      final repo = FakeSocialRepository()..failWith = 'Bağlantı yok';
      final cubit = MealSocialCubit(repo, _key);
      await cubit.load();
      await cubit.toggleLike();
      expect(cubit.state.summary.likedByMe, isFalse);
      expect(cubit.state.summary.likeCount, 0);
      expect(cubit.state.error, 'Bağlantı yok');
    });
  });

  testWidgets('kart altı: beğen düğmesi sayıyı artırır', (tester) async {
    final repo = FakeSocialRepository()..likes[_key] = 2;
    await tester.pumpWidget(
      RepositoryProvider<SocialRepository>.value(
        value: repo,
        child: MaterialApp(
          home: Scaffold(
            body: MealSocialBar(
              mealKey: _key,
              title: 'YTÜ Öğle Yemeği',
              accentColor: Colors.green,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('2'), findsOneWidget);
    expect(find.text('Yorum yap'), findsOneWidget);
    await tester.tap(find.byKey(const Key('like-button')));
    await tester.pumpAndSettle();
    expect(find.text('3'), findsOneWidget);
    expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
  });

  group('Yorum sayfası', () {
    testWidgets('ilk yorumda takma ad sorar, sonra sormaz', (tester) async {
      final repo = FakeSocialRepository();
      await _pumpSheet(tester, repo);
      expect(find.textContaining('Henüz yorum yok'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Pilav çok iyiydi');
      await tester.tap(find.byKey(const Key('send-button')));
      await tester.pumpAndSettle();
      expect(find.text('Takma adın'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('nickname-field')), 'talha');
      await tester.pump();
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();

      expect(repo.nickname, 'talha');
      expect(find.text('Pilav çok iyiydi'), findsOneWidget);
      expect(find.textContaining('talha'), findsOneWidget);

      await tester.enterText(find.byType(TextField).first, 'Tatlı da güzel');
      await tester.tap(find.byKey(const Key('send-button')));
      await tester.pumpAndSettle();
      expect(find.text('Takma adın'), findsNothing);
      expect(find.text('Tatlı da güzel'), findsOneWidget);
    });

    testWidgets('takma ad sorusundan vazgeçilirse gönderilmez', (tester) async {
      final repo = FakeSocialRepository();
      await _pumpSheet(tester, repo);
      await tester.enterText(find.byType(TextField), 'deneme');
      await tester.tap(find.byKey(const Key('send-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Vazgeç'));
      await tester.pumpAndSettle();
      expect(repo.stored, isEmpty);
      expect(find.byKey(const Key('send-button')), findsOneWidget);
    });

    testWidgets('sadece fotoğrafla yorum gönderilebilir', (tester) async {
      final repo = FakeSocialRepository()..nickname = 'talha';
      await _pumpSheet(
        tester,
        repo,
        picker: (_) async => PickedPhoto(_png, 'image/png'),
      );
      await tester.tap(find.byKey(const Key('photo-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Galeriden seç'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Fotoğrafı kaldır'), findsOneWidget);

      await tester.tap(find.byKey(const Key('send-button')));
      await tester.pumpAndSettle();
      expect(repo.lastPhoto?.mimeType, 'image/png');
      expect(repo.stored.single.body, isNull);
      expect(find.byTooltip('Fotoğrafı kaldır'), findsNothing);
    });

    testWidgets('5 MB\'tan büyük fotoğraf reddedilir', (tester) async {
      final repo = FakeSocialRepository();
      await _pumpSheet(
        tester,
        repo,
        picker: (_) async =>
            PickedPhoto(List.filled(5 * 1024 * 1024 + 1, 0), 'image/jpeg'),
      );
      await tester.tap(find.byKey(const Key('photo-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Galeriden seç'));
      await tester.pumpAndSettle();
      expect(find.textContaining('5 MB'), findsOneWidget);
      expect(find.byTooltip('Fotoğrafı kaldır'), findsNothing);
    });

    testWidgets('başkasının yorumu şikayet edilir ve listeden düşer', (
      tester,
    ) async {
      final repo = FakeSocialRepository()..addOthers('kötü yorum');
      await _pumpSheet(tester, repo);
      await tester.tap(find.byTooltip('Seçenekler'));
      await tester.pumpAndSettle();
      expect(find.text('Sil'), findsNothing);
      await tester.tap(find.text('Şikayet et'));
      await tester.pumpAndSettle();
      expect(repo.reported, [1]);
      expect(find.text('kötü yorum'), findsNothing);
      expect(find.textContaining('şikayetin alındı'), findsOneWidget);
    });

    testWidgets('kendi yorumu onayla silinir', (tester) async {
      final repo = FakeSocialRepository()..nickname = 'talha';
      await repo.addComment(_key, body: 'silinecek');
      await _pumpSheet(tester, repo);
      await tester.tap(find.byTooltip('Seçenekler'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sil'));
      await tester.pumpAndSettle();
      expect(find.text('Yorum silinsin mi?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Sil'));
      await tester.pumpAndSettle();
      expect(repo.stored, isEmpty);
      expect(find.text('silinecek'), findsNothing);
    });

    testWidgets('sunucu hatası (ör. spam sınırı) gösterilir, metin kalır', (
      tester,
    ) async {
      final repo = FakeSocialRepository()
        ..nickname = 'talha'
        ..failWith = 'Çok hızlı yorum yapıyorsun';
      await _pumpSheet(tester, repo);
      await tester.enterText(find.byType(TextField), 'tekrar');
      await tester.tap(find.byKey(const Key('send-button')));
      await tester.pumpAndSettle();
      expect(find.text('Çok hızlı yorum yapıyorsun'), findsOneWidget);
      expect(find.text('tekrar'), findsOneWidget);
    });
  });

  test('timeAgo', () {
    final now = DateTime(2026, 12, 5, 12);
    expect(timeAgo(now.subtract(const Duration(seconds: 20)), now), 'az önce');
    expect(timeAgo(now.subtract(const Duration(minutes: 7)), now), '7 dk önce');
    expect(timeAgo(now.subtract(const Duration(hours: 3)), now), '3 sa önce');
    expect(timeAgo(now.subtract(const Duration(days: 2)), now), '2 gün önce');
    expect(timeAgo(DateTime(2026, 11, 2), now), '02.11.2026');
  });
}
