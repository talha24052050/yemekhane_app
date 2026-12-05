import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../data/social_models.dart';
import '../data/social_repository.dart';

/// Fotoğraf seçici; testlerde sahtesi verilir.
typedef PhotoPicker = Future<PickedPhoto?> Function(ImageSource source);

const _maxPhotoBytes = 5 * 1024 * 1024;

/// Galeriden ya da kameradan seçer, 1600 px'e küçültüp sıkıştırır.
Future<PickedPhoto?> pickPhotoWithImagePicker(ImageSource source) async {
  final file = await ImagePicker().pickImage(
    source: source,
    maxWidth: 1600,
    maxHeight: 1600,
    imageQuality: 80,
  );
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  final name = file.name.toLowerCase();
  final mime =
      file.mimeType ??
      (name.endsWith('.png')
          ? 'image/png'
          : name.endsWith('.webp')
          ? 'image/webp'
          : name.endsWith('.heic') || name.endsWith('.heif')
          ? 'image/heic'
          : 'image/jpeg');
  return PickedPhoto(bytes, mime);
}

Future<void> showCommentsSheet(
  BuildContext context, {
  required MealKey mealKey,
  required String title,
  required Color accentColor,
  PhotoPicker pickPhoto = pickPhotoWithImagePicker,
}) {
  final repository = context.read<SocialRepository>();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => CommentsSheet(
      repository: repository,
      mealKey: mealKey,
      title: title,
      accentColor: accentColor,
      pickPhoto: pickPhoto,
    ),
  );
}

class CommentsSheet extends StatefulWidget {
  final SocialRepository repository;
  final MealKey mealKey;
  final String title;
  final Color accentColor;
  final PhotoPicker pickPhoto;

  const CommentsSheet({
    super.key,
    required this.repository,
    required this.mealKey,
    required this.title,
    required this.accentColor,
    this.pickPhoto = pickPhotoWithImagePicker,
  });

  @override
  State<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<CommentsSheet> {
  final _text = TextEditingController();
  List<MealComment>? _comments;
  PickedPhoto? _photo;
  String? _nickname;
  String? _message;
  bool _messageIsError = false;
  bool _sending = false;

  SocialRepository get _repo => widget.repository;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final comments = await _repo.comments(widget.mealKey);
      if (mounted) setState(() => _comments = comments);
    } on SocialException catch (e) {
      if (mounted) {
        setState(() {
          _comments = const [];
          _show(e.message);
        });
      }
    }
  }

  void _show(String message, {bool error = true}) {
    _message = message;
    _messageIsError = error;
  }

  Future<void> _choosePhoto(ImageSource source) async {
    try {
      final photo = await widget.pickPhoto(source);
      if (photo == null || !mounted) return;
      setState(() {
        if (photo.bytes.length > _maxPhotoBytes) {
          _show('Fotoğraf 5 MB\'tan büyük olamaz.');
        } else {
          _photo = photo;
          _message = null;
        }
      });
    } catch (_) {
      if (mounted) setState(() => _show('Fotoğraf seçilemedi.'));
    }
  }

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.isEmpty && _photo == null) return;
    setState(() {
      _sending = true;
      _message = null;
    });
    try {
      _nickname ??= await _repo.myNickname();
      if (_nickname == null) {
        if (!mounted) return;
        // Pencere açıkken arkada yükleniyor göstergesi dönmesin.
        setState(() => _sending = false);
        final chosen = await _askNickname(context);
        if (chosen == null || !mounted) return;
        setState(() => _sending = true);
        await _repo.setNickname(chosen);
        _nickname = chosen;
      }
      await _repo.addComment(widget.mealKey, body: text, photo: _photo);
      _text.clear();
      _photo = null;
      await _load();
    } on SocialException catch (e) {
      if (mounted) setState(() => _show(e.message));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _onAction(MealComment comment, String action) async {
    try {
      if (action == 'delete') {
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Yorum silinsin mi?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Vazgeç'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Sil'),
              ),
            ],
          ),
        );
        if (ok != true) return;
        await _repo.deleteComment(comment);
      } else {
        await _repo.report(comment);
      }
      if (!mounted) return;
      setState(() {
        _comments = [...?_comments]..removeWhere((c) => c.id == comment.id);
        _show(
          action == 'delete'
              ? 'Yorum silindi.'
              : 'Teşekkürler, şikayetin alındı. Bu yorumu artık görmeyeceksin.',
          error: false,
        );
      });
    } on SocialException catch (e) {
      if (mounted) setState(() => _show(e.message));
    }
  }

  @override
  Widget build(BuildContext context) {
    final comments = _comments;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.8,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                widget.title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: comments == null
                  ? Center(
                      child: CircularProgressIndicator(
                        color: widget.accentColor,
                      ),
                    )
                  : comments.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(32),
                        child: Text(
                          'Henüz yorum yok. İlk yorumu sen yaz!',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey),
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: comments.length,
                      separatorBuilder: (_, _) =>
                          const Divider(height: 1, indent: 20, endIndent: 20),
                      itemBuilder: (context, i) => _CommentTile(
                        comment: comments[i],
                        accentColor: widget.accentColor,
                        onAction: (action) => _onAction(comments[i], action),
                      ),
                    ),
            ),
            if (_message != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: Text(
                  _message!,
                  style: TextStyle(
                    fontSize: 13,
                    color: _messageIsError
                        ? Theme.of(context).colorScheme.error
                        : widget.accentColor,
                  ),
                ),
              ),
            _composer(context),
          ],
        ),
      ),
    );
  }

  Widget _composer(BuildContext context) {
    final photo = _photo;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (photo != null)
              Padding(
                padding: const EdgeInsets.only(left: 8, bottom: 8),
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.memory(
                        Uint8List.fromList(photo.bytes),
                        width: 88,
                        height: 88,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      right: 0,
                      top: 0,
                      child: IconButton.filledTonal(
                        tooltip: 'Fotoğrafı kaldır',
                        visualDensity: VisualDensity.compact,
                        iconSize: 16,
                        onPressed: () => setState(() => _photo = null),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ),
                  ],
                ),
              ),
            Row(
              children: [
                PopupMenuButton<ImageSource>(
                  key: const Key('photo-button'),
                  tooltip: 'Fotoğraf ekle',
                  enabled: !_sending,
                  icon: Icon(
                    Icons.add_photo_alternate_outlined,
                    color: widget.accentColor,
                  ),
                  onSelected: _choosePhoto,
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: ImageSource.gallery,
                      child: Text('Galeriden seç'),
                    ),
                    if (!kIsWeb)
                      const PopupMenuItem(
                        value: ImageSource.camera,
                        child: Text('Fotoğraf çek'),
                      ),
                  ],
                ),
                Expanded(
                  child: TextField(
                    controller: _text,
                    enabled: !_sending,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 500,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      hintText: 'Yemek nasıldı?',
                      counterText: '',
                      filled: true,
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(20),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                _sending
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        ),
                      )
                    : IconButton.filled(
                        key: const Key('send-button'),
                        tooltip: 'Gönder',
                        style: IconButton.styleFrom(
                          backgroundColor: widget.accentColor,
                        ),
                        onPressed: _send,
                        icon: const Icon(Icons.send_rounded, size: 20),
                      ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CommentTile extends StatelessWidget {
  final MealComment comment;
  final Color accentColor;
  final ValueChanged<String> onAction;

  const _CommentTile({
    required this.comment,
    required this.accentColor,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final photo = comment.photoUrl;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 4, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: comment.nickname,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: comment.isMine ? accentColor : null,
                        ),
                      ),
                      TextSpan(
                        text: '  ${timeAgo(comment.createdAt, DateTime.now())}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
                if (comment.body != null) ...[
                  const SizedBox(height: 4),
                  Text(comment.body!, style: const TextStyle(fontSize: 15)),
                ],
                if (photo != null) ...[
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () => _openPhoto(context, photo),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.network(
                        photo,
                        height: 200,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const SizedBox(
                          height: 60,
                          child: Center(
                            child: Icon(
                              Icons.broken_image_outlined,
                              color: Colors.grey,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Seçenekler',
            icon: const Icon(Icons.more_vert_rounded, size: 18),
            onSelected: onAction,
            itemBuilder: (_) => [
              if (comment.isMine)
                const PopupMenuItem(value: 'delete', child: Text('Sil'))
              else
                const PopupMenuItem(value: 'report', child: Text('Şikayet et')),
            ],
          ),
        ],
      ),
    );
  }

  void _openPhoto(BuildContext context, String url) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Center(child: InteractiveViewer(child: Image.network(url))),
            Positioned(
              top: 8,
              right: 8,
              child: SafeArea(
                child: IconButton(
                  tooltip: 'Kapat',
                  color: Colors.white,
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close_rounded),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Takma ad sorar (2-24 karakter). Vazgeçilirse null.
Future<String?> _askNickname(BuildContext context) {
  final controller = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final name = controller.text.trim();
        final valid = name.length >= 2 && name.length <= 24;
        return AlertDialog(
          title: const Text('Takma adın'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Yorumlarında bu ad görünür. Hesap açman gerekmez.',
                style: TextStyle(fontSize: 13, color: Colors.grey),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('nickname-field'),
                controller: controller,
                autofocus: true,
                maxLength: 24,
                decoration: const InputDecoration(hintText: 'ör. davutpasali'),
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) {
                  if (valid) Navigator.pop(ctx, name);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: valid ? () => Navigator.pop(ctx, name) : null,
              child: const Text('Kaydet'),
            ),
          ],
        );
      },
    ),
  );
}

/// "az önce", "5 dk önce", "3 sa önce", "2 gün önce", "28.11.2026".
String timeAgo(DateTime time, DateTime now) {
  final d = now.difference(time);
  if (d.inMinutes < 1) return 'az önce';
  if (d.inHours < 1) return '${d.inMinutes} dk önce';
  if (d.inDays < 1) return '${d.inHours} sa önce';
  if (d.inDays < 7) return '${d.inDays} gün önce';
  return '${time.day.toString().padLeft(2, '0')}.'
      '${time.month.toString().padLeft(2, '0')}.${time.year}';
}
