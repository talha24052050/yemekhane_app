import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/social_models.dart';
import '../data/social_repository.dart';
import '../logic/meal_social_cubit.dart';
import 'comments_sheet.dart';

/// Öğün kartının altı: beğeni ve yorum düğmeleri.
class MealSocialBar extends StatelessWidget {
  final MealKey mealKey;
  final String title;
  final Color accentColor;

  const MealSocialBar({
    super.key,
    required this.mealKey,
    required this.title,
    required this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      key: ValueKey(mealKey),
      create: (ctx) =>
          MealSocialCubit(ctx.read<SocialRepository>(), mealKey)..load(),
      child: BlocConsumer<MealSocialCubit, MealSocialState>(
        listenWhen: (a, b) => b.error != null && a.error != b.error,
        listener: (context, state) =>
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(state.error!))),
        builder: (context, state) {
          final s = state.summary;
          return Row(
            children: [
              TextButton.icon(
                key: const Key('like-button'),
                onPressed: () => context.read<MealSocialCubit>().toggleLike(),
                style: TextButton.styleFrom(
                  foregroundColor: s.likedByMe ? accentColor : Colors.grey,
                ),
                icon: Icon(
                  s.likedByMe
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: 20,
                ),
                label: Text(
                  s.likeCount == 0 ? 'Beğen' : '${s.likeCount}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(width: 4),
              TextButton.icon(
                key: const Key('comments-button'),
                onPressed: () async {
                  final cubit = context.read<MealSocialCubit>();
                  await showCommentsSheet(
                    context,
                    mealKey: mealKey,
                    title: title,
                    accentColor: accentColor,
                  );
                  await cubit.refresh();
                },
                style: TextButton.styleFrom(foregroundColor: Colors.grey),
                icon: const Icon(Icons.chat_bubble_outline_rounded, size: 19),
                label: Text(
                  s.commentCount == 0 ? 'Yorum yap' : '${s.commentCount} yorum',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
